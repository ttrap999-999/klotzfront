--!strict
-- Himmelsweit: Startskript des Servers. Nimmt Anfragen der Spieler an und prueft sie.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Gemeinsam = game:GetService("ReplicatedStorage"):WaitForChild("Himmelsweit")
local Konfig = require(Gemeinsam.Konfig)
local Flugzeuge = require(Gemeinsam.Flugzeuge)
local Schaden = require(Gemeinsam.Schaden)
local Missionen = require(Gemeinsam.Missionen)
local Welt = require(Gemeinsam.Welt)
local WeltBau = require(script.Parent.WeltBau)
local Daten = require(script.Parent.Daten)
local Flotte = require(script.Parent.Flotte)
local Wetter = require(script.Parent.Wetter)

local zustand = Instance.new("Configuration")
zustand.Name = "Zustand"
local netz = Instance.new("Folder")
netz.Name = "Netz"
local anfrage = Instance.new("RemoteFunction")
anfrage.Name = "Anfrage"
anfrage.Parent = netz
local ereignis = Instance.new("RemoteEvent")
ereignis.Name = "Ereignis"
ereignis.Parent = netz
local stellung = Instance.new("UnreliableRemoteEvent")
stellung.Name = "Stellung"
stellung.Parent = netz

Players.CharacterAutoLoads = false
Wetter.start(zustand, ereignis)
WeltBau.start(zustand)
zustand.Parent = Gemeinsam
netz.Parent = Gemeinsam

type Auftrag = { m: Missionen.Mission, beginn: number, phase: number, flug: Flotte.Flug }
local angebote: { [Player]: { ort: string, muster: string, liste: { Missionen.Mission }, zeit: number } } = {}
local auftraege: { [Player]: Auftrag } = {}
local standort: { [Player]: string } = {}
local zufall = Random.new()

function Flotte.melde(wer: Player?, ...: any)
	if wer then
		ereignis:FireClient(wer, ...)
	else
		ereignis:FireAllClients(...)
	end
end

local function schnappschuss(s: Player): any
	local p = Daten.hole(s)
	if not p then
		return nil
	end
	local a = auftraege[s]
	return {
		muenzen = p.muenzen, ep = p.ep, level = Konfig.levelAus(p.ep), flugzeuge = p.flugzeuge, statistik = p.statistik, einstellungen = p.einstellungen,
		ort = standort[s] or "HIM", speichern = Daten.kannSpeichern(s),
		auftrag = a and { m = a.m, phase = a.phase, rest = a.m.zeit - (os.clock() - a.beginn) } or nil,
	}
end

local function zeigen(s: Player)
	local p = Daten.hole(s)
	if not p then
		return
	end
	local l = s:FindFirstChild("leaderstats")
	if l then
		(l :: any).Level.Value = Konfig.levelAus(p.ep);
		(l :: any)["Münzen"].Value = p.muenzen
	end
	ereignis:FireClient(s, "profil", schnappschuss(s))
end
Daten.geaendert.Event:Connect(zeigen)

local function auftragEnde(s: Player, grund: string?)
	if auftraege[s] then
		auftraege[s] = nil
		if grund then
			ereignis:FireClient(s, "auftragEnde", false, grund)
		end
		zeigen(s)
	end
end

function Flotte.beiAbsturz(f)
	auftragEnde(f.spieler, "Auftrag gescheitert: Das Flugzeug ist verunglückt.")
end
function Flotte.beiBetrug(f)
	auftragEnde(f.spieler, "Auftrag abgebrochen: ungültige Bewegung.")
end
function Flotte.beiLandung(f, l)
	local s = f.spieler
	local p = Daten.hole(s)
	if not p then
		return
	end
	p.statistik.landungen += 1
	p.statistik.beste = math.max(p.statistik.beste, l.punkte)
	local muenzen: number, ep: number = 0, 0
	if not f.ungueltig then
		-- Platzrunden lohnen sich ein wenig, Auftraege viel mehr
		local faktor: number = math.clamp(l.dauer / 120, 0.2, 1) * (if l.flughafen ~= f.start then 1.5 else 0.6)
		muenzen, ep = math.floor(l.punkte * 0.5 * faktor), math.floor(l.punkte * 0.35 * faktor)
	end
	if l.flughafen ~= f.start then
		f.start = l.flughafen
	end
	standort[s] = l.flughafen
	Daten.gutschrift(s, muenzen, ep)
	ereignis:FireClient(s, "landung", l, muenzen, ep)
end

