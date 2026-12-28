--!strict
-- Zeigt alle Flugzeuge: bewegliche Ruder, Klappen, Fahrwerk, Triebwerke, Lichter, Schadensstufen, Rauch, Truemmer
local CollectionService = game:GetService("CollectionService")
local Gemeinsam = game:GetService("ReplicatedStorage"):WaitForChild("Himmelsweit")
local Konfig = require(Gemeinsam.Konfig)
local Flugzeuge = require(Gemeinsam.Flugzeuge)
local FlugzeugForm = require(Gemeinsam.FlugzeugForm)
local FlugzeugModell = require(Gemeinsam.FlugzeugModell)
local Geometrie = require(Gemeinsam.Geometrie)
local Schaden = require(Gemeinsam.Schaden)
local Netze = require(script.Parent.Netze)
local Textur = require(script.Parent.Textur)
local Effekte = require(script.Parent.Effekte)

local S = Konfig.STUD
local M = {}
M.stufe = Konfig.GRAFIK.Mittel
M.eigen = nil :: Model?
M.eigenerStand = nil :: any -- genaue Werte des eigenen Flugzeugs (ohne Netzverzoegerung)

type Ansicht = {
	modell: Model, wurzel: BasePart, d: Flugzeuge.Daten, ordner: Folder,
	stuecke: { any }, teile: { BasePart }, lagen: { CFrame }, an: { boolean },
	klappen: number, fahrwerk: number, stoer: number, nick: number, roll: number, gier: number, n1: number, dreh: number, rad: number, umkehr: number,
	stufen: { [string]: number }, rauch: { [string]: any }, weg: boolean, fertig: boolean, nacht: boolean?, zuletzt: number,
}
M.liste = {} :: { [Model]: Ansicht }
local bauplan: { [string]: { any } } = {}
local baut: { [string]: boolean } = {}

local ordner = Instance.new("Folder")
ordner.Name = "FlugzeugAnsichten"
ordner.Parent = workspace

local function stueckliste(d: Flugzeuge.Daten): { any }
	local k = d.id .. M.stufe.feinheit
	local fein = M.stufe.feinheit
	while baut[k] do
		task.wait()
	end
	if not bauplan[k] then
		baut[k] = true
		-- Echtes Modell; nur wenn es sich nicht laden laesst, das berechnete
		local t0 = os.clock()
		local ok, s = pcall(FlugzeugModell.baue, d, fein, function()
			if os.clock() - t0 > 0.006 then
				task.wait()
				t0 = os.clock()
			end
		end)
		if not ok then
			warn("Himmelsweit: Modell " .. d.id .. " nicht ladbar: " .. tostring(s))
			s = FlugzeugForm.baue(d, fein)
		end
		bauplan[k] = s
		baut[k] = nil
	end
	return bauplan[k]
end

local STOFF = { Metal = Enum.Material.Metal, Glass = Enum.Material.Glass, Neon = Enum.Material.Neon, SmoothPlastic = Enum.Material.SmoothPlastic, Rubber = Enum.Material.Rubber } :: { [string]: Enum.Material }

