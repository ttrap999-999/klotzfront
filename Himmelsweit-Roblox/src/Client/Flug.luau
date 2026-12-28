--!strict
-- Rechnet den eigenen Flug: Steuerhilfe, Autopilot, Kraefte. Der Server prueft Ort, Schaden und Belohnung.
local RunService = game:GetService("RunService")
local Gemeinsam = game:GetService("ReplicatedStorage"):WaitForChild("Himmelsweit")
local Konfig = require(Gemeinsam.Konfig)
local Flugzeuge = require(Gemeinsam.Flugzeuge)
local Flugmodell = require(Gemeinsam.Flugmodell)
local Autopilot = require(Gemeinsam.Autopilot)
local Welt = require(Gemeinsam.Welt)
local Steuerung = require(script.Parent.Steuerung)
local Effekte = require(script.Parent.Effekte)
local Ton = require(script.Parent.Ton)
local Anzeigen = require(script.Parent.Anzeigen)

local S = Konfig.STUD
local M = {}
M.hilfe = true
M.stand = nil :: any
M.ziel = nil :: any -- {name, flughafen?, punkt?}
M.meldung = nil :: ((string) -> ())?

local modell: Model? = nil
local wurzel: BasePart? = nil
local kraft: VectorForce? = nil
local d: Flugzeuge.Daten? = nil
local z: Flugmodell.Zustand? = nil
local e = Flugmodell.eingabe()
local p = Autopilot.neu()
local parkbremse, licht, blitz, wischer = true, true, true, false
local gesendet = 0
local zustand: Instance? = nil
local letzterBoden = true
local strahl = RaycastParams.new()

function M.modell(): Model?
	return modell
end
function M.daten(): Flugzeuge.Daten?
	return d
end

local function boden(x: number, zz: number, y: number): (number, Vector3)
	local wx, wz, wy = x * S, zz * S, y * S
	local g = Welt.boden(wx, wz)
	if wy - g < 160 then
		local r = workspace:Raycast(Vector3.new(wx, wy + 2, wz), Vector3.new(0, -260, 0), strahl)
		if r then
			return math.max(r.Position.Y, 0) / S, r.Normal
		end
	end
	return g / S, Vector3.yAxis
end

function M.einsteigen(m: Model)
	local muster = Flugzeuge.Nach[m:GetAttribute("Muster") :: string]
	local w = m:WaitForChild("Wurzel", 15) :: BasePart?
	if not muster or not w then
		return false
	end
	modell, wurzel, d = m, w, muster
	kraft = w:WaitForChild("Kraft", 10) :: VectorForce
	local zz = Flugmodell.neu(muster, w.Position / S, w.CFrame.Rotation)
	z = zz
	e = Flugmodell.eingabe()
	p = Autopilot.neu()
	p.zFahrt = muster.reise
	p.zHoehe = if muster.masse > 5000 then 2200 else 1200
	local _, _, kurs = Autopilot.lage(w.CFrame)
	p.zKurs = math.floor(kurs + 0.5) % 360
	parkbremse, licht = true, true
	letzterBoden = true
	for t in zz.schaden do
		local function lies()
			local s = m:GetAttribute("S_" .. t)
			if type(s) == "number" then
				zz.schaden[t] = s
			end
		end
		m:GetAttributeChangedSignal("S_" .. t):Connect(lies)
		lies()
	end
	strahl.FilterType = Enum.RaycastFilterType.Exclude
	strahl.RespectCanCollide = true
	strahl.IgnoreWater = true
	return true
end

function M.aussteigen()
	modell, wurzel, kraft, d, z, M.stand = nil, nil, nil, nil, nil, nil
end

local function sage(t: string)
	if M.meldung then
		M.meldung(t)
	end
end

