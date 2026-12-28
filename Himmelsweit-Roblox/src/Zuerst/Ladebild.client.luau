--!strict
-- Ladebildschirm mit echtem Fortschritt des Gelaendes
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local ich = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name, gui.IgnoreGuiInset, gui.DisplayOrder, gui.ResetOnSpawn = "Ladebild", true, 100, false
local f = Instance.new("CanvasGroup")
f.Size, f.BackgroundColor3, f.BorderSizePixel = UDim2.fromScale(1, 1), Color3.new(1, 1, 1), 0
f.Parent = gui
local g = Instance.new("UIGradient")
g.Rotation = 90
g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(8, 24, 54)), ColorSequenceKeypoint.new(0.6, Color3.fromRGB(40, 104, 168)), ColorSequenceKeypoint.new(1, Color3.fromRGB(240, 170, 120)) })
g.Parent = f
local function text(t: string, y: number, gr: number, font: Enum.Font): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.AnchorPoint, l.Position, l.Size = 1, Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, y), UDim2.new(0.9, 0, 0, gr)
	l.Text, l.TextColor3, l.Font, l.TextScaled = t, Color3.new(1, 1, 1), font, true
	l.Parent = f
	return l
end
text("HIMMELSWEIT", 0.4, 76, Enum.Font.GothamBlack)
local zeile = text("Die Welt wird gebaut …", 0.52, 24, Enum.Font.GothamMedium)
local b = Instance.new("Frame")
b.AnchorPoint, b.Position, b.Size, b.BackgroundColor3, b.BackgroundTransparency, b.BorderSizePixel = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.6), UDim2.new(0.4, 0, 0, 8), Color3.new(1, 1, 1), 0.7, 0
b.Parent = f
local b2 = Instance.new("Frame")
b2.Size, b2.BackgroundColor3, b2.BorderSizePixel = UDim2.fromScale(0, 1), Color3.new(1, 1, 1), 0
b2.Parent = b
gui.Parent = ich:WaitForChild("PlayerGui")
ReplicatedFirst:RemoveDefaultLoadingScreen()

local start = os.clock()
while not (ich:GetAttribute("HimmelsweitBereit") and ich.Character) and os.clock() - start < 45 do
	local h = ReplicatedStorage:FindFirstChild("Himmelsweit")
	local z = h and h:FindFirstChild("Zustand")
	local w = z and z:GetAttribute("Gelaende") or 0
	-- gezeigt wird, wie weit der Start ist: der Hauptflughafen kommt zuerst dran
	b2.Size = UDim2.fromScale(math.clamp(math.max((w :: number) * 4, (os.clock() - start) / 45), 0.03, 0.97), 1)
	if ich:GetAttribute("HimmelsweitBereit") then
		zeile.Text = "Gleich geht es los …"
	end
	task.wait(0.1)
end
b2.Size = UDim2.fromScale(1, 1)
local t = TweenService:Create(f, TweenInfo.new(0.7), { GroupTransparency = 1 })
t:Play()
t.Completed:Wait()
gui:Destroy()