-- ===== Auftraege ueberwachen =====
task.spawn(function()
	while true do
		task.wait(0.5)
		for s, a: Auftrag in table.clone(auftraege) :: { [Player]: Auftrag } do
			local f = Flotte.fluege[s]
			local m = a.m
			local rest = m.zeit - (os.clock() - a.beginn)
			if f ~= a.flug or not f then
				auftragEnde(s, "Auftrag abgebrochen: Das Flugzeug ist nicht mehr unterwegs.")
			elseif rest <= 0 then
				auftragEnde(s, "Auftrag gescheitert: Die Zeit ist um.")
			else
				local o = f.wurzel.Position
				if a.phase == 1 and m.ziel then
					local dx, dz = o.X - m.ziel.x, o.Z - m.ziel.z
					local grund = Welt.boden(o.X, o.Z)
					if dx * dx + dz * dz < m.ziel.r ^ 2 and o.Y - grund < m.ziel.h then
						a.phase = 2
						local kiste = Instance.new("Part")
						kiste.Name = "Hilfsgueter"
						kiste.Size, kiste.Color, kiste.Material = Vector3.new(6, 6, 6), Color3.fromRGB(240, 110, 20), Enum.Material.WoodPlanks
						kiste.CFrame = CFrame.new(o - Vector3.new(0, 25, 0))
						kiste.CanTouch = false
						kiste.Parent = workspace
						CollectionService:AddTag(kiste, "Fallschirm")
						kiste.AssemblyLinearVelocity = f.vAlt * 0.4
						Debris:AddItem(kiste, 40)
						ereignis:FireClient(s, "auftragPhase", "Hilfsgüter abgeworfen! Kehre jetzt zum Flughafen zurück.")
						zeigen(s)
					end
				elseif Flotte.steht(f) and (not m.ziel or a.phase == 2) then
					local fh = Welt.flughafenBei(o.X, o.Z)
					local von, nach = Welt.FlughafenNach[m.von], Welt.FlughafenNach[m.nach]
					local weg = if m.ziel then 2 * math.sqrt((m.ziel.x - von.x) ^ 2 + (m.ziel.z - von.z) ^ 2) - 2 * m.ziel.r else math.sqrt((nach.x - von.x) ^ 2 + (nach.z - von.z) ^ 2)
					local mindest = weg / Konfig.STUD / f.maxTempo * 0.6
					local l = f.letzteLandung
					if fh and fh.id == m.nach and l and l.flughafen == m.nach and l.zeit > a.beginn and os.clock() - a.beginn > mindest and not f.ungueltig then
						local p = Daten.hole(s)
						auftraege[s] = nil
						if p then
							local heil = Schaden.gesamt(f.schaden) / 100
							local lohn = math.floor(m.lohn * (0.6 + 0.5 * l.punkte / 100) * (0.4 + 0.6 * heil))
							local ep = math.floor(m.ep * (0.7 + 0.5 * l.punkte / 100))
							p.statistik.fluege += 1
							if m.art == "Rettung" then
								p.statistik.rettungen += 1
							end
							local vorher = Konfig.levelAus(p.ep)
							Daten.gutschrift(s, lohn, ep)
							ereignis:FireClient(s, "auftragEnde", true, m.titel, lohn, ep, l.punkte)
							local nachher = Konfig.levelAus(p.ep)
							if nachher > vorher then
								ereignis:FireClient(s, "level", nachher)
							end
							Flotte.sichern(f)
						end
						f.modell:SetAttribute("Zuladung", 0)
					end
				end
			end
		end
	end
end)

-- ===== Anfragen =====
local A: { [string]: (Player, any, any, any) -> (any, any) } = {}

function A.laden(s)
	return schnappschuss(s)
end

function A.starten(s, muster, flughafen, platz)
	local fh = type(flughafen) == "string" and Welt.FlughafenNach[flughafen]
	if type(muster) ~= "string" or not Flugzeuge.Nach[muster] or not fh then
		return false, "Ungültige Auswahl."
	end
	-- Man startet dort, wo man zuletzt gelandet ist; der Umzug zu einem anderen Flughafen ist frei, aber nicht waehrend eines Auftrags
	if auftraege[s] then
		return false, "Brich zuerst deinen Auftrag ab."
	end
	local t = os.clock()
	while not WeltBau.dringend(fh.x, fh.z, 900) and os.clock() - t < 20 do
		task.wait(0.2)
	end
	local wind = zustand:GetAttribute("Wind") :: Vector3
	local ok, warum = Flotte.starten(s, muster, fh, if platz == "bahn" then 0 else 1, Welt.besteBahn(fh, wind))
	if ok then
		standort[s] = fh.id
		angebote[s] = nil
	end
	return ok, warum
end

