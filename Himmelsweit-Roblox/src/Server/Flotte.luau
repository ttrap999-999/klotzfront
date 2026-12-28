--!strict
-- Flugzeuge im Spiel: Bau, Besitz, Schaden, Truemmer, Tank, Landungen. Alles Wichtige entscheidet der Server.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Gemeinsam = game:GetService("ReplicatedStorage"):WaitForChild("Himmelsweit")
local Konfig = require(Gemeinsam.Konfig)
local Flugzeuge = require(Gemeinsam.Flugzeuge)
local FlugzeugForm = require(Gemeinsam.FlugzeugForm)
local Schaden = require(Gemeinsam.Schaden)
local Welt = require(Gemeinsam.Welt)
local Autopilot = require(Gemeinsam.Autopilot)
local Daten = require(script.Parent.Daten)

local S = Konfig.STUD
local M = {}

export type Flug = {
	spieler: Player, id: string, d: Flugzeuge.Daten, modell: Model, wurzel: Part, sitz: Seat,
	schaden: { [string]: number }, haupt: { [string]: BasePart }, tank: number, schub: number, an: boolean,
	ort: Vector3, vAlt: Vector3, verlauf: { { t: number, v: Vector3 } }, prellung: { [string]: number },
	luftSeit: number?, letzteLandung: any, verdacht: number, ungueltig: boolean, zerstoert: boolean, erzeugt: number, start: string?,
	maxTempo: number, belegt: { [Player]: Seat },
}

M.fluege = {} :: { [Player]: Flug }
M.beiLandung = nil :: ((Flug, any) -> ())?
M.beiAbsturz = nil :: ((Flug) -> ())?
M.beiBetrug = nil :: ((Flug) -> ())?
M.melde = nil :: ((Player?, string, ...any) -> ())?

local ordner = Instance.new("Folder")
ordner.Name = "Flugzeuge"
ordner.Parent = workspace
local truemmer = Instance.new("Folder")
truemmer.Name = "Truemmer"
truemmer.Parent = workspace

local GLATT = PhysicalProperties.new(0.7, 0.35, 0.1, 1, 1)

local function verbinde(a: BasePart, b: BasePart): WeldConstraint
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = a, b
	w.Parent = b
	return w
end

local function zeigeSchaden(f: Flug)
	for t, w in f.schaden do
		f.modell:SetAttribute("S_" .. t, math.floor(w * 10 + 0.5) / 10)
	end
end

-- Sitzende Figuren duerfen den Schwerpunkt nicht verschieben
local function gewicht(figur: Model?, frei: boolean)
	if figur then
		for _, q in figur:GetDescendants() do
			if q:IsA("BasePart") then
				q.Massless = frei
			end
		end
	end
end

function M.belegtPlatz(lage: CFrame, radius: number): boolean
	for _, f in M.fluege do
		if (f.wurzel.Position - lage.Position).Magnitude < radius + f.d.spannweite * S * 0.5 then
			return true
		end
	end
	return false
end

