--!strict
-- Licht, Tageszeit, Wolken, Nebel, Regen, Blitze, Bewegungsunschaerfe, Flughafenlichter, Meer
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Gemeinsam = game:GetService("ReplicatedStorage"):WaitForChild("Himmelsweit")
local Konfig = require(Gemeinsam.Konfig)
local Welt = require(Gemeinsam.Welt)
local Ton = require(script.Parent.Ton)
local Kamera = require(script.Parent.Kamera)

local M = {}
M.stufe = Konfig.GRAFIK.Mittel
M.nacht = false :: boolean
M.uhr = 10
M.bewegung = true
local zustand: Instance = nil :: any
local C = Color3.fromRGB

local function neu(klasse: string, eltern: Instance, w: { [string]: any }): any
	local i = Instance.new(klasse)
	for k, v in w do
		(i :: any)[k] = v
	end
	i.Parent = eltern
	return i
end

local atmo: any, wolken: any, bloom: any, strahlen: any, farbe: any, unschaerfe: any
local meer: { BasePart } = {}
local regenTeil: Part, regen: ParticleEmitter, gischt: ParticleEmitter
local landelicht: any
local werte = { wolken = 0.4, regen = 0, nebel = 0 }
local lampen: { [BasePart]: { art: string, nr: number, farbe: Color3, seite: number, f: any, an: boolean? } } = {}
local dunkelAlt: boolean? = nil
local MEER = 24576

local function lampeDazu(i: Instance)
	local p = i :: BasePart
	lampen[p] = { art = (p:GetAttribute("Art") or "rand") :: string, nr = (p:GetAttribute("Nr") or 0) :: number, farbe = p.Color, seite = (p:GetAttribute("Seite") or 0) :: number, f = Welt.FlughafenNach[(p:GetAttribute("Flughafen") or "") :: string] }
	dunkelAlt = nil
end

function M.start(z: Instance)
	zustand = z
	for _, k in Lighting:GetChildren() do
		if k:IsA("PostEffect") or k:IsA("Atmosphere") or k:IsA("Sky") then
			k:Destroy()
		end
	end
	neu("Sky", Lighting, { StarCount = 4000, SunAngularSize = 11, MoonAngularSize = 9 })
	atmo = neu("Atmosphere", Lighting, { Density = 0.24, Offset = 0.1, Color = C(190, 208, 228), Decay = C(96, 116, 150), Glare = 0.25, Haze = 1.2 })
	bloom = neu("BloomEffect", Lighting, { Intensity = 0.6, Size = 28, Threshold = 1.5 })
	strahlen = neu("SunRaysEffect", Lighting, { Intensity = 0.09, Spread = 0.75 })
	farbe = neu("ColorCorrectionEffect", Lighting, { Contrast = 0.08, Saturation = 0.08 })
	unschaerfe = neu("BlurEffect", Lighting, { Size = 0, Enabled = false })
	wolken = neu("Clouds", workspace.Terrain, { Cover = 0.4, Density = 0.55, Color = C(250, 250, 252) })
	-- Weites Meer: vier Platten, die mit der Kamera wandern. Die Zeichengroesse kommt vom BlockMesh.
	local o = Instance.new("Folder")
	o.Name = "Meer"
	for i = 1, 4 do
		local p = neu("Part", o, { Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false, Size = Vector3.new(2048, 4, 2048), Color = C(18, 70, 98), Material = Enum.Material.SmoothPlastic, Reflectance = 0.22 })
		neu("BlockMesh", p, { Scale = Vector3.new(MEER / 2048, 1, MEER / 2048) })
		meer[i] = p
	end
	o.Parent = workspace
	-- Regen
	regenTeil = neu("Part", workspace, { Name = "Regen", Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false, Transparency = 1, Size = Vector3.new(90, 70, 1) })
	regen = neu("ParticleEmitter", regenTeil, {
		Texture = "rbxasset://textures/particles/sparkles_main.dds", EmissionDirection = Enum.NormalId.Front, Orientation = Enum.ParticleOrientation.VelocityParallel, LockedToPart = true,
		Size = NumberSequence.new(0.42), Squash = NumberSequence.new(3), Transparency = NumberSequence.new(0.45), Color = ColorSequence.new(C(190, 205, 220)), LightInfluence = 0.7, LightEmission = 0.1,
		Speed = NumberRange.new(150, 190), Lifetime = NumberRange.new(0.5), SpreadAngle = Vector2.new(2, 2), Rate = 0, Enabled = false,
	})
	gischt = neu("ParticleEmitter", regenTeil, {
		Texture = "rbxasset://textures/particles/smoke_main.dds", EmissionDirection = Enum.NormalId.Front, LockedToPart = true, Size = NumberSequence.new(16), Transparency = NumberSequence.new(0.965),
		Color = ColorSequence.new(C(200, 208, 216)), Speed = NumberRange.new(90, 120), Lifetime = NumberRange.new(0.8), Rate = 0, Enabled = false,
	})
	landelicht = neu("SpotLight", workspace, { Name = "Landelicht", Range = 60, Brightness = 9, Angle = 48, Face = Enum.NormalId.Front, Color = C(255, 248, 230), Enabled = false })
	for _, p in CollectionService:GetTagged("Flughafenlicht") do
		lampeDazu(p)
	end
	CollectionService:GetInstanceAddedSignal("Flughafenlicht"):Connect(lampeDazu)
	CollectionService:GetInstanceRemovedSignal("Flughafenlicht"):Connect(function(p)
		lampen[p :: BasePart] = nil
	end)
