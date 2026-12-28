--!strict
--!native
-- Baut Flughaefen, Stadt und Gelaende. Das Gelaende entsteht stueckweise, zuerst dort, wo Spieler sind.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Gemeinsam = game:GetService("ReplicatedStorage"):WaitForChild("Himmelsweit")
local Welt = require(Gemeinsam.Welt)

local M = {}
local V = Vector3.new
local M_ = Enum.Material

local function teil(ziel: Instance, cf: CFrame, g: Vector3, farbe: Color3, stoff: Enum.Material, o: any?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size, p.CFrame, p.Color, p.Material = g, cf, farbe, stoff
	if o then
		for k, w in o do
			(p :: any)[k] = w
		end
	end
	p.Parent = ziel
	return p
end

local LAMPE = { CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false }
local FLACH = { CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false }

local function flughafen(f: any)
	local ordner = Instance.new("Model")
	ordner.Name = "Flughafen_" .. f.id
	-- immer geladen, damit Bahn und Lichter schon weit vor der Landung zu sehen sind
	ordner.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local r = Welt.rahmen(f)
	local L, B, H = Welt.BAHN_LAENGE, Welt.BAHN_BREITE, Welt.BELAG
	local asphalt, beton, weiss, gelb = Color3.fromRGB(52, 53, 56), Color3.fromRGB(148, 147, 142), Color3.fromRGB(238, 238, 235), Color3.fromRGB(230, 180, 30)
	local function belag(x: number, z: number, b: number, l: number, farbe: Color3, stoff: Enum.Material)
		teil(ordner, r * CFrame.new(x, H - 2, z), V(b, 4, l), farbe, stoff)
	end
	local function strich(x: number, z: number, b: number, l: number, farbe: Color3, dreh: number?)
		teil(ordner, r * CFrame.new(x, H + 0.03, z) * CFrame.Angles(0, dreh or 0, 0), V(b, 0.08, l), farbe, M_.SmoothPlastic, FLACH)
	end
	local function lampe(x: number, y: number, z: number, farbe: Color3, g: number, art: string)
		local p = teil(ordner, r * CFrame.new(x, H + y, z), V(g, g, g), farbe, M_.Neon, LAMPE)
		p.Shape = Enum.PartType.Ball
		p:SetAttribute("Art", art)
		CollectionService:AddTag(p, "Flughafenlicht")
		return p
	end
	-- Bahn, Rollwege, Vorfeld
	for i = 0, 3 do
		belag(0, (i - 1.5) * L / 4, B, L / 4, asphalt, M_.Asphalt)
	end
	for i = 0, 3 do
		belag(300, (i - 1.5) * L / 4, 84, L / 4, asphalt, M_.Asphalt)
	end
	for _, z in { -L / 2 + 60, -1100, 0, 1100, L / 2 - 60 } do
		belag((B / 2 + 258) / 2, z, 258 - B / 2, 110, asphalt, M_.Asphalt)
		strich(170, z, 200, 1.4, gelb)
	end
	for i = -1, 1 do
		belag(660, i * 760, 636, 760, beton, M_.Concrete)
	end
	belag(760, 1610, 436, 940, beton, M_.Concrete)
	-- Markierungen
	for z = -L / 2 + 420, L / 2 - 420, 180 do
		strich(0, z, 3, 90, weiss)
	end
	for _, s in { -1, 1 } do
		strich(s * (B / 2 - 4), 0, 3, 2040, weiss)
		strich(s * (B / 2 - 4), 1785, 3, 1530, weiss)
		strich(s * (B / 2 - 4), -1785, 3, 1530, weiss)
		for k = -2, 2 do
			strich(300, k * 1020, 1.4, 1020, gelb)
		end
		for i = 0, 5 do
			for _, q in { -1, 1 } do
				strich(q * (10 + i * 10), s * (L / 2 - 75), 5, 90, weiss)
			end
		end
		for _, q in { -1, 1 } do
			strich(q * 34, s * (L / 2 - 780), 18, 150, weiss) -- Zielpunkt
			for i = 0, 2 do
				strich(q * (24 + i * 8), s * (L / 2 - 480), 4, 68, weiss)
			end
		end
		-- Bahnnummer
		local ende = if s > 0 then 1 else 2
		local zahl = teil(ordner, r * CFrame.new(0, H + 0.02, s * (L / 2 - 190)) * CFrame.Angles(0, if s > 0 then 0 else math.pi, 0), V(70, 0.06, 70), asphalt, M_.SmoothPlastic, FLACH)
		zahl.Transparency = 1
		local g = Instance.new("SurfaceGui")
		g.Face, g.CanvasSize, g.LightInfluence = Enum.NormalId.Top, Vector2.new(256, 256), 1
		local t = Instance.new("TextLabel")
		t.Size, t.BackgroundTransparency, t.Text = UDim2.fromScale(1, 1), 1, Welt.bahnName(f, ende)
		t.TextScaled, t.TextColor3, t.Font = true, weiss, Enum.Font.GothamBold
		t.Parent = g
		g.Parent = zahl
	end
	-- Befeuerung
	for z = -L / 2, L / 2, 170 do
		local rest = L / 2 - math.abs(z)
		for _, s in { -1, 1 } do
			lampe(s * (B / 2 + 4), 0.7, z, if rest < 900 then Color3.fromRGB(255, 200, 90) else Color3.fromRGB(255, 250, 225), 2, "rand")
		end
		if (z + L / 2) % 340 < 1 then
			lampe(0, 0.1, z, Color3.fromRGB(255, 255, 240), 0.9, "mitte")
			lampe(300 - 45, 0.5, z, Color3.fromRGB(40, 90, 255), 1.3, "rollweg")
			lampe(300 + 45, 0.5, z, Color3.fromRGB(40, 90, 255), 1.3, "rollweg")
		end
	end
	for _, s in { -1, 1 } do
		for i = -5, 5 do
			local x = i * 14
			local p = teil(ordner, r * CFrame.new(x, H + 0.9, s * (L / 2 + 8)), V(3, 1.6, 1), Color3.fromRGB(60, 255, 90), M_.Neon, LAMPE)
			p:SetAttribute("Art", "schwelle")
			CollectionService:AddTag(p, "Flughafenlicht")
			local q = teil(ordner, r * CFrame.new(x, H + 0.9, s * (L / 2 + 6.5)), V(3, 1.6, 1), Color3.fromRGB(255, 40, 30), M_.Neon, LAMPE)
			q:SetAttribute("Art", "ende")
			CollectionService:AddTag(q, "Flughafenlicht")
		end
		-- Anfluglichter mit Lauflicht
		for k = 1, 5 do
			for i = -1, 1 do
				local p = lampe(i * 9, 1.2, s * (L / 2 + 8 + k * 75), Color3.fromRGB(255, 255, 255), 2.2, "anflug")
				p:SetAttribute("Nr", k)
			end
		end
		-- Gleitwinkelanzeige (PAPI): Farbe rechnet jeder Client fuer sich
		for i = 0, 3 do
			local p = teil(ordner, r * CFrame.new(-s * (B / 2 + 40 + i * 24), H + 2, s * (L / 2 - 720)), V(7, 3.4, 5), Color3.new(1, 1, 1), M_.Neon, LAMPE)
			p:SetAttribute("Art", "papi")
			p:SetAttribute("Nr", i)
			p:SetAttribute("Seite", s)
			p:SetAttribute("Flughafen", f.id)
			CollectionService:AddTag(p, "Flughafenlicht")
		end
	end
	-- Parkplaetze
	for i = 1, Welt.PARKPLAETZE do
		local z = (i - (Welt.PARKPLAETZE + 1) / 2) * 265
		strich(590, z, 1.4, 500, gelb, math.pi / 2)
	end
	-- Abfertigungsgebaeude mit Glasfront
	local glas, stahl, wand = Color3.fromRGB(96, 130, 150), Color3.fromRGB(190, 195, 200), Color3.fromRGB(222, 222, 218)
	teil(ordner, r * CFrame.new(1130, 22, 0), V(150, 44, 1500), wand, M_.Concrete)
	teil(ordner, r * CFrame.new(1053, 24, 0), V(5, 32, 1480), glas, M_.Glass, { Reflectance = 0.25 })
	teil(ordner, r * CFrame.new(1118, 47, 0) * CFrame.Angles(0, 0, 0.05), V(210, 5, 1560), stahl, M_.Metal)
	for i = -7, 7 do
		teil(ordner, r * CFrame.new(1050, 23, i * 100), V(4, 46, 4), stahl, M_.Metal)
	end
	for i = 1, Welt.PARKPLAETZE do
		local z = (i - (Welt.PARKPLAETZE + 1) / 2) * 265 + 110
		if math.abs(z) < 740 then
			teil(ordner, r * CFrame.new(985, 19, z), V(130, 11, 13), stahl, M_.CorrodedMetal, { Color = Color3.fromRGB(205, 208, 210) })
			teil(ordner, r * CFrame.new(930, 7, z), V(6, 14, 6), stahl, M_.Metal)
		end
	end
	local schild = teil(ordner, r * CFrame.new(1048, 56, 0) * CFrame.Angles(0, -math.pi / 2, 0), V(420, 22, 2), Color3.fromRGB(20, 40, 80), M_.SmoothPlastic)
	for _, seite in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local g = Instance.new("SurfaceGui")
		g.Face, g.CanvasSize, g.Brightness, g.LightInfluence = seite, Vector2.new(1680, 88), 2, 0
		local t = Instance.new("TextLabel")
		t.Size, t.BackgroundTransparency, t.Text, t.TextScaled = UDim2.fromScale(1, 1), 1, "FLUGHAFEN " .. string.upper(f.name), true
		t.TextColor3, t.Font = Color3.new(1, 1, 1), Enum.Font.GothamBold
		t.Parent = g
		g.Parent = schild
	end
	-- Kontrollturm
	teil(ordner, r * CFrame.new(1180, 85, -980) * CFrame.Angles(0, 0, math.pi / 2), V(170, 30, 30), wand, M_.Concrete, { Shape = Enum.PartType.Cylinder })
	teil(ordner, r * CFrame.new(1180, 180, -980) * CFrame.Angles(0, 0, math.pi / 2), V(24, 56, 56), glas, M_.Glass, { Shape = Enum.PartType.Cylinder, Reflectance = 0.3 })
	teil(ordner, r * CFrame.new(1180, 195, -980) * CFrame.Angles(0, 0, math.pi / 2), V(6, 62, 62), stahl, M_.Metal, { Shape = Enum.PartType.Cylinder })
	local leucht = teil(ordner, r * CFrame.new(1180, 204, -980), V(5, 9, 5), Color3.fromRGB(255, 40, 30), M_.Neon, LAMPE)
	leucht:SetAttribute("Art", "warn")
	CollectionService:AddTag(leucht, "Flughafenlicht")
	-- Hangars, zum Vorfeld offen
	for i = 0, 1 do
		local z = 1430 + i * 420
		teil(ordner, r * CFrame.new(1230, 50, z), V(8, 100, 380), stahl, M_.DiamondPlate)
		for _, s in { -1, 1 } do
			teil(ordner, r * CFrame.new(1105, 50, z + s * 190), V(250, 100, 8), stahl, M_.DiamondPlate)
			teil(ordner, r * CFrame.new(1105, 116, z + s * 95) * CFrame.Angles(s * 0.17, 0, 0), V(262, 6, 206), Color3.fromRGB(70, 90, 115), M_.Metal)
		end
		belag(1105, z, 250, 380, beton, M_.Concrete)
		for q = -1, 1 do
			local p = teil(ordner, r * CFrame.new(1105, 96, z + q * 90), V(60, 2, 6), Color3.fromRGB(255, 246, 225), M_.Neon, LAMPE)
			p:SetAttribute("Art", "halle")
			CollectionService:AddTag(p, "Flughafenlicht")
		end
	end
	-- Lichtmasten am Vorfeld
	for z = -1100, 1100, 550 do
		teil(ordner, r * CFrame.new(1035, 45, z + 60), V(3, 90, 3), stahl, M_.Metal)
		local p = teil(ordner, r * CFrame.new(1030, 91, z + 60), V(8, 3, 22), Color3.fromRGB(255, 244, 214), M_.Neon, LAMPE)
		p:SetAttribute("Art", "flut")
		CollectionService:AddTag(p, "Flughafenlicht")
	end
	-- Windsack
	teil(ordner, r * CFrame.new(-170, 13, 1900), V(1, 26, 1), stahl, M_.Metal)
	local sack = teil(ordner, r * CFrame.new(-170, 25, 1900), V(3, 3, 14), Color3.fromRGB(255, 110, 20), M_.Fabric, FLACH)
	CollectionService:AddTag(sack, "Windsack")
	-- Tankwagen und Gepaeckwagen
	for i = 1, 6 do
		local z = -900 + i * 250
		teil(ordner, r * CFrame.new(1000, 5, z), V(9, 6, 22), if i % 2 == 0 then Color3.fromRGB(230, 170, 30) else weiss, M_.Metal)
		teil(ordner, r * CFrame.new(1000, 5, z - 14), V(9, 8, 6), Color3.fromRGB(40, 60, 90), M_.Metal)
		teil(ordner, r * CFrame.new(1000, 1.6, z - 2), V(10, 2.4, 26), Color3.fromRGB(20, 20, 20), M_.Rubber)
	end
	ordner.Parent = workspace
end

local function stadt()
	local ordner = Instance.new("Model")
	ordner.Name = "Stadt"
	ordner.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local s = Welt.Stadt
	local y = s.hoehe
	local strasse, gehweg = Color3.fromRGB(58, 58, 61), Color3.fromRGB(150, 148, 143)
	local nx, nz = math.floor(s.breite / s.raster), math.floor(s.laenge / s.raster)
	for i = 0, nx do
		for k = -1, 1, 2 do
			teil(ordner, CFrame.new(s.x + (i - nx / 2) * s.raster, y - 1.7, s.z + k * nz * s.raster / 4), V(44, 4, nz * s.raster / 2), strasse, M_.Asphalt)
		end
	end
	for j = 0, nz do
		for k = -1, 1, 2 do
			teil(ordner, CFrame.new(s.x + k * nx * s.raster / 4, y - 1.65, s.z + (j - nz / 2) * s.raster), V(nx * s.raster / 2, 4, 44), strasse, M_.Asphalt)
		end
	end
	local farben = { Color3.fromRGB(196, 190, 178), Color3.fromRGB(120, 135, 150), Color3.fromRGB(168, 110, 88), Color3.fromRGB(214, 214, 210) }
	local stoffe = { M_.Concrete, M_.Glass, M_.Brick, M_.Limestone }
	for _, g in Welt.gebaeude() do
		teil(ordner, CFrame.new(g.x, y + 0.4, g.z), V(176, 1.2, 176), gehweg, M_.Pavement)
		local p = teil(ordner, CFrame.new(g.x, y + g.h / 2, g.z), V(g.b, g.h, g.t), farben[g.art], stoffe[g.art])
		p:SetAttribute("Bauart", g.art)
		CollectionService:AddTag(p, "Gebaeude")
		if g.h > 180 then
			local w = teil(ordner, CFrame.new(g.x, y + g.h + 14, g.z), V(3, 28, 3), Color3.fromRGB(180, 180, 185), M_.Metal)
			w.CastShadow = false
			local l = teil(ordner, CFrame.new(g.x, y + g.h + 29, g.z), V(4, 4, 4), Color3.fromRGB(255, 30, 20), M_.Neon, LAMPE)
			l:SetAttribute("Art", "warn")
			CollectionService:AddTag(l, "Flughafenlicht")
		end
	end
	ordner.Parent = workspace
end

local function leuchtturm()
	local i = Welt.Inseln[4]
	local h = Welt.hoehe(i.x, i.z)
	local ordner = Instance.new("Model")
	ordner.Name = "Leuchtturm"
	for k = 0, 5 do
		teil(ordner, CFrame.new(i.x, h + 9 + k * 18, i.z) * CFrame.Angles(0, 0, math.pi / 2), V(18, 30 - k * 2.4, 30 - k * 2.4), if k % 2 == 0 then Color3.fromRGB(200, 40, 35) else Color3.fromRGB(240, 240, 238), M_.Concrete, { Shape = Enum.PartType.Cylinder })
	end
	local l = teil(ordner, CFrame.new(i.x, h + 116, i.z), V(12, 12, 12), Color3.fromRGB(255, 240, 190), M_.Neon, { Shape = Enum.PartType.Ball, CastShadow = false })
	l:SetAttribute("Art", "warn")
	CollectionService:AddTag(l, "Flughafenlicht")
	ordner.Parent = workspace
end

-- ===== Gelaende =====
local G, K = 256, 16 -- Kachelgroesse und Abstand der Hoehenpunkte in Studs
M.G = G

local function material(h: number, steil: number): Enum.Material
	if h < 7 then
		return M_.Sand
	elseif steil > 1.05 then
		return if h > 560 then M_.Slate else M_.Rock
	elseif h > 600 then
		return M_.Snow
	elseif h > 380 then
		return M_.Rock
	elseif steil > 0.6 then
		return M_.Ground
	end
	return if h > 90 then M_.Grass else M_.LeafyGrass
end

function M.kachel(kx: number, kz: number): boolean
	local x0, z0 = kx * G, kz * G
	local n = G / K
	local hoehen: { [number]: { [number]: number } } = {}
	local lo: any, hi: any = math.huge, -math.huge
	for i = -1, n + 1 do
		hoehen[i] = {}
		for j = -1, n + 1 do
			local h = Welt.hoehe(x0 + i * K, z0 + j * K)
			hoehen[i][j] = h
			lo, hi = math.min(lo, h), math.max(hi, h)
		end
	end
	local terrain = workspace.Terrain
	local mitte = V(x0 + G / 2, 0, z0 + G / 2)
	if hi <= Welt.MEERESGRUND + 0.5 then
		terrain:FillBlock(CFrame.new(mitte + V(0, -6, 0)), V(G, 12, G), M_.Water)
		return false
	end
	local unten = math.floor((lo - 6) / 4) * 4
	local oben = math.ceil((math.max(hi, 0) + 5) / 4) * 4
	local boden = Welt.MEERESGRUND - 12
	if unten > boden then
		terrain:FillBlock(CFrame.new(mitte + V(0, (unten + boden) / 2, 0)), V(G, unten - boden, G), if hi > 300 then M_.Rock else M_.Ground)
	end
	local ny = (oben - unten) / 4
	local nv = G / 4
	local mats: { any }, occ: { any } = table.create(nv), table.create(nv)
	local wasser, luft = M_.Water, M_.Air
	for a = 1, nv do
		local ma: { any }, oa: { any } = table.create(ny), table.create(ny)
		for b = 1, ny do
			ma[b], oa[b] = table.create(nv, luft), table.create(nv, 0)
		end
		mats[a], occ[a] = ma, oa
		local fx = (a - 0.5) * 4 / K
		local i = math.floor(fx)
		fx -= i
		local h0, h1 = hoehen[i], hoehen[i + 1]
		for c = 1, nv do
			local fz = (c - 0.5) * 4 / K
			local j = math.floor(fz)
			fz -= j
			local p, q, r, s = h0[j], h0[j + 1], h1[j], h1[j + 1]
			local h = (p * (1 - fz) + q * fz) * (1 - fx) + (r * (1 - fz) + s * fz) * fx
			local steil = math.sqrt((r - p) ^ 2 + (q - p) ^ 2) / K
			local m = material(h, steil)
			local voll = math.floor((h - unten) / 4)
			for b = 1, math.min(voll, ny) do
				ma[b][c], oa[b][c] = m, 1
			end
			local rest = (h - unten) / 4 - voll
			if voll < ny and voll >= 0 and rest > 0.02 then
				ma[voll + 1][c], oa[voll + 1][c] = m, rest
			end
			if h < 0 then
				for b = math.max(voll + 2, 1), math.min(math.floor(-unten / 4), ny) do
					ma[b][c], oa[b][c] = wasser, 1
				end
			end
		end
	end
	terrain:WriteVoxels(Region3.new(V(x0, unten, z0), V(x0 + G, oben, z0 + G)), 4, mats, occ)
	return true
end

M.fertig, M.gesamt = 0, 0
local offen: { [string]: Vector2 } = {}

function M.dringend(x: number, z: number, kreis: number): boolean -- ist um den Punkt alles gebaut?
	for i = math.floor((x - kreis) / G), math.floor((x + kreis) / G) do
		for j = math.floor((z - kreis) / G), math.floor((z + kreis) / G) do
			if offen[i .. "," .. j] then
				return false
			end
		end
	end
	return true
end

function M.start(zustand: Configuration)
	local t = workspace.Terrain
	t.WaterColor = Color3.fromRGB(12, 84, 110)
	t.WaterReflectance = 1
	t.WaterTransparency = 0.5
	t.WaterWaveSize = 0.18
	t.WaterWaveSpeed = 12
	for m, c in { [M_.LeafyGrass] = Color3.fromRGB(92, 122, 54), [M_.Grass] = Color3.fromRGB(98, 118, 62), [M_.Sand] = Color3.fromRGB(214, 196, 150), [M_.Rock] = Color3.fromRGB(112, 107, 100), [M_.Ground] = Color3.fromRGB(110, 98, 72) } :: any do
		t:SetMaterialColor(m, c)
	end
	for _, f in Welt.Flughaefen do
		flughafen(f)
	end
	stadt()
	leuchtturm()

	for _, i in Welt.Inseln do
		local R = i.r * 1.28
		for kx = math.floor((i.x - R) / G), math.floor((i.x + R) / G) do
			for kz = math.floor((i.z - R) / G), math.floor((i.z + R) / G) do
				local dx, dz = (kx + 0.5) * G - i.x, (kz + 0.5) * G - i.z
				local s = kx .. "," .. kz
				if dx * dx + dz * dz < R * R and not offen[s] then
					offen[s] = Vector2.new(kx, kz)
					M.gesamt += 1
				end
			end
		end
	end

	-- Reihenfolge: naechste Kachel zu einem Spieler, sonst zum Hauptflughafen
	local reihe: { Vector2 } = {}
	local sortiert = -math.huge
	local sperre: RBXScriptConnection
	sperre = RunService.Heartbeat:Connect(function()
		local ende = os.clock() + 0.011
		if os.clock() - sortiert > 2 or #reihe == 0 then
			sortiert = os.clock()
			local punkte = {}
			for _, p in Players:GetPlayers() do
				local c = p.Character
				if c and c.PrimaryPart then
					table.insert(punkte, c.PrimaryPart.Position + c.PrimaryPart.AssemblyLinearVelocity * 6)
				end
			end
			if #punkte == 0 then
				table.insert(punkte, V(Welt.Flughaefen[1].x, 0, Welt.Flughaefen[1].z))
			end
			local wert = {}
			table.clear(reihe)
			for _, k in offen do
				local b = math.huge
				for _, p in punkte do
					b = math.min(b, ((k.X + 0.5) * G - p.X) ^ 2 + ((k.Y + 0.5) * G - p.Z) ^ 2)
				end
				wert[k] = b
				table.insert(reihe, k)
			end
			table.sort(reihe, function(a, b)
				return wert[a] > wert[b]
			end)
		end
		while #reihe > 0 and os.clock() < ende do
			local k = table.remove(reihe) :: Vector2
			offen[k.X .. "," .. k.Y] = nil
			M.fertig += 1
			local ok, warum = pcall(M.kachel, k.X, k.Y)
			if not ok then
				warn("Gelaende: " .. tostring(warum))
			end
		end
		zustand:SetAttribute("Gelaende", M.fertig / math.max(M.gesamt, 1))
		if next(offen) == nil then
			sperre:Disconnect()
		end
	end)
end

return M