local function baue(d: Flugzeuge.Daten, lage: CFrame, schaden: { [string]: number }): (Model, Part, Seat, { [string]: BasePart })
	local modell = Instance.new("Model")
	modell.Name = d.id
	modell.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local wurzel = Instance.new("Part")
	wurzel.Name = "Wurzel"
	wurzel.Size = Vector3.new(4, 4, 6)
	wurzel.CFrame = lage
	wurzel.Transparency = 1
	wurzel.Anchored = true
	wurzel.CanCollide, wurzel.CanTouch, wurzel.CanQuery = false, false, false
	wurzel.RootPriority = 100
	wurzel.CustomPhysicalProperties = PhysicalProperties.new(4, 0.3, 0.1)
	wurzel.Parent = modell
	modell.PrimaryPart = wurzel
	local a = Instance.new("Attachment")
	a.Name = "Mitte"
	a.Parent = wurzel
	local k = Instance.new("VectorForce")
	k.Name = "Kraft"
	k.Attachment0 = a
	k.ApplyAtCenterOfMass = true
	k.RelativeTo = Enum.ActuatorRelativeTo.World
	k.Force = Vector3.zero
	k.Parent = wurzel

	local haupt: { [string]: BasePart } = {}
	local motoren = {}
	for _, q in FlugzeugForm.koerper(d) do
		local name = q[1] :: string
		if schaden[name] > 0 then
			local p = Instance.new("Part")
			p.Name = name
			p.Size = q[2] * S
			p.CFrame = lage * CFrame.new(q[3].Position * S)
			p.Transparency = 1
			p.Massless = true
			p.CustomPhysicalProperties = GLATT
			p.CanQuery = false
			p:SetAttribute("Teil", name)
			p.Parent = modell
			if not haupt[name] then
				haupt[name] = p
				if name:sub(1, 5) == "Motor" then
					motoren[tonumber(name:sub(6)) :: number] = p
				else
					verbinde(wurzel, p).Name = "Bruch"
				end
			else
				verbinde(haupt[name], p)
			end
		end
	end
	for i, p in motoren do
		local traeger = Flugzeuge.motorTraeger(d, i)
		local w = verbinde(if traeger and haupt[traeger] then haupt[traeger] else wurzel, p)
		w.Name = "Bruch"
	end
	-- Sitze: Pilot und bis zu drei Mitflieger
	local c = d.form.cockpit
	local sitz: Seat
	for i = 1, 4 do
		local s = Instance.new("Seat")
		s.Name = if i == 1 then "Pilot" else "Mitflieger" .. i
		s.Size = Vector3.new(1.4, 0.2, 1.4)
		s.Transparency = 1
		s.Massless = true
		s.CanCollide, s.CanTouch, s.CanQuery = false, false, false
		local x = if i % 2 == 1 then c.x else -c.x
		s.CFrame = lage * CFrame.new(x * S, (c.y - 0.78) * S - 0.5, (c.z + (if i > 2 then 1.05 else 0.12)) * S)
		s.Disabled = i > 1
		s.Parent = modell
		verbinde(wurzel, s)
		if i == 1 then
			sitz = s
		end
	end
	return modell, wurzel, sitz, haupt
end

function M.abbauen(spieler: Player)
	local f = M.fluege[spieler]
	if not f then
		return
	end
	M.fluege[spieler] = nil
	M.sichern(f)
	for _, s in f.modell:GetDescendants() do
		if s:IsA("Seat") and s.Occupant then
			local h = s.Occupant :: Humanoid
			h.Sit = false
			gewicht(h.Parent :: Model, false)
		end
	end
	f.modell:Destroy()
end

-- Zustand ins Profil uebernehmen
function M.sichern(f: Flug)
	local p = Daten.hole(f.spieler)
	local e = p and p.flugzeuge[f.id]
	if e then
		e.schaden = table.clone(f.schaden)
		e.tank = f.tank
	end
end