-- Schalter aus Cockpit, Tastatur, Gamepad und Touch
function M.schalte(name: string, richtung: number)
	local dd, zz = d, z
	if not dd or not zz then
		return
	end
	local plus = if richtung >= 0 then 1 else -1
	local grob = if math.abs(richtung) > 1 then 1 else 1
	local gross = dd.masse > 5000
	if name == "klappen" or name == "klappen+" or name == "klappen-" or name == "klappenRund" then
		local r = if name == "klappen-" then -1 elseif name == "klappen+" then 1 else plus
		local n = e.klappen + r * 0.25
		if name == "klappenRund" and n > 1.01 then
			n = 0
		end
		e.klappen = math.clamp(math.floor(n * 4 + 0.5) / 4, 0, 1)
		sage(string.format("Klappen %d %%", e.klappen * 100))
	elseif name == "fahrwerk" then
		if dd.form.fest then
			sage("Das Fahrwerk ist fest.")
		elseif zz.info.boden and e.fahrwerk then
			sage("Am Boden ist der Hebel gesperrt.")
		else
			e.fahrwerk = not e.fahrwerk
			sage(if e.fahrwerk then "Fahrwerk fährt aus" else "Fahrwerk fährt ein")
		end
	elseif name == "stoerklappen" then
		e.stoerklappen = if e.stoerklappen > 0.1 then 0 else 1
		sage(if e.stoerklappen > 0 then "Bremsklappen raus" else "Bremsklappen rein")
	elseif name == "umkehr" then
		if dd.propeller and not gross then
			sage("Dieses Flugzeug hat keine Schubumkehr.")
		elseif not zz.info.boden and not e.umkehr then
			sage("Schubumkehr geht nur am Boden.")
		else
			e.umkehr = not e.umkehr
			sage(if e.umkehr then "Schubumkehr an" else "Schubumkehr aus")
		end
	elseif name == "park" then
		parkbremse = not parkbremse
		sage(if parkbremse then "Parkbremse fest" else "Parkbremse gelöst")
	elseif name == "motor" then
		e.an = not e.an
		sage(if e.an then "Triebwerke starten" else "Triebwerke aus")
	elseif name == "licht" then
		licht = not licht
	elseif name == "blitz" then
		blitz = not blitz
	elseif name == "regen" then
		wischer = not wischer
	elseif name == "schub" then
		e.schub = math.clamp(e.schub + plus * 0.05 * grob, 0, 1)
		p.fahrt = false
	elseif name == "trimmung" then
		e.trimmung = math.clamp(e.trimmung + plus * 0.04, -1, 1)
	elseif name == "ap" then
		if zz.info.boden and not p.an then
			sage("Der Autopilot geht erst nach dem Abheben an.")
			return
		end
		p.an = not p.an
		p.nav, p.anflug, p.kurs, p.hoehe = false, false, p.an, p.an
		if p.an then
			local nick, bank, kurs = Autopilot.lage(zz.rot)
			p.nickSoll, p.bankSoll, p.iNick, p.iRoll = nick, bank, 0, 0
			p.zKurs = math.floor(kurs + 0.5) % 360
			p.zHoehe = math.max(math.floor(zz.pos.Y / Konfig.FT / 100 + 0.5) * 100, 400)
		end
		sage(if p.an then "Autopilot hält Kurs und Höhe" else "Autopilot aus")
	elseif name == "tempomat" then
		p.fahrt = not p.fahrt
		if p.fahrt then
			p.iSchub = e.schub
			if not zz.info.boden then
				p.zFahrt = math.clamp(math.floor(zz.info.ias / 5 + 0.5) * 5, math.ceil(dd.vref), math.floor(dd.vne * 0.95))
			end
		end
		sage(if p.fahrt then "Tempomat: " .. p.zFahrt .. " Knoten" else "Tempomat aus")
	elseif name == "kurs" or name == "hoehe" then
		if p.an then
			(p :: any)[name] = not (p :: any)[name]
			p.nav, p.anflug = false, false
		else
			M.schalte("ap", 1)
		end
	elseif name == "nav" or name == "anflug" then
		if not p.ziel then
			sage("Wähle zuerst ein Ziel (Menü > Karte).")
		elseif zz.info.boden then
			sage("Erst abheben, dann die Route einschalten.")
		else
			local an = if name == "nav" then not p.nav else not p.anflug
			if an and not p.an then
				M.schalte("ap", 1)
			end
			p.nav, p.anflug = name == "nav" and an, name == "anflug" and an
			if an then
				p.fahrt = true
				p.zFahrt = math.max(p.zFahrt, dd.vref + 10)
				p.iSchub = e.schub
				e.stoerklappen, e.umkehr = 0, false
			end
			sage(if an then (if name == "nav" then "Der Autopilot fliegt zum Ziel und landet" else "Automatische Landung aktiv") else "Route aus")
		end
	elseif name:sub(1, 6) == "zFahrt" then
		local r = if name:sub(-1) == "-" then -1 else plus
		p.zFahrt = math.clamp(p.zFahrt + r * 5, math.floor(dd.vs), math.floor(dd.vne * 0.97))
		sage("Tempomat-Ziel " .. p.zFahrt .. " Knoten")
	elseif name:sub(1, 5) == "zKurs" then
		local r = if name:sub(-1) == "-" then -1 else plus
		p.zKurs = (p.zKurs + r * 5) % 360
		sage(string.format("Kurs-Ziel %03d°", p.zKurs))
	elseif name:sub(1, 6) == "zHoehe" or name == "zVs" then
		local r = if name:sub(-1) == "-" then -1 else plus
		p.zHoehe = math.clamp(p.zHoehe + r * (if name == "zVs" then 20 else 100), 200, 15000)
		sage("Höhen-Ziel " .. p.zHoehe .. " Fuß")
	end