function A.auftraege(s)
	local p, f = Daten.hole(s), Flotte.fluege[s]
	if not p or not f then
		return nil, "Setz dich zuerst in ein Flugzeug (Menü > Fliegen)."
	end
	local fh = Welt.flughafenBei(f.wurzel.Position.X, f.wurzel.Position.Z)
	if not fh or not Flotte.steht(f) then
		return nil, "Aufträge gibt es nur, wenn du an einem Flughafen stehst."
	end
	local alt = angebote[s]
	if not alt or alt.ort ~= fh.id or alt.muster ~= f.id or os.clock() - alt.zeit > 180 then
		alt = { ort = fh.id, muster = f.id, liste = Missionen.angebote(f.d, fh.id, Konfig.levelAus(p.ep), zufall), zeit = os.clock() }
		angebote[s] = alt
	end
	return alt.liste
end

function A.annehmen(s, nr)
	local f, g = Flotte.fluege[s], angebote[s]
	if auftraege[s] then
		return false, "Du hast schon einen Auftrag."
	end
	local m = g and type(nr) == "number" and g.liste[nr]
	if not f or not m then
		return false, "Dieser Auftrag ist nicht mehr da."
	end
	local fh = Welt.flughafenBei(f.wurzel.Position.X, f.wurzel.Position.Z)
	if not fh or fh.id ~= m.von or f.id ~= g.muster or not Flotte.steht(f) then
		return false, "Du musst am Flughafen stehen."
	end
	f.ungueltig = false
	f.letzteLandung = nil
	f.modell:SetAttribute("Zuladung", m.zuladung)
	auftraege[s] = { m = m, beginn = os.clock(), phase = 1, flug = f }
	angebote[s] = nil
	zeigen(s)
	return true
end

function A.abbrechen(s)
	auftragEnde(s, "Auftrag abgebrochen.")
	return true
end

function A.kaufen(s, muster)
	local p = Daten.hole(s)
	local d = type(muster) == "string" and Flugzeuge.Nach[muster]
	if not p or not d then
		return false, "Unbekanntes Flugzeug."
	elseif p.flugzeuge[muster] then
		return false, "Das hast du schon."
	elseif Konfig.levelAus(p.ep) < d.level then
		return false, "Dafür brauchst du Level " .. d.level .. "."
	elseif not Daten.bezahlen(s, d.preis) then
		return false, "Nicht genug Münzen."
	end
	p.flugzeuge[muster] = { schaden = {}, tank = 100 }
	zeigen(s)
	task.spawn(Daten.speichern, s, false)
	return true
end

function A.reparieren(s, muster)
	local p = Daten.hole(s)
	local d = type(muster) == "string" and Flugzeuge.Nach[muster]
	local e = p and d and p.flugzeuge[muster]
	if not p or not d or not e then
		return false, "Unbekanntes Flugzeug."
	end
	local f = Flotte.fluege[s]
	if f and f.id == muster then
		if f.zerstoert or not Flotte.beiHangar(f) then
			return false, "Roll zum Hangar und halte dort an."
		end
		Flotte.sichern(f)
	end
	local werte = {}
	for _, t in Flugzeuge.teile(d) do
		werte[t] = e.schaden[t] or 100
	end
	local preis = Schaden.reparaturpreis(d.preis, werte, Konfig.REPARATUR_FAKTOR)
	if preis <= 0 then
		return false, "Hier ist nichts zu reparieren."
	end
	if not Daten.bezahlen(s, preis) then
		if muster ~= Konfig.START_FLUGZEUG then
			return false, "Nicht genug Münzen (" .. preis .. " nötig)."
		end
		-- Die Versicherung hilft bei der Cessna, damit niemand stecken bleibt
		Daten.bezahlen(s, p.muenzen)
	end
	e.schaden = {}
	if f and f.id == muster then
		for t in f.schaden do
			f.schaden[t] = 100
		end
		local fh = Welt.flughafenBei(f.wurzel.Position.X, f.wurzel.Position.Z)
		if fh and not auftraege[s] then
			Flotte.starten(s, muster, fh, Welt.PARKPLAETZE, 1)
		else
			-- waehrend eines Auftrags bleibt das Flugzeug stehen; abgebrochene Teile gab es dann nicht
			for t in f.schaden do
				f.modell:SetAttribute("S_" .. t, 100)
			end
		end
	end
	zeigen(s)
	return true, "Repariert für " .. preis .. " Münzen."
end