function M.starten(spieler: Player, id: string, fh: any, platz: number, ende: number): (boolean, string?)
	local p = Daten.hole(spieler)
	local d = Flugzeuge.Nach[id]
	local e = p and p.flugzeuge[id]
	if not d or not e then
		return false, "Dieses Flugzeug gehört dir nicht."
	end
	local schaden = {}
	for _, t in Flugzeuge.teile(d) do
		schaden[t] = e.schaden[t] or 100
		if schaden[t] <= 0 then
			return false, "Das Flugzeug ist nicht flugfähig. Bitte zuerst im Hangar reparieren."
		end
	end
	local figur = spieler.Character
	local mensch = figur and figur:FindFirstChildOfClass("Humanoid")
	if not figur or not mensch or mensch.Health <= 0 then
		return false, "Deine Spielfigur ist noch nicht bereit."
	end
	M.abbauen(spieler)
	local lage: CFrame? = nil
	if platz == 0 then
		for _, w in { 0, 420, 840 } do
			local l = Welt.startlage(fh, 0, ende) * CFrame.new(0, 0, -w)
			if not M.belegtPlatz(l, d.spannweite * S * 0.5 + 20) then
				lage = l
				break
			end
		end
	end
	if not lage then
		for i = 1, Welt.PARKPLAETZE do
			local n = (math.max(platz, 1) - 1 + i - 1) % Welt.PARKPLAETZE + 1
			local l = Welt.startlage(fh, n, ende)
			if not M.belegtPlatz(l, d.spannweite * S * 0.5 + 10) then
				lage = l
				break
			end
		end
	end
	if not lage then
		return false, "Hier ist gerade alles belegt. Versuch es gleich noch einmal."
	end
	lage = lage * CFrame.new(0, Flugzeuge.standhoehe(d) * S, 0)
	local modell, wurzel, sitz, haupt = baue(d, lage :: CFrame, schaden)
	modell:SetAttribute("Muster", id)
	modell:SetAttribute("Pilot", spieler.UserId)
	modell:SetAttribute("PilotName", spieler.DisplayName)
	for k, w in { Schub = 0, Klappen = 0, Fahrwerk = true, Stoer = 0, Nick = 0, Roll = 0, Gier = 0, Umkehr = false, An = false, Licht = false } :: any do
		modell:SetAttribute(k, w)
	end
	CollectionService:AddTag(modell, "Flugzeug")
	modell.Parent = ordner

	local f: Flug = {
		spieler = spieler, id = id, d = d, modell = modell, wurzel = wurzel, sitz = sitz, schaden = schaden, haupt = haupt,
		tank = e.tank, schub = 0, an = false, ort = wurzel.Position, vAlt = Vector3.zero, verlauf = {}, prellung = {},
		luftSeit = nil, letzteLandung = nil, verdacht = 0, ungueltig = false, zerstoert = false, erzeugt = os.clock(), start = fh.id,
		maxTempo = d.vne * Konfig.KT * 1.5 + 15, belegt = {},
	}
	M.fluege[spieler] = f
	zeigeSchaden(f)
	modell:SetAttribute("Tank", f.tank)

	-- Zusammenstoesse. Der Server misst mit der Geschwindigkeit kurz vor dem Treffer.
	for _, q in modell:GetChildren() do
		if q:IsA("BasePart") and q.CanCollide then
			q.Touched:Connect(function(o)
				if not o:IsDescendantOf(modell) and o.CanCollide and M.fluege[spieler] == f then
					M.treffer(f, q :: BasePart, o)
				end
			end)
		end
	end

	-- Mitflieger
	local frage = Instance.new("ProximityPrompt")
	frage.ActionText, frage.ObjectText = "Mitfliegen", d.name .. " von " .. spieler.DisplayName
	frage.MaxActivationDistance = math.max(d.spannweite * S * 0.4, 24)
	frage.RequiresLineOfSight = false
	frage.Parent = haupt.Rumpf
	frage.Triggered:Connect(function(wer)
		if wer ~= spieler and not M.fluege[wer] and f.vAlt.Magnitude < 3 then
			M.mitfliegen(f, wer)
		end
	end)

	figur:PivotTo(sitz.CFrame + Vector3.new(0, 2, 0))
	gewicht(figur, true)
	sitz:Sit(mensch :: Humanoid)
	wurzel.Anchored = false
	for _, q in modell:GetChildren() do
		if q:IsA("BasePart") then
			q.Anchored = false
		end
	end
	wurzel:SetNetworkOwner(spieler)
	return true, nil
end

function M.mitfliegen(f: Flug, wer: Player)
	local figur = wer.Character
	local mensch = figur and figur:FindFirstChildOfClass("Humanoid")
	if not mensch then
		return
	end
	for i = 2, 4 do
		local s = f.modell:FindFirstChild("Mitflieger" .. i) :: Seat?
		if s and not s.Occupant then
			s.Disabled = false
			gewicht(figur, true)
			s:Sit(mensch :: Humanoid)
			f.belegt[wer] = s
			if M.melde then
				M.melde(wer, "mitflug", f.modell)
			end
			return
		end
	end
	if M.melde then
		M.melde(wer, "hinweis", "Alle Plätze sind besetzt.")
	end
end

-- Aussteigen: neben das Flugzeug stellen
function M.aussteigen(spieler: Player): boolean
	local flug: Flug? = M.fluege[spieler]
	for _, g in M.fluege do
		if g.belegt[spieler] then
			flug = g
		end
	end
	if not flug or flug.vAlt.Magnitude > 3 then
		return false
	end
	local figur = spieler.Character
	local mensch = figur and figur:FindFirstChildOfClass("Humanoid")
	local d = flug.d
	if mensch and figur then
		mensch.Sit = false
		gewicht(figur, false)
		task.wait(0.15)
		local ort = flug.wurzel.CFrame * Vector3.new(-(d.form.radius + 4) * S, 0, d.form.cockpit.z * S)
		figur:PivotTo(CFrame.new(ort.X, Welt.boden(ort.X, ort.Z) + 4, ort.Z))
	end
	if flug.spieler == spieler then
		M.abbauen(spieler)
	else
		flug.belegt[spieler] = nil
	end
	return true