end

function M.setzeSchub(w: number)
	e.schub = math.clamp(w, 0, 1)
	p.fahrt = false
end
function M.schub(): number
	return e.schub
end

function M.setzeZiel(ziel: any)
	M.ziel = ziel
	p.nav, p.anflug = false, false
	p.ziel = nil
	if ziel and ziel.flughafen then
		local w = zustand and zustand:GetAttribute("Wind") or Vector3.zero
		ziel.ende = Welt.besteBahn(ziel.flughafen, w :: Vector3)
		p.ziel = Welt.bahn(ziel.flughafen, ziel.ende)
	end
end

local function rechne(dt: number): boolean?
	local m, w, k, dd, zz = modell, wurzel, kraft, d, z
	if not m or not w or not k or not dd or not zz or not w.Parent then
		return nil
	end
	if m:GetAttribute("Zerstoert") then
		k.Force = Vector3.zero
		return nil
	end
	dt = math.clamp(dt, 1 / 240, 1 / 15)
	local st = Steuerung
	strahl.FilterDescendantsInstances = { m.Parent :: Instance, workspace:FindFirstChild("Truemmer") or m, workspace:FindFirstChild("Cockpit") or m, workspace:FindFirstChild("Meer") or m }
	zz.pos, zz.rot = w.Position / S, w.CFrame.Rotation
	zz.v, zz.w = w.AssemblyLinearVelocity / S, w.AssemblyAngularVelocity
	zz.zuladung = (m:GetAttribute("Zuladung") or 0) :: number
	local v0 = zz.v
	local info = zz.info

	-- Eingaben
	if st.touch.schub then
		e.schub = st.touch.schub :: number
		p.fahrt = false
		st.touch.schub = nil
	elseif st.schubRate ~= 0 then
		e.schub = math.clamp(e.schub + st.schubRate * dt * 0.45, 0, 1)
		p.fahrt = false
	end
	if e.umkehr and not info.boden then
		e.umkehr = false
	end
	e.trimmung = math.clamp(e.trimmung + st.trimmRate * dt * 0.25, -1, 1)
	e.bremse = if parkbremse then 1 else st.bremse
	if parkbremse and e.schub > 0.55 and info.boden then
		parkbremse = false
		sage("Parkbremse gelöst")
	end
	local griff = math.abs(st.nick) > 0.35 or math.abs(st.roll) > 0.35
	if p.an and griff then
		p.an, p.nav, p.anflug, p.kurs, p.hoehe = false, false, false, false, false
		sage("Autopilot aus: Du steuerst")
	end
	local fliegtAP = false
	if not p.an then
		local gier = st.gier
		if info.boden then
			-- am Boden lenkt auch der Knueppel (wichtig fuer Touch und Gamepad)
			gier = math.clamp(gier + st.roll, -1, 1)
		end
		if M.hilfe then
			e.nick, e.roll, e.gier = Autopilot.steuerhilfe(dd, zz, p, st.nick, if info.boden then 0 else st.roll, gier, dt)
		else
			e.nick, e.roll, e.gier = st.nick, if info.boden and info.ias < 30 then 0 else st.roll, gier
		end
	end
	fliegtAP = Autopilot.schritt(dd, zz, p, e, dt)
	if p.phase == "GELANDET" then
		p.phase = ""
		parkbremse = true
		sage("Gelandet. Die Parkbremse ist fest.")
	end

	-- Wind mit Boeen
	local wind = Vector3.zero
	if zustand then
		wind = (zustand:GetAttribute("Wind") or Vector3.zero) :: Vector3
		local b = (zustand:GetAttribute("Boeen") or 0) :: number
		local t = os.clock()
		local nah = math.clamp(info.hoeheGrund / 12, 0.15, 1)
		wind = wind * nah + Vector3.new(math.noise(t * 0.6, 1.5), math.noise(t * 0.8, 7.5) * 0.7, math.noise(t * 0.6, 13.5)) * b * 2.2 * nah
	end
	local an = e.an
	e.an = an and ((m:GetAttribute("Tank") or 100) :: number) > 0
	Flugmodell.schritt(dd, zz, e, wind, boden, dt)
	e.an = an
	-- als gleichmaessige Kraft ueber das Bild verteilen; Roblox zieht selbst mit seiner eigenen Schwerkraft
	local a = (zz.v - v0) * S / dt
	k.Force = (a + Vector3.new(0, workspace.Gravity, 0)) * w.AssemblyMass
	w.AssemblyAngularVelocity = zz.w

	-- Aufsetzen
	if info.boden and not letzterBoden and info.ias > 25 then
		Effekte.reifen(w.CFrame * Vector3.new(0, -Flugzeuge.standhoehe(dd) * S, dd.form.hauptrad.z * S), math.clamp(info.sinken / 2, 0.2, 3))
	end
	letzterBoden = info.boden
	return fliegtAP