local function kopie(d: Flugzeuge.Daten, i: number, st: any, art: string): (BasePart?, Vector3)
	local schluessel = table.concat({ d.id, M.stufe.feinheit, i, art }, "/")
	local vorlage, mitte = Netze.vorlage(schluessel, function()
		if art == "beule" then
			return Geometrie.verbeulen(st.netz, math.clamp(d.spannweite * 0.007, 0.07, 0.3), i * 3.1)
		elseif art == "kratzer" then
			return Geometrie.kratzer(st.netz, math.clamp(math.floor(#st.netz.t / 14), 4, 90), i * 17 + 3)
		end
		return st.netz
	end, S, if st.bild then 1 else Textur.KACHEL)
	if not vorlage then
		return nil, mitte
	end
	local p = vorlage:Clone() :: MeshPart
	local f = st.farbe
	local farbe = Color3.new(f[1], f[2], f[3])
	if art == "kratzer" then
		p.Color, p.Material = Color3.fromRGB(70, 68, 66), Enum.Material.Metal
		p.CastShadow = false
		return p, mitte
	elseif art == "beule" then
		farbe = farbe:Lerp(Color3.fromRGB(58, 54, 50), 0.35)
	end
	p.Color, p.Material = farbe, STOFF[st.stoff] or Enum.Material.SmoothPlastic
	p.Reflectance = st.glanz * 0.5
	p.Transparency = st.durch
	p.CastShadow = st.durch == 0 and st.stoff ~= "Neon"
	if st.bild then
		local seite = Textur.seite(d.id, st.bild, M.stufe.pbr)
		if seite then
			local haut = seite.haut
			if haut then
				local s = haut:Clone()
				s.Color = if art == "beule" then Color3.fromRGB(176, 170, 163) else Color3.new(1, 1, 1)
				s.Parent = p
			elseif seite.inhalt then
				(p :: any).TextureContent = seite.inhalt
				p.Color = Color3.new(1, 1, 1)
			end
		end
	elseif st.pbr then
		if M.stufe.pbr then
			local s = Textur.blech(farbe)
			if s then
				s.Parent = p
			end
		else
			p.Material = Enum.Material.SmoothPlastic
		end
	end
	return p, mitte
end

-- Einfaches Ersatzmodell, wenn keine berechneten Netze erlaubt sind
local function einfach(a: Ansicht)
	for _, k in FlugzeugForm.koerper(a.d) do
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		local g = k[2] * S
		local lage = k[3]
		local f = a.d.form.farbe
		p.Color = Color3.new(f[1], f[2], f[3])
		if k[1] == "Rumpf" or k[1]:sub(1, 5) == "Motor" then
			p.Shape = Enum.PartType.Cylinder
			g = Vector3.new(g.Z, g.Y * 1.2, g.X * 1.3)
			lage *= CFrame.Angles(0, math.pi / 2, 0)
		elseif k[1] == "Leitwerk" then
			local z = a.d.form.zier
			p.Color = Color3.new(z[1], z[2], z[3])
		end
		p.Size = g
		p.Parent = a.ordner
		table.insert(a.stuecke, { teil = k[1], gelenk = CFrame.new(lage.Position * S) * lage.Rotation, mitte = CFrame.identity, seite = 0, nr = 0, grund = p, p = p })
	end
end

local function teilStufe(a: Ansicht, teil: string): number
	local w = a.modell:GetAttribute("S_" .. teil)
	return if type(w) == "number" then Schaden.stufe(w) else 0
end

local function sammle(a: Ansicht)
	table.clear(a.teile)
	for _, s in a.stuecke do
		if s.p then
			table.insert(a.teile, s.p)
		end
		if s.kratzer then
			table.insert(a.teile, s.kratzer)
		end
	end
	a.lagen = table.create(#a.teile, CFrame.identity)
end

-- Schadensstufe eines Bauteils sichtbar machen
local function setzeStufe(a: Ansicht, teil: string)
	local neu = teilStufe(a, teil)
	if a.stufen[teil] == neu then
		return
	end
	a.stufen[teil] = neu
	for i, s in a.stuecke do
		if s.teil == teil then
			local zeigen = neu < 3
			local will = if neu == 2 and s.netz and s.art ~= "licht" and s.art ~= "scheibe" and s.art ~= "fenster" then "beule" else "ganz"
			if will == "beule" and not s.beule then
				local p, m = kopie(a.d, i, s.st, "beule")
				if p then
					p.Parent = a.ordner
					s.beule, s.mitteBeule = p, CFrame.new(m)
				end
			end
			local p = if will == "beule" and s.beule then s.beule else s.grund
			if s.p ~= p and s.p then
				s.p.Parent = nil
			end
			s.p = p
			if p then
				p.Parent = if zeigen then a.ordner else nil
			end
			s.zeigen = zeigen
			if neu >= 1 and neu < 3 and s.netz and #s.netz.t > 40 and not s.kratzer and (s.st.pbr or s.st.stoff == "Metal") then
				local k, m = kopie(a.d, i, s.st, "kratzer")
				if k then
					k.Parent = a.ordner
					s.kratzer, s.mitteKratzer = k, CFrame.new(m)
				end
			end
			if s.kratzer then
				s.kratzer.Parent = if neu == 1 or neu == 2 then a.ordner else nil
				if neu == 0 or neu == 3 then
					s.kratzer = nil
				end
			end
		end
	end
	sammle(a)
end

local function neu(modell: Model)
	if M.liste[modell] then
		return
	end
	local d = Flugzeuge.Nach[modell:GetAttribute("Muster") :: string]
	local wurzel = modell:WaitForChild("Wurzel", 20) :: BasePart?
	if not d or not wurzel or not modell.Parent then
		return
	end
	local o = Instance.new("Folder")
	o.Name = d.id
	o.Parent = ordner
	local a: Ansicht = {
		modell = modell, wurzel = wurzel, d = d, ordner = o, stuecke = {}, teile = {}, lagen = {}, an = {},
		klappen = 0, fahrwerk = 1, stoer = 0, nick = 0, roll = 0, gier = 0, n1 = 0, dreh = 0, rad = 0, umkehr = 0,
		stufen = {}, rauch = {}, weg = false, fertig = false, nacht = nil, zuletzt = 0,
	}
	M.liste[modell] = a
	-- Netze zuerst grob gross, dann klein
	local plan = stueckliste(d)
	for i, st in plan do
		if a.weg then
			return
		end
		local p, mitte = kopie(d, i, st, "ganz")
		if not Netze.moeglich then
			break
		end
		if p then
			p.CFrame = wurzel.CFrame * CFrame.new(st.gelenk.Position * S) * st.gelenk.Rotation * CFrame.new(mitte)
			p.Parent = o
			table.insert(a.stuecke, {
				st = st, netz = st.netz, teil = st.teil, art = st.art, seite = st.seite, nr = st.nr, stoff = st.stoff,
				gelenk = CFrame.new(st.gelenk.Position * S) * st.gelenk.Rotation, mitte = CFrame.new(mitte), grund = p, p = p, zeigen = true,
			})
		end
	end
	if #a.stuecke == 0 then
		einfach(a)
	end
	sammle(a)
	a.fertig = true
	for _, t in Flugzeuge.teile(d) do
		setzeStufe(a, t)
		modell:GetAttributeChangedSignal("S_" .. t):Connect(function()
			if not a.weg then
				setzeStufe(a, t)
			end
		end)
	end
end

local function loesche(modell: Instance)
	local a = M.liste[modell :: Model]
	if a then
		a.weg = true
		M.liste[modell :: Model] = nil
		a.ordner:Destroy()
		for _, r in a.rauch do
			r:Destroy()
		end
	end
end

-- Grafikstufe gewechselt: alles neu aufbauen
function M.neuAufbauen()
	local alle = {}
	for m in M.liste do
		table.insert(alle, m)
	end
	for _, m in alle do
		loesche(m)
	end
	for _, m in alle do
		if m.Parent then
			task.spawn(neu, m)
		end
	end
end

-- Truemmer bekommen das Aussehen des abgebrochenen Bauteils
local truemmer: { [Model]: { teile: { BasePart }, versatz: { CFrame }, lagen: { CFrame }, ordner: Folder } } = {}
local function neuerTruemmer(m: Model)
	local d = Flugzeuge.Nach[m:GetAttribute("Muster") :: string]
	local teil, bezug = m:GetAttribute("Teil"), m:GetAttribute("Bezug") :: CFrame
	local t0 = os.clock()
	while not m.PrimaryPart and os.clock() - t0 < 5 do
		task.wait()
	end
	if not d or not m.PrimaryPart or not bezug then
		return
	end
	local o = Instance.new("Folder")
	o.Name = "Truemmer"
	o.Parent = ordner
	local e = { teile = {}, versatz = {}, lagen = {}, ordner = o }
	for i, st in stueckliste(d) do
		if st.teil == teil and st.art ~= "licht" and st.art ~= "scheibe" and st.art ~= "rad" then
			local p, mitte = kopie(d, i, st, if #st.netz.t > 30 then "beule" else "ganz")
			if p then
				p.Parent = o
				table.insert(e.teile, p)
				table.insert(e.versatz, bezug * CFrame.new(st.gelenk.Position * S) * st.gelenk.Rotation * CFrame.new(mitte))
				table.insert(e.lagen, CFrame.identity)
			end
		end
	end
	if m.Parent then
		truemmer[m] = e
		if tostring(teil):sub(1, 5) == "Motor" then
			Effekte.brand(m.PrimaryPart, 1)
		end
	else
		o:Destroy()
	end
end

local function nah(a: number, b: number, s: number): number
	return a + math.clamp(b - a, -s, s)
end

local rad, pi = math.rad, math.pi
local einklappBug, einklappHaupt = rad(100), rad(86)

-- Jedes Bild aufrufen
function M.schritt(dt: number, kamera: Vector3, nacht: boolean)
	local zeit = os.clock()
	for modell, a in M.liste do
		if not a.fertig or not a.wurzel.Parent then
			continue
		end
		local m = modell
		local eigen = m == M.eigen
		local lage = a.wurzel.CFrame
		local weit = (lage.Position - kamera).Magnitude
		-- weit entfernte Flugzeuge seltener bewegen
		a.zuletzt += dt
		if not eigen and weit > 3000 and a.zuletzt < 0.05 then
			continue
		end
		local d = a.d
		local dz = a.zuletzt
		a.zuletzt = 0
		local e = eigen and M.eigenerStand
		if e then
			a.klappen, a.fahrwerk, a.stoer, a.nick, a.roll, a.gier, a.n1 = e.klappen, e.fahrwerk, e.stoer, nah(a.nick, e.nick, dz * 5), nah(a.roll, e.roll, dz * 5), nah(a.gier, e.gier, dz * 5), e.n1
			a.umkehr = nah(a.umkehr, if e.umkehr then 1 else 0, dz)
		else
			local function w(n: string): any
				return m:GetAttribute(n)
			end
			a.klappen = nah(a.klappen, w("Klappen") or 0, dz / 5)
			a.fahrwerk = if d.form.fest then 1 else nah(a.fahrwerk, if w("Fahrwerk") then 1 else 0, dz / 6)
			a.stoer = nah(a.stoer, w("Stoer") or 0, dz / 0.8)
			a.nick, a.roll, a.gier = nah(a.nick, w("Nick") or 0, dz * 4), nah(a.roll, w("Roll") or 0, dz * 4), nah(a.gier, w("Gier") or 0, dz * 4)
			a.n1 = nah(a.n1, if w("An") then 0.2 + 0.8 * (w("Schub") or 0) else 0, dz * 0.3)
		end
		a.dreh = (a.dreh + dz * a.n1 * (if d.propeller then 52 else 38)) % (2 * pi)
		local hoehe = lage.Position.Y
		local tempo = -lage:VectorToObjectSpace(a.wurzel.AssemblyLinearVelocity).Z / S
		if a.fahrwerk > 0.95 and hoehe < 1500 then
			a.rad = (a.rad - dz * math.min(tempo / d.form.rad, 70) * (if (if e then e.boden else tempo < d.vr * 0.6) then 1 else 0.05)) % (2 * pi)
		end
		local licht = m:GetAttribute("Licht") or (e and e.licht)
		local blitz = (zeit * 0.9 + a.d.masse) % 1
		local lagen = a.lagen
		local n = 0
		local beine: { [number]: CFrame } = {}
		local f = d.form
		-- Fahrwerksbeine: Bug nach vorn, Hauptfahrwerk nach innen
		local zu = 1 - a.fahrwerk
		local radlenk = -a.gier * rad(35) / (1 + math.max(tempo, 0) / 12)
		for _, s in a.stuecke do
			if s.art == "bugrad" then
				beine[0] = s.gelenk * CFrame.Angles(zu * einklappBug, 0, 0) * CFrame.Angles(0, radlenk, 0)
			elseif s.art == "hauptrad" then
				beine[s.seite] = s.gelenk * CFrame.Angles(0, 0, s.seite * -zu * einklappHaupt)
			end
		end
		for _, s in a.stuecke do
			local p = s.p
			if not p then
				continue
			end
			n += 1
			local g: CFrame = s.gelenk
			local art = s.art
			if art == "querruder" then
				g *= CFrame.Angles(-a.roll * s.seite * rad(20), 0, 0)
			elseif art == "klappe" then
				g *= CFrame.new(0, -a.klappen * f.tiefeInnen * 0.02 * S, a.klappen * f.tiefeInnen * 0.04 * S) * CFrame.Angles(a.klappen * rad(36), 0, 0)
			elseif art == "stoer" then
				local r = math.max(a.stoer, math.max(a.roll * s.seite, 0) * 0.25)
				g *= CFrame.Angles(-r * rad(50), 0, 0)
			elseif art == "hoehenruder" then
				g *= CFrame.Angles(-a.nick * rad(24), 0, 0)
			elseif art == "seitenruder" then
				g *= CFrame.Angles(a.gier * rad(26), 0, 0)
			elseif art == "fan" or art == "propeller" then
				g *= CFrame.Angles(0, 0, -a.dreh * (if s.seite < 0 then -1 else 1) + s.nr)
			elseif art == "scheibe" then
				p.Transparency = if a.n1 > 0.25 then 0.86 else 1
			elseif art == "rad" then
				g = (beine[s.seite] or CFrame.identity) * g * CFrame.Angles(a.rad, 0, 0)
				p.LocalTransparencyModifier = if zu > 0.97 then 1 else 0
			elseif art == "bugrad" or art == "hauptrad" then
				g = beine[if art == "bugrad" then 0 else s.seite]
				p.LocalTransparencyModifier = if zu > 0.97 then 1 else 0
				if s.stoff == "Neon" then
					p.Material = if licht then Enum.Material.Neon else Enum.Material.Glass
				end
			elseif art == "licht" then
				local an = if s.nr == 1 then true elseif s.nr == 2 then blitz < 0.06 or (blitz > 0.12 and blitz < 0.17) elseif s.nr == 3 then licht == true else blitz > 0.5 and blitz < 0.62
				p.Material = if an then Enum.Material.Neon else Enum.Material.Glass
				p.Transparency = if an then 0 else 0.35
			elseif art == "fenster" and a.nacht ~= nacht then
				p.Material = if nacht then Enum.Material.Neon else Enum.Material.Glass
				p.Color = if nacht then Color3.fromRGB(255, 222, 160) else Color3.fromRGB(8, 12, 16)
			end
			lagen[n] = lage * g * (if p == s.beule then s.mitteBeule else s.mitte)
			if s.kratzer then
				n += 1
				lagen[n] = lage * g * s.mitteKratzer
			end
		end
		a.nacht = nacht
		if n == #a.teile and n > 0 then
			workspace:BulkMoveTo(a.teile, lagen, Enum.BulkMoveMode.FireCFrameChanged)
		end
		-- Rauch und Feuer an beschaedigten Triebwerken
		for i in d.motoren do
			local t = "Motor" .. i
			local w = m:GetAttribute("S_" .. t)
			local soll = if type(w) ~= "number" or w <= 0 or w > 60 then 0 elseif w > 25 then 1 else 2
			local r = a.rauch[t]
			if soll > 0 and not r then
				local traeger = m:FindFirstChild(t) :: BasePart?
				if traeger then
					a.rauch[t] = Effekte.brand(traeger, soll)
				end
			elseif r then
				if soll == 0 then
					r:Destroy()
					a.rauch[t] = nil
				else
					r:SetAttribute("Stufe", soll)
				end
			end
		end
	end
	for m, t in truemmer do
		local p = m.PrimaryPart
		if not m.Parent or not p then
			t.ordner:Destroy()
			truemmer[m] = nil
		elseif #t.teile > 0 then
			local l = p.CFrame
			for i, v in t.versatz do
				t.lagen[i] = l * v
			end
			workspace:BulkMoveTo(t.teile, t.lagen, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end

function M.start()
	for _, m in CollectionService:GetTagged("Flugzeug") do
		task.spawn(neu, m :: Model)
	end
	CollectionService:GetInstanceAddedSignal("Flugzeug"):Connect(neu :: any)
	CollectionService:GetInstanceRemovedSignal("Flugzeug"):Connect(loesche)
	CollectionService:GetInstanceAddedSignal("Truemmer"):Connect(neuerTruemmer :: any)
end

return M