end

-- ===== Schaden =====
local function vorher(f: Flug): Vector3
	local b = f.vAlt
	for _, e in f.verlauf do
		if e.v.Magnitude > b.Magnitude then
			b = e.v
		end
	end
	return b
end

function M.schade(f: Flug, teil: string, punkte: number, ort: Vector3?, tempo: Vector3?)
	if f.zerstoert or punkte < 0.4 or not f.schaden[teil] or f.schaden[teil] <= 0 then
		return
	end
	local alt = f.schaden[teil]
	local neu = math.clamp(alt - punkte, 0, 100)
	f.schaden[teil] = neu
	f.modell:SetAttribute("S_" .. teil, math.floor(neu * 10 + 0.5) / 10)
	if M.melde then
		M.melde(nil, "aufprall", ort or f.wurzel.Position, math.min(punkte, 100), teil)
	end
	if neu <= 0 then
		if teil == "Rumpf" then
			M.absturz(f)
		else
			M.abbrechen(f, teil, tempo)
		end
	end
end

-- Bauteil abtrennen und als Truemmer fliegen lassen
function M.abbrechen(f: Flug, teil: string, tempo: Vector3?)
	f.schaden[teil] = 0
	f.modell:SetAttribute("S_" .. teil, 0)
	if teil == "Fahrwerk" then
		return -- hat keinen eigenen Koerper; der Client blendet die Beine aus
	end
	local p = f.haupt[teil]
	if not p then
		return
	end
	-- haengende Motoren gehen mit ab
	if Schaden.art(teil) == "Fluegel" then
		for i in f.d.motoren do
			if Flugzeuge.motorTraeger(f.d, i) == teil and (f.schaden["Motor" .. i] or 0) > 0 then
				M.abbrechen(f, "Motor" .. i, tempo)
			end
		end
	end
	local v = (tempo or f.vAlt) * 0.55
	local m = Instance.new("Model")
	m.Name = "Truemmer"
	m:SetAttribute("Muster", f.id)
	m:SetAttribute("Teil", teil)
	m:SetAttribute("Bezug", p.CFrame:ToObjectSpace(f.wurzel.CFrame))
	for _, q in f.modell:GetChildren() do
		if q:IsA("BasePart") and q:GetAttribute("Teil") == teil then
			local b = q:FindFirstChild("Bruch")
			if b then
				b:Destroy()
			end
			q.Massless = false
			q.Parent = m
		end
	end
	m.PrimaryPart = p
	m.Parent = truemmer
	f.haupt[teil] = nil
	pcall(function()
		p:SetNetworkOwner(nil)
	end)
	p.AssemblyLinearVelocity = v + Vector3.new(math.random(-20, 20), math.random(5, 30), math.random(-20, 20))
	p.AssemblyAngularVelocity = Vector3.new(math.random(-3, 3), math.random(-3, 3), math.random(-3, 3))
	CollectionService:AddTag(m, "Truemmer")
	Debris:AddItem(m, Konfig.TRUEMMER_SEKUNDEN)
end

function M.absturz(f: Flug)
	if f.zerstoert then
		return
	end
	f.zerstoert = true
	f.modell:SetAttribute("Zerstoert", true)
	local v = vorher(f)
	for _, t in Flugzeuge.teile(f.d) do
		if t ~= "Rumpf" and f.schaden[t] > 0 then
			M.abbrechen(f, t, v)
		end
	end
	f.schaden.Rumpf = 0
	f.modell:SetAttribute("S_Rumpf", 0)
	M.sichern(f)
	if M.melde then
		M.melde(nil, "explosion", f.wurzel.Position, f.d.spannweite * S * 0.5)
	end
	if M.beiAbsturz then
		M.beiAbsturz(f)
	end
	task.delay(6, function()
		if M.fluege[f.spieler] == f then
			M.abbauen(f.spieler)
			local fh = Welt.FlughafenNach[f.start or "HIM"]
			local figur = f.spieler.Character
			if figur then
				local h = Welt.hangar(fh)
				figur:PivotTo(CFrame.new(h + Vector3.new(0, 5, 0)))
			end
			if M.melde then
				M.melde(f.spieler, "zurueck", fh.id)
			end
		end
	end)