end

function M.grafik(s: any)
	M.stufe = s
	Lighting.GlobalShadows = s.schatten
	bloom.Enabled, strahlen.Enabled, wolken.Enabled = s.bloom, s.strahlen, s.wolken
	dunkelAlt = nil
end

-- Blitz als gezacktes, leuchtendes Band; der Donner kommt mit der Schallgeschwindigkeit nach
function M.blitz(winkel: number, weite: number, saat: number)
	local k = workspace.CurrentCamera.CFrame.Position
	local z = Random.new(saat)
	local oben = Vector3.new(k.X + math.sin(winkel) * weite, 1900, k.Z + math.cos(winkel) * weite)
	local m = Instance.new("Folder")
	local function ast(p: Vector3, ende: number, dick: number, tief: number)
		while p.Y > ende do
			local q = p + Vector3.new(z:NextNumber(-110, 110), -z:NextNumber(70, 170), z:NextNumber(-110, 110))
			neu("Part", m, { Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false, Material = Enum.Material.Neon, Color = C(214, 226, 255), Size = Vector3.new(dick, dick, (q - p).Magnitude + dick), CFrame = CFrame.lookAt((p + q) / 2, q) })
			if tief < 2 and z:NextNumber() < 0.22 then
				ast(q, ende + z:NextNumber(300, 900), dick * 0.5, tief + 1)
			end
			p = q
		end
	end
	ast(oben, math.max(Welt.boden(oben.X, oben.Z), 0), 7, 0)
	m.Parent = workspace
	Debris:AddItem(m, 0.35)
	task.spawn(function()
		for _, h in { 0.32, 0.05, 0.24, 0.1, 0 } do
			farbe.Brightness = h * math.clamp(3200 / weite, 0.3, 1)
			task.wait(0.06)
		end
	end)
	task.delay(weite / 1029, function()
		Ton.einmal("Donner", nil, math.clamp(1.3 - weite / 8000, 0.25, 1), z:NextNumber(0.7, 1))
	end)
end

local lampenZeit = 0
local function flughafenLichter(kam: Vector3, dt: number)
	lampenZeit += dt
	if lampenZeit < 0.1 then
		return
	end
	lampenZeit = 0
	local dunkel = M.nacht or werte.nebel > 0.25 or werte.regen > 0.3
	local neuAlles = dunkel ~= dunkelAlt
	dunkelAlt = dunkel
	local t = os.clock()
	for p, l in lampen do
		local art = l.art
		if art == "papi" then
			local vor = p.Position - kam
			local w = math.deg(math.atan2(-vor.Y, Vector2.new(vor.X, vor.Z).Magnitude))
			local f = if w > 2.7 + l.nr * 0.6 then C(255, 255, 255) else C(255, 30, 20)
			if p.Color ~= f then
				p.Color = f
			end
		elseif art == "anflug" or art == "warn" then
			local an = if art == "warn" then t % 1.4 < 0.7 else dunkel and (5 - l.nr) == math.floor(t * 10) % 12
			if l.an ~= an then
				l.an = an
				p.Material = if an then Enum.Material.Neon else Enum.Material.SmoothPlastic
				p.Color = if an then l.farbe else l.farbe:Lerp(C(60, 60, 60), 0.6)
			end
		elseif neuAlles then
			p.Material = if dunkel then Enum.Material.Neon else Enum.Material.SmoothPlastic
			p.Color = if dunkel then l.farbe else l.farbe:Lerp(C(120, 120, 120), 0.55)
			if art == "flut" or art == "halle" then
				local s = p:FindFirstChildOfClass("SpotLight")
				if M.stufe.lichter > 0 and dunkel and not s then
					neu("SpotLight", p, { Face = Enum.NormalId.Bottom, Range = 60, Angle = 130, Brightness = 5, Color = l.farbe })
				elseif s and (not dunkel or M.stufe.lichter == 0) then
					s:Destroy()
				end
			end
		end
	end
	local wind = (zustand:GetAttribute("Wind") or Vector3.zero) :: Vector3
	for _, s in CollectionService:GetTagged("Windsack") do
		local p = s :: BasePart
		local st = wind.Magnitude
		if st > 0.3 then
			local r = Vector3.new(wind.X, -math.max(7 - st, 0.3), wind.Z).Unit
			p.CFrame = CFrame.lookAt(p.Position, p.Position + r)
		end
	end
end