function A.tanken(s, muster)
	local p = Daten.hole(s)
	local d = type(muster) == "string" and Flugzeuge.Nach[muster]
	local e = p and d and p.flugzeuge[muster]
	if not p or not d or not e then
		return false, "Unbekanntes Flugzeug."
	end
	local f = Flotte.fluege[s]
	local aktiv = f and f.id == muster
	if aktiv and f then
		if not Flotte.steht(f) or not Welt.flughafenBei(f.wurzel.Position.X, f.wurzel.Position.Z) then
			return false, "Tanken geht nur im Stand am Flughafen."
		end
		e.tank = f.tank
	end
	local menge = 100 - e.tank
	if menge < 1 then
		return false, "Der Tank ist voll."
	end
	local jeProzent = Konfig.SPRIT_PREIS * math.sqrt(d.masse / 1000)
	local preis = math.ceil(menge * jeProzent)
	if p.muenzen < preis then
		-- so viel, wie das Geld reicht; die Cessna bekommt immer genug fuer einen Flug
		menge = math.max(p.muenzen / jeProzent, if muster == Konfig.START_FLUGZEUG then math.max(35 - e.tank, 0) else 0)
		preis = math.min(p.muenzen, math.ceil(menge * jeProzent))
	end
	if menge < 0.5 then
		return false, "Nicht genug Münzen."
	end
	Daten.bezahlen(s, preis)
	e.tank = math.min(e.tank + menge, 100)
	if aktiv and f then
		f.tank = e.tank
	end
	zeigen(s)
	return true, "Getankt für " .. preis .. " Münzen."
end

function A.einstellungen(s, e)
	local p = Daten.hole(s)
	if p then
		p.einstellungen = Daten.einstellungen(e)
	end
	return true
end

function A.aussteigen(s)
	if auftraege[s] then
		return false, "Brich zuerst deinen Auftrag ab."
	end
	if Flotte.aussteigen(s) then
		return true
	end
	return false, "Halte zuerst an."
end

-- Aus der Luft zurueck in den Hangar
function A.zurueck(s)
	local f = Flotte.fluege[s]
	auftragEnde(s, "Auftrag abgebrochen.")
	if f then
		local fh = Welt.FlughafenNach[f.start or "HIM"]
		Flotte.abbauen(s)
		task.wait(0.1)
		local figur = s.Character
		if figur then
			figur:PivotTo(CFrame.new(Welt.hangar(fh) + Vector3.new(0, 5, 0)))
		end
	end
	return true
end

local konto: { [Player]: { n: number, t: number } } = {}
anfrage.OnServerInvoke = function(s: Player, was: any, a: any, b: any, c: any): (any, any)
	local k = konto[s] or { n = 0, t = os.clock() }
	konto[s] = k
	k.n = math.max(k.n - (os.clock() - k.t) * 4, 0) + 1
	k.t = os.clock()
	if k.n > 14 then
		return nil, "Bitte etwas langsamer."
	end
	local f = type(was) == "string" and A[was]
	if not f then
		return nil, "Unbekannte Anfrage."
	end
	if not Daten.hole(s) then
		return nil, "Dein Spielstand wird noch geladen."
	end
	local ok, x, y = pcall(f, s, a, b, c)
	if not ok then
		warn("Anfrage " .. was .. ": " .. tostring(x))
		return nil, "Das hat nicht geklappt."
	end
	return x, y
end

local letzte: { [Player]: number } = {}
stellung.OnServerEvent:Connect(function(s: Player, w: any)
	local t = os.clock()
	if t - (letzte[s] or 0) > 0.045 then
		letzte[s] = t
		Flotte.stellung(s, w)
	end
end)

-- ===== Spieler =====
local function figur(s: Player)
	s:LoadCharacterAsync()
end

local function dazu(s: Player)
	local l = Instance.new("Folder")
	l.Name = "leaderstats"
	for _, n in { "Level", "Münzen" } do
		local v = Instance.new("IntValue")
		v.Name = n
		v.Parent = l
	end
	l.Parent = s
	s.CharacterAdded:Connect(function(c)
		task.wait()
		local fh = Welt.FlughafenNach[standort[s] or "HIM"]
		c:PivotTo(Welt.rahmen(fh) * CFrame.new(985, 5, math.random(-60, 60) - 20) * CFrame.Angles(0, math.pi / 2, 0))
		local h = c:WaitForChild("Humanoid", 10) :: Humanoid?
		if h then
			h.Died:Once(function()
				if auftraege[s] then
					auftraege[s] = nil
				end
				Flotte.abbauen(s)
				zeigen(s)
				task.wait(3)
				if s.Parent then
					figur(s)
				end
			end)
		end
	end)
	Daten.laden(s)
	if not s.Parent then
		Daten.weg(s)
		return
	end
	zeigen(s)
	local t = os.clock()
	while not WeltBau.dringend(Welt.Flughaefen[1].x, Welt.Flughaefen[1].z, 500) and os.clock() - t < 15 do
		task.wait(0.1)
	end
	if s.Parent then
		figur(s)
	end
end

Flotte.start()
Daten.start()
Players.PlayerAdded:Connect(dazu)
for _, s in Players:GetPlayers() do
	task.spawn(dazu, s)
end
Players.PlayerRemoving:Connect(function(s)
	auftraege[s], angebote[s], konto[s], letzte[s], standort[s] = nil, nil, nil, nil, nil
	Flotte.abbauen(s)
	Daten.weg(s)
end)