end

function M.treffer(f: Flug, eigen: BasePart, anderes: BasePart)
	local teil = eigen:GetAttribute("Teil") :: string
	local jetzt = os.clock()
	if not teil or f.zerstoert or jetzt - f.erzeugt < 1.5 or jetzt - (f.prellung[teil] or 0) < 0.35 then
		return
	end
	f.prellung[teil] = jetzt
	local v = (vorher(f) - anderes.AssemblyLinearVelocity) / S
	if v.Magnitude < 0.8 then
		return
	end
	-- Flaechennormale mit einem Strahl in Flugrichtung bestimmen
	local par = RaycastParams.new()
	par.FilterType = Enum.RaycastFilterType.Exclude
	par.FilterDescendantsInstances = { f.modell, truemmer }
	local weit = eigen.Size.Magnitude + 20
	local r = workspace:Raycast(eigen.Position - v.Unit * 4, v.Unit * weit, par) or workspace:Raycast(eigen.Position + Vector3.new(0, 5, 0), Vector3.new(0, -weit, 0), par)
	local n = if r then r.Normal else -v.Unit
	local vn = math.abs(v:Dot(n))
	local vt = (v - n * v:Dot(n)).Magnitude
	local hart = if anderes:IsA("Terrain") then 0.7 else 1
	M.schade(f, teil, Schaden.aufprall(teil, vn, vt, f.d.masse, hart), r and r.Position or eigen.Position, v * S)
end

-- ===== Meldungen vom Piloten =====
local function z01(w: any, lo: number, hi: number): number
	return if type(w) == "number" and w == w then math.clamp(math.floor(w * 50 + 0.5) / 50, lo, hi) else 0
end

function M.stellung(spieler: Player, s: any)
	local f = M.fluege[spieler]
	if not f or type(s) ~= "table" then
		return
	end
	f.schub = z01(s[1], 0, 1)
	f.an = s[9] == true and f.tank > 0
	local werte = {
		Schub = f.schub, Klappen = z01(s[2], 0, 1), Fahrwerk = s[3] == true, Stoer = z01(s[4], 0, 1),
		Nick = z01(s[5], -1, 1), Roll = z01(s[6], -1, 1), Gier = z01(s[7], -1, 1), Umkehr = s[8] == true, An = f.an, Licht = s[10] == true,
	}
	for k, w in werte :: any do
		if f.modell:GetAttribute(k) ~= w then
			f.modell:SetAttribute(k, w)
		end
	end
end

function M.hoeheGrund(f: Flug): number
	local o = f.wurzel.Position
	return (o.Y - Welt.boden(o.X, o.Z)) / S - Flugzeuge.standhoehe(f.d)
end

function M.steht(f: Flug): boolean
	return f.vAlt.Magnitude / S < 1.2 and M.hoeheGrund(f) < 1.5
end

function M.beiHangar(f: Flug): boolean
	local fh = Welt.flughafenBei(f.wurzel.Position.X, f.wurzel.Position.Z)
	return fh ~= nil and M.steht(f) and (Welt.hangar(fh) - f.wurzel.Position).Magnitude < Konfig.HANGAR_UMKREIS * 2
end

