--!strict
-- Funken, Rauch, Feuer, Explosionen, Wasserfontaenen, Fallschirme
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Gemeinsam = game:GetService("ReplicatedStorage"):WaitForChild("Himmelsweit")
local Konfig = require(Gemeinsam.Konfig)
local Ton = require(script.Parent.Ton)

local M = {}
M.stufe = Konfig.GRAFIK.Mittel

local function punkt(ort: Vector3, dauer: number): Attachment
	local a = Instance.new("Attachment")
	a.WorldPosition = ort
	a.Parent = workspace.Terrain
	Debris:AddItem(a, dauer)
	return a
end

local function quelle(eltern: Instance, w: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	for k, v in w do
		(e :: any)[k] = v
	end
	e.Parent = eltern
	return e
end

local function folge(...: number): NumberSequence
	local w = { ... }
	local k = {}
	for i = 1, #w, 2 do
		table.insert(k, NumberSequenceKeypoint.new(w[i], w[i + 1]))
	end
	return NumberSequence.new(k)
end

local RAUCH = "rbxasset://textures/particles/smoke_main.dds"
local FEUER = "rbxasset://textures/particles/fire_main.dds"
local FUNKE = "rbxasset://textures/particles/sparkles_main.dds"

-- Rauch (Stufe 1) oder Rauch mit Feuer (Stufe 2) an einem Teil
function M.brand(teil: BasePart, stufe: number): Attachment
	local a = Instance.new("Attachment")
	a.Name = "Brand"
	a:SetAttribute("Stufe", stufe)
	local g = math.clamp(teil.Size.Y * 0.5, 1.5, 9)
	local rauch = quelle(a, {
		Texture = RAUCH, Size = folge(0, g * 0.7, 1, g * 4), Transparency = folge(0, 0.35, 0.3, 0.5, 1, 1), Color = ColorSequence.new(Color3.fromRGB(70, 68, 66), Color3.fromRGB(140, 138, 135)),
		Lifetime = NumberRange.new(2, 3.4), Rate = 24, Speed = NumberRange.new(2, 6), SpreadAngle = Vector2.new(18, 18), RotSpeed = NumberRange.new(-40, 40), Rotation = NumberRange.new(0, 360), Acceleration = Vector3.new(0, 7, 0), LightEmission = 0, Drag = 1,
	})
	local feuer = quelle(a, {
		Texture = FEUER, Size = folge(0, g * 1.1, 1, g * 0.3), Transparency = folge(0, 0.1, 0.7, 0.4, 1, 1), Color = ColorSequence.new(Color3.fromRGB(255, 190, 80), Color3.fromRGB(255, 70, 20)),
		Lifetime = NumberRange.new(0.3, 0.7), Rate = 40, Speed = NumberRange.new(3, 9), SpreadAngle = Vector2.new(25, 25), LightEmission = 1, Rotation = NumberRange.new(0, 360),
	})
	local function stelle()
		local s = a:GetAttribute("Stufe") :: number
		feuer.Enabled = s >= 2
		rauch.Rate = if s >= 2 then 40 else 18
		rauch.Color = if s >= 2 then ColorSequence.new(Color3.fromRGB(26, 24, 23), Color3.fromRGB(80, 78, 76)) else ColorSequence.new(Color3.fromRGB(150, 148, 146), Color3.fromRGB(200, 198, 196))
	end
	a:GetAttributeChangedSignal("Stufe"):Connect(stelle)
	stelle()
	a.Parent = teil
	return a
end

function M.aufprall(ort: Vector3, punkte: number)
	local a = punkt(ort, 4)
	local n = math.clamp(math.floor(punkte * 1.6), 6, 90)
	quelle(a, {
		Texture = FUNKE, Size = folge(0, 0.9, 1, 0.1), Color = ColorSequence.new(Color3.fromRGB(255, 220, 130), Color3.fromRGB(255, 110, 30)), LightEmission = 1, Brightness = 4,
		Lifetime = NumberRange.new(0.35, 1.1), Speed = NumberRange.new(25, 90), SpreadAngle = Vector2.new(70, 70), Acceleration = Vector3.new(0, -70, 0), Drag = 1.5, Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = folge(0, 1.8, 1, 1.8), Enabled = false,
	}):Emit(n)
	quelle(a, {
		Texture = RAUCH, Size = folge(0, 3, 1, 3 + punkte * 0.2), Transparency = folge(0, 0.4, 1, 1), Color = ColorSequence.new(Color3.fromRGB(150, 140, 125)),
		Lifetime = NumberRange.new(0.8, 2.2), Speed = NumberRange.new(4, 18), SpreadAngle = Vector2.new(80, 80), Drag = 2, Enabled = false,
	}):Emit(math.floor(n / 3))
	Ton.einmal("Aufprall", ort, math.clamp(0.2 + punkte / 90, 0.2, 1), math.clamp(1.7 - punkte / 100, 0.8, 1.7))
end

function M.explosion(ort: Vector3, groesse: number)
	local a = punkt(ort, 9)
	local g = math.clamp(groesse, 12, 110)
	quelle(a, {
		Texture = FEUER, Size = folge(0, g * 0.25, 0.4, g * 0.7, 1, g * 0.4), Transparency = folge(0, 0, 0.6, 0.3, 1, 1), Color = ColorSequence.new(Color3.fromRGB(255, 225, 140), Color3.fromRGB(230, 70, 15)),
		Lifetime = NumberRange.new(0.6, 1.5), Speed = NumberRange.new(g * 0.3, g * 1.1), SpreadAngle = Vector2.new(180, 180), Drag = 3, LightEmission = 1, Brightness = 3, Rotation = NumberRange.new(0, 360), Enabled = false,
	}):Emit(60)
	local rauch = quelle(a, {
		Texture = RAUCH, Size = folge(0, g * 0.3, 1, g * 1.4), Transparency = folge(0, 0.2, 0.6, 0.55, 1, 1), Color = ColorSequence.new(Color3.fromRGB(28, 26, 25), Color3.fromRGB(105, 102, 100)),
		Lifetime = NumberRange.new(3, 6), Speed = NumberRange.new(g * 0.1, g * 0.4), SpreadAngle = Vector2.new(60, 60), Acceleration = Vector3.new(0, 14, 0), Drag = 1, Rotation = NumberRange.new(0, 360), Rate = 22,
	})
	rauch:Emit(36)
	task.delay(3, function()
		rauch.Enabled = false
	end)
	M.aufprall(ort, 60)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness = Color3.fromRGB(255, 170, 80), 60, 12
	l.Parent = a
	task.spawn(function()
		for i = 1, 20 do
			task.wait(0.05)
			l.Brightness = 12 * (1 - i / 20)
		end
	end)
	Ton.einmal("Aufprall", ort, 1, 0.6)
end

function M.platsch(ort: Vector3)
	local a = punkt(Vector3.new(ort.X, 1, ort.Z), 5)
	quelle(a, {
		Texture = RAUCH, Size = folge(0, 5, 1, 24), Transparency = folge(0, 0.25, 1, 1), Color = ColorSequence.new(Color3.fromRGB(225, 238, 245)),
		Lifetime = NumberRange.new(1, 2.4), Speed = NumberRange.new(30, 80), SpreadAngle = Vector2.new(35, 35), Acceleration = Vector3.new(0, -50, 0), Enabled = false,
	}):Emit(46)
	Ton.einmal("Wasser", ort, 1, 0.8)
end

-- Reifenqualm beim Aufsetzen
function M.reifen(ort: Vector3, staerke: number)
	local a = punkt(ort, 3)
	quelle(a, {
		Texture = RAUCH, Size = folge(0, 2, 1, 11), Transparency = folge(0, 0.35, 1, 1), Color = ColorSequence.new(Color3.fromRGB(215, 215, 215)),
		Lifetime = NumberRange.new(0.7, 1.5), Speed = NumberRange.new(4, 14), SpreadAngle = Vector2.new(50, 50), Drag = 2, Enabled = false,
	}):Emit(math.floor(12 + staerke * 12))
	Ton.einmal("Reifen", ort, math.clamp(0.25 + staerke * 0.2, 0, 1), 0.8)
end

function M.start()
	CollectionService:GetInstanceAddedSignal("Fallschirm"):Connect(function(k)
		local kiste = k :: BasePart
		task.wait(0.6)
		if not kiste.Parent then
			return
		end
		local schirm = Instance.new("Part")
		schirm.Shape = Enum.PartType.Ball
		schirm.Size = Vector3.new(26, 26, 26)
		schirm.Color, schirm.Material = Color3.fromRGB(250, 120, 20), Enum.Material.Fabric
		schirm.Anchored, schirm.CanCollide, schirm.CanTouch, schirm.CanQuery = true, false, false, false
		local netz = Instance.new("SpecialMesh")
		netz.MeshType, netz.Scale = Enum.MeshType.Sphere, Vector3.new(1, 0.5, 1)
		netz.Parent = schirm
		schirm.Parent = workspace
		while kiste.Parent do
			schirm.CFrame = CFrame.new(kiste.Position + Vector3.new(0, 24, 0))
			task.wait()
		end
		schirm:Destroy()
	end)
end

return M