end

-- Werte fuer Instrumente, Kamera und Ansicht
local function stand()
	local m, w, dd, zz = modell, wurzel, d, z
	if not m or not w or not dd or not zz then
		M.stand = nil
		return
	end
	local info = zz.info
	local nick, bank, kurs = Autopilot.lage(w.CFrame)
	local s = M.stand or {}
	local v = w.AssemblyLinearVelocity / S
	local wl = w.CFrame:VectorToObjectSpace(w.AssemblyAngularVelocity)
	local wind = (zustand and zustand:GetAttribute("Wind") or Vector3.zero) :: Vector3
	s.d, s.modell, s.wurzel = dd, m, w
	s.ort = w.Position
	s.nickGrad, s.bank, s.kurs = nick, bank, kurs
	s.ias, s.hoeheFt, s.vsFpm = info.ias, w.Position.Y / S / Konfig.FT, v.Y / Konfig.FT * 60
	s.grundKt = Vector3.new(v.X, 0, v.Z).Magnitude / Konfig.KT
	s.hoeheGrund = info.hoeheGrund
	s.boden, s.abriss, s.g, s.beta, s.alpha = info.boden, info.abriss, info.g, info.beta, info.alpha
	s.dreh = -math.deg(w.AssemblyAngularVelocity.Y)
	s.rollrate = wl.Z
	s.nick, s.roll, s.gier = e.nick, e.roll, e.gier
	s.schub, s.klappen, s.fahrwerk, s.stoer, s.umkehr, s.trimmung = e.schub, zz.klappen, zz.fahrwerk, zz.stoer, e.umkehr, e.trimmung
	s.fahrwerkHebel, s.klappenSoll = e.fahrwerk, e.klappen
	s.parkbremse, s.licht, s.blitz, s.wischer = parkbremse, licht, blitz, wischer
	s.tank = (m:GetAttribute("Tank") or 100) :: number
	s.an = e.an and s.tank > 0
	s.schaden, s.zuladung, s.pilot = zz.schaden, zz.zuladung, p
	s.vsAkt = dd.vs * (1 - 0.18 * zz.klappen)
	s.n1Liste = zz.n1
	local summe = 0
	for _, n in zz.n1 do
		summe += n
	end
	s.n1 = zz.n1
	s.windKt = wind.Magnitude / Konfig.KT
	s.windVon = math.floor(math.deg(math.atan2(-wind.X, wind.Z)) % 360 + 0.5)
	s.zuTief = not info.boden and info.hoeheGrund < 180 and v.Y < -9 and info.hoeheGrund / -v.Y < 7
	-- Ziel
	local ziel = M.ziel
	s.zielFlughafen, s.zielPunkt, s.einsatz, s.zielName, s.ils = nil, nil, nil, "", nil
	if ziel then
		s.zielName = ziel.name
		if ziel.flughafen then
			s.zielFlughafen = ziel.flughafen
			s.zielPunkt = Vector3.new(ziel.flughafen.x, 0, ziel.flughafen.z)
			local vor, quer, _, gleit = Autopilot.anflugdaten(zz.pos, p.ziel or Welt.bahn(ziel.flughafen, ziel.ende or 1))
			if vor > -200 and vor < 9000 and math.abs(quer) < vor * 0.4 + 200 then
				s.ils = { vor = vor, quer = quer, gleit = gleit }
			end
		end
		if ziel.punkt then
			s.einsatz = ziel.punkt
			s.zielPunkt = ziel.punkt
		end
	end
	local uhr = 0
	if zustand then
		uhr = ((workspace:GetServerTimeNow() - (zustand:GetAttribute("ZeitBasis") or 0) :: number) / Konfig.TAGESLAENGE * 24) % 24
		s.lageText = string.upper((zustand:GetAttribute("Lage") or "") :: string)
	else
		s.lageText = ""
	end
	s.uhr = string.format("%02d:%02d UHR", math.floor(uhr), math.floor(uhr % 1 * 60))
	s.meldungen = Anzeigen.meldungen(s)
	-- fuer die Aussenansicht
	s.ansicht = s.ansicht or {}
	local a = s.ansicht
	a.klappen, a.fahrwerk, a.stoer, a.nick, a.roll, a.gier, a.n1, a.umkehr, a.boden, a.licht = zz.klappen, zz.fahrwerk, zz.stoer, e.nick, e.roll, e.gier, summe / #zz.n1, e.umkehr, info.boden, licht
	M.stand = s
	if s.abriss then
		Ton.warnung("abriss")
	elseif s.zuTief or s.ias > dd.vne then
		Ton.warnung("andere")
	end
end

function M.start(netz: Instance, zust: Instance)
	zustand = zust
	local stellung = netz:WaitForChild("Stellung") :: UnreliableRemoteEvent
	RunService.PreSimulation:Connect(function(dt)
		if modell then
			rechne(dt)
		end
	end)
	RunService.Heartbeat:Connect(function()
		if modell and d then
			if not modell.Parent then
				M.aussteigen()
				return
			end
			stand()
			if os.clock() - gesendet > 0.1 then
				gesendet = os.clock()
				stellung:FireServer({ e.schub, e.klappen, e.fahrwerk, e.stoerklappen, e.nick, e.roll, e.gier, e.umkehr, e.an, licht })
			end
		end
	end)
end

return M