local function schritt(f: Flug, dt: number)
	local w = f.wurzel
	if not w.Parent or w.Position.Y < -900 then
		M.absturz(f)
		return
	end
	local jetzt = os.clock()
	local v = w.AssemblyLinearVelocity
	table.insert(f.verlauf, { t = jetzt, v = v })
	while f.verlauf[1] and jetzt - f.verlauf[1].t > 0.3 do
		table.remove(f.verlauf, 1)
	end
	f.vAlt = v
	if f.zerstoert then
		return
	end
	local h = M.hoeheGrund(f)
	-- Landung erkennen
	if h > 3 then
		f.luftSeit = f.luftSeit or jetzt
	elseif f.luftSeit and h < 0.35 then
		local dauer = jetzt - f.luftSeit
		f.luftSeit = nil
		local sinken = 0
		for _, e in f.verlauf do
			sinken = math.max(sinken, -e.v.Y / S)
		end
		if (f.modell:GetAttribute("Fahrwerk") or f.d.form.fest) and f.schaden.Fahrwerk > 0 then
			M.schade(f, "Fahrwerk", Schaden.aufsetzen(sinken, f.d.masse), w.Position, v)
		end
		local fh = Welt.flughafenBei(w.Position.X, w.Position.Z)
		if fh and dauer > 20 and not f.zerstoert then
			local _, bank, kurs = Autopilot.lage(w.CFrame)
			local ende = if math.abs(Autopilot.winkel(kurs - fh.kurs)) < 90 then 1 else 2
			local vor, quer = Autopilot.anflugdaten(w.Position / S, Welt.bahn(fh, ende))
			local aufBahn = math.abs(quer) < Welt.BAHN_BREITE / S / 2 + 3 and vor < 30 and vor > -Welt.BAHN_LAENGE / S
			local tempo = v.Magnitude / S / Konfig.KT - f.d.vref
			local punkte, text = Schaden.landung(sinken, quer, -vor, bank, tempo)
			if not aufBahn then
				punkte, text = math.min(punkte, 20), "Neben der Bahn gelandet"
			end
			f.letzteLandung = { flughafen = fh.id, punkte = punkte, text = text, sinken = sinken, quer = quer, hinter = -vor, zeit = jetzt, dauer = dauer }
			if M.beiLandung then
				M.beiLandung(f, f.letzteLandung)
			end
		end
	end
	-- Wasser
	local o = w.Position
	if o.Y / S < f.d.form.hoehe * 0.6 and Welt.boden(o.X, o.Z) <= 0 then
		local tempo = vorher(f) / S
		local punkte = Schaden.aufprall("Rumpf", math.abs(tempo.Y) + tempo.Magnitude * 0.22, tempo.Magnitude, f.d.masse, 0.75)
		if jetzt - (f.prellung.Wasser or 0) > 0.6 then
			f.prellung.Wasser = jetzt
			M.schade(f, "Rumpf", math.max(punkte, 12), o, v)
			if M.melde then
				M.melde(nil, "platsch", o)
			end
		end
	end
	-- Feuer frisst sich weiter
	for i in f.d.motoren do
		local t = "Motor" .. i
		if f.schaden[t] > 0 and f.schaden[t] < 25 and f.an then
			M.schade(f, t, dt * 0.8)
		end
	end
	-- Tank
	if f.an then
		f.tank = math.max(f.tank - dt * (0.012 + 0.055 * f.schub), 0)
		if f.tank <= 0 then
			f.an = false
			f.modell:SetAttribute("An", false)
		end
	end
	local anz = math.floor(f.tank * 2) / 2
	if f.modell:GetAttribute("Tank") ~= anz then
		f.modell:SetAttribute("Tank", anz)
	end
end

-- Unmoegliche Spruenge erkennen
local function pruefeWeg(f: Flug, dt: number)
	local o = f.wurzel.Position
	local weg = (o - f.ort).Magnitude / S
	f.ort = o
	if f.zerstoert or os.clock() - f.erzeugt < 3 then
		return
	end
	if weg > f.maxTempo * dt * 1.5 + 60 then
		f.verdacht += 1
		f.ungueltig = true
		if M.beiBetrug then
			M.beiBetrug(f)
		end
		if f.verdacht >= 3 then
			if M.melde then
				M.melde(f.spieler, "hinweis", "Die Verbindung war gestört. Dein Flugzeug wurde in den Hangar gebracht.")
			end
			M.abbauen(f.spieler)
		end
	elseif f.verdacht > 0 then
		f.verdacht = math.max(f.verdacht - dt * 0.02, 0)
	end
end

function M.start()
	RunService.Heartbeat:Connect(function(dt)
		for _, f in M.fluege do
			local ok, warum = pcall(schritt, f, dt)
			if not ok then
				warn("Flotte: " .. tostring(warum))
			end
		end
	end)
	task.spawn(function()
		local alt = os.clock()
		while true do
			task.wait(1)
			local jetzt = os.clock()
			for _, f in table.clone(M.fluege) :: any do
				pruefeWeg(f, jetzt - alt)
			end
			alt = jetzt
		end
	end)
	Players.PlayerRemoving:Connect(function(s)
		for _, f in M.fluege do
			f.belegt[s] = nil
		end
		M.abbauen(s)
	end)
end

return M