-- kam = Kamera, tempo = Geschwindigkeit der Kamera in Studs/s
function M.schritt(dt: number, kam: CFrame, tempo: Vector3, flugzeug: BasePart?, licht: boolean, innen: boolean)
	local function ziel(n: string): number
		return (zustand:GetAttribute(n) or 0) :: number
	end
	local f = 1 - math.exp(-dt / 9)
	werte.wolken += (ziel("Wolken") - werte.wolken) * f
	werte.regen += (ziel("Regen") - werte.regen) * f
	werte.nebel += (ziel("Nebel") - werte.nebel) * f
	local uhr = ((workspace:GetServerTimeNow() - ziel("ZeitBasis")) / Konfig.TAGESLAENGE * 24) % 24
	M.uhr = uhr
	Lighting.ClockTime = uhr
	local sonne = math.clamp(math.sin((uhr - 6) / 12 * math.pi) * 4 + 0.35, 0, 1) -- 0 Nacht, 1 Tag
	local rot = math.clamp(1 - math.abs(math.sin((uhr - 6) / 12 * math.pi)) * 4, 0, 1) -- Daemmerung
	M.nacht = sonne < 0.45
	local truebe = math.clamp((werte.wolken - 0.55) * 2.2, 0, 1)
	Lighting.Brightness = 0.6 + 2.2 * sonne * (1 - 0.6 * truebe)
	Lighting.OutdoorAmbient = C(34, 40, 58):Lerp(C(116, 122, 132), sonne)
	Lighting.Ambient = C(24, 26, 34):Lerp(C(74, 78, 86), sonne)
	Lighting.ExposureCompensation = -0.05 * truebe + (1 - sonne) * 0.25
	local hoehe = kam.Position.Y
	atmo.Density = 0.2 + 0.36 * werte.nebel + 0.06 * werte.regen - math.clamp(hoehe / 14000, 0, 0.07)
	atmo.Haze = 0.8 + 6.5 * werte.nebel + 1.2 * truebe
	atmo.Offset = 0.05 + 0.3 * werte.nebel
	atmo.Glare = 0.35 * sonne * (1 - truebe) + rot * 0.6
	atmo.Color = C(36, 44, 64):Lerp(C(190, 208, 228):Lerp(C(170, 176, 184), truebe), sonne):Lerp(C(255, 176, 120), rot * 0.45 * (1 - truebe))
	atmo.Decay = C(14, 18, 34):Lerp(C(98, 122, 160):Lerp(C(110, 114, 122), truebe), sonne):Lerp(C(190, 92, 60), rot * 0.4)
	wolken.Cover, wolken.Density = werte.wolken, 0.35 + 0.5 * truebe
	wolken.Color = C(60, 66, 84):Lerp(C(252, 252, 255):Lerp(C(120, 126, 136), math.max(werte.regen, truebe * 0.4)), sonne)
	farbe.Saturation = 0.1 - 0.22 * truebe

	-- Meer
	local hx, hz = math.floor(kam.Position.X / 512 + 0.5) * 512, math.floor(kam.Position.Z / 512 + 0.5) * 512
	for i, p in meer do
		p.CFrame = CFrame.new(hx + (if i % 2 == 0 then 0.5 else -0.5) * MEER, -4.6, hz + (if i > 2 then 0.5 else -0.5) * MEER)
	end

	-- Regen: faellt relativ zur bewegten Kamera schraeg von vorn
	local st = werte.regen
	local an = st > 0.05
	regen.Enabled, gischt.Enabled = an, an
	if an then
		local rel = Vector3.new(0, -75, 0) - tempo * 0.75
		local r = rel.Unit
		local mitte = kam.Position + kam.LookVector * (if innen then 24 else 30)
		regenTeil.CFrame = CFrame.lookAt(mitte - r * 42, mitte + r, if math.abs(r.Y) > 0.98 then Vector3.zAxis else Vector3.yAxis)
		regen.Rate = M.stufe.regen * st
		gischt.Rate = M.stufe.regen * 0.05 * st
	end

	-- Bewegungsunschaerfe aus der Drehgeschwindigkeit der Kamera
	local u = if M.stufe.unschaerfe and M.bewegung then math.clamp((Kamera.drehtempo - 0.55) * (if innen then 2.2 else 4.5), 0, 11) else 0
	unschaerfe.Size += (u - unschaerfe.Size) * math.min(dt * 12, 1)
	unschaerfe.Enabled = unschaerfe.Size > 0.4

	if flugzeug and flugzeug.Parent then
		if landelicht.Parent ~= flugzeug then
			landelicht.Parent = flugzeug
		end
		landelicht.Enabled = licht and M.nacht
	end
	flughafenLichter(kam.Position, dt)
	Ton.umgebung(tempo.Magnitude / Konfig.STUD, st, innen)
end

-- Das Landelicht gehoert zum Flugzeug und muss vor dessen Ende gerettet werden
function M.lichtRetten()
	if not pcall(function()
		landelicht.Parent = workspace
	end) then
		landelicht = neu("SpotLight", workspace, { Name = "Landelicht", Range = 60, Brightness = 9, Angle = 48, Face = Enum.NormalId.Front, Color = C(255, 248, 230), Enabled = false })
	end
	landelicht.Enabled = false
end

return M
