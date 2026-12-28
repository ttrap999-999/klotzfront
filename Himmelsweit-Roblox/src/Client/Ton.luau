--!strict
-- Toene: Triebwerk, Wind, Regen, Warnungen. Die Dateien stehen in Konfig.TOENE.
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")
local Gemeinsam = game:GetService("ReplicatedStorage"):WaitForChild("Himmelsweit")
local Konfig = require(Gemeinsam.Konfig)
local M = {}

local gruppe = Instance.new("SoundGroup")
gruppe.Name = "Himmelsweit"
gruppe.Parent = SoundService
M.gruppe = gruppe

function M.laut(an: boolean)
	gruppe.Volume = if an then 0.8 else 0
end

local function klang(name: string, eltern: Instance, schleife: boolean): Sound
	local s = Instance.new("Sound")
	s.SoundId = (Konfig.TOENE :: any)[name]
	s.Looped = schleife
	s.SoundGroup = gruppe
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance, s.RollOffMaxDistance = 60, 5000
	s.Parent = eltern
	return s
end

function M.einmal(name: string, ort: Vector3?, laut: number, tempo: number)
	local eltern: Instance = SoundService
	if ort then
		local a = Instance.new("Attachment")
		a.WorldPosition = ort
		a.Parent = workspace.Terrain
		Debris:AddItem(a, 8)
		eltern = a
	end
	local s = klang(name, eltern, false)
	s.Volume, s.PlaybackSpeed = laut, tempo
	s:Play()
	Debris:AddItem(s, 8)
end

-- Triebwerksgeraeusch aus zwei gefilterten Lagen; alle Flugzeuge bekommen eins
local lagen: { [Model]: { tief: Sound, hoch: Sound } } = {}
function M.flugzeuge(liste: any, eigen: Model?, innen: boolean)
	for m, l in lagen do
		if not liste[m] then
			l.tief:Destroy()
			l.hoch:Destroy()
			lagen[m] = nil
		end
	end
	for m, a in liste do
		local l = lagen[m]
		if not l and a.wurzel.Parent then
			local tief, hoch = klang("Triebwerk", a.wurzel, true), klang("Triebwerk", a.wurzel, true)
			local e = Instance.new("EqualizerSoundEffect")
			e.LowGain, e.MidGain, e.HighGain = 10, 0, -30
			e.Parent = tief
			local e2 = Instance.new("EqualizerSoundEffect")
			e2.LowGain, e2.MidGain, e2.HighGain = -20, 3, -6
			e2.Parent = hoch
			if a.d.propeller then
				local t = Instance.new("TremoloSoundEffect")
				t.Depth, t.Duty, t.Frequency = 0.75, 0.5, 14
				t.Name = "Schlag"
				t.Parent = tief
			end
			l = { tief = tief, hoch = hoch }
			lagen[m] = l
			tief:Play()
			hoch:Play()
		end
		if l then
			local n = a.n1
			local gross = math.clamp((a.d.masse / 1000) ^ 0.15, 1, 2.3)
			local daempf = if m == eigen and innen then 0.45 else 1
			l.tief.Volume = n * 1.1 * daempf
			l.tief.PlaybackSpeed = (0.35 + n * 0.55) / gross ^ 0.4
			l.hoch.Volume = n * (if a.d.propeller then 0.25 else 0.7) * daempf
			l.hoch.PlaybackSpeed = (0.8 + n * 1.5) / gross ^ 0.25
			local t = l.tief:FindFirstChild("Schlag")
			if t then
				(t :: TremoloSoundEffect).Frequency = math.clamp(6 + n * 14, 0.1, 20)
			end
		end
	end
end

local wind: any, regen: any = nil, nil
function M.umgebung(fahrt: number, regenStaerke: number, innen: boolean)
	if not wind then
		local a, b = klang("Wind", SoundService, true), klang("Regen", SoundService, true)
		a:Play()
		b:Play()
		wind, regen = a, b
	end
	wind.Volume = math.clamp(fahrt / 220, 0, 1) ^ 1.4 * (if innen then 0.35 else 0.5)
	wind.PlaybackSpeed = 0.7 + math.clamp(fahrt / 250, 0, 1) * 0.6
	regen.Volume = regenStaerke * 0.22
	regen.PlaybackSpeed = 2.4
end

local letzteWarnung = 0
function M.warnung(art: string)
	if os.clock() - letzteWarnung > (if art == "abriss" then 0.28 else 0.9) then
		letzteWarnung = os.clock()
		M.einmal("Warnung", nil, 0.5, if art == "abriss" then 0.7 else 1.2)
	end
end

return M
