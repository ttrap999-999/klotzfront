--!strict
-- Himmelsweit: Startskript auf dem Geraet des Spielers
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local Gemeinsam = game:GetService("ReplicatedStorage"):WaitForChild("Himmelsweit")
local Konfig = require(Gemeinsam:WaitForChild("Konfig"))
local Welt = require(Gemeinsam:WaitForChild("Welt"))
local Flugzeuge = require(Gemeinsam:WaitForChild("Flugzeuge"))
local Ton = require(script.Parent.Ton)
local Effekte = require(script.Parent.Effekte)
local FlugzeugAnsicht = require(script.Parent.FlugzeugAnsicht)
local Cockpit = require(script.Parent.Cockpit)
local Steuerung = require(script.Parent.Steuerung)
local Flug = require(script.Parent.Flug)
local Kamera = require(script.Parent.Kamera)
local Himmel = require(script.Parent.Himmel)
local Landschaft = require(script.Parent.Landschaft)
local Oberflaeche = require(script.Parent.Oberflaeche)

local ich = Players.LocalPlayer
local netz = Gemeinsam:WaitForChild("Netz")
local zustand = Gemeinsam:WaitForChild("Zustand")
local ereignis = netz:WaitForChild("Ereignis") :: RemoteEvent
local anfrage = netz:WaitForChild("Anfrage") :: RemoteFunction

-- ===== Grafikstufe =====
local stufe = if GuiService:IsTenFootInterface() then "Hoch" elseif UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "Niedrig" else "Hoch"
local angewandt = ""
local function grafik(name: string)
	if name == angewandt then
		return
	end
	local pbrAlt = angewandt ~= "" and (Konfig.GRAFIK[angewandt].pbr ~= Konfig.GRAFIK[name].pbr or Konfig.GRAFIK[angewandt].feinheit ~= Konfig.GRAFIK[name].feinheit)
	local erstes = angewandt == ""
	angewandt = name
	local g = Konfig.GRAFIK[name]
	FlugzeugAnsicht.stufe, Cockpit.stufe, Landschaft.stufe, Effekte.stufe = g, g, g, g
	Himmel.grafik(g)
	if not erstes then
		if pbrAlt then
			FlugzeugAnsicht.neuAufbauen()
		end
		Landschaft.baeume()
		task.spawn(Landschaft.fernsicht)
	end
end

Himmel.start(zustand)
grafik(stufe)
Oberflaeche.start(netz)
Steuerung.start()
Flug.start(netz, zustand)
Effekte.start()
FlugzeugAnsicht.start()
Landschaft.start()
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
end)

function Oberflaeche.anwenden()
	local e = Oberflaeche.einst
	grafik(e.grafik or stufe)
	Flug.hilfe = e.hilfe ~= false
	Steuerung.umkehrNick = e.umkehrNick == true
	Steuerung.empfindlich = e.empfindlich or 1
	Kamera.bewegung, Himmel.bewegung = e.bewegung ~= false, e.bewegung ~= false
	Ton.laut(e.ton ~= false)
end
Flug.meldung = function(t: string)
	Oberflaeche.melde(t)
	Ton.einmal("Schalter", nil, 0.35, 1)
end

-- ===== Ein- und Aussteigen =====
local mitflug: { modell: Model, wurzel: BasePart, d: Flugzeuge.Daten }? = nil
local hudAus = false

local function figurZeigen(an: boolean)
	local c = ich.Character
	if c then
		for _, p in c:GetDescendants() do
			if p:IsA("BasePart") or p:IsA("Decal") then
				(p :: any).LocalTransparencyModifier = if an then 0 else 1
			end
		end
	end
end

-- Im Flugzeug: kein Aufstehen durch Springen, keine Lauf-Tasten auf dem Bildschirm
local function sitzen(an: boolean)
	GuiService.TouchControlsEnabled = not an
	local c = ich.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if h then
		h:SetStateEnabled(Enum.HumanoidStateType.Jumping, not an)
	end
end

local function zuFuss()
	sitzen(false)
	Himmel.lichtRetten()
	Flug.aussteigen()
	Cockpit.weg()
	mitflug = nil
	FlugzeugAnsicht.eigen, FlugzeugAnsicht.eigenerStand = nil, nil
	Steuerung.aktiv = false
	local k = workspace.CurrentCamera
	k.CameraType = Enum.CameraType.Custom
	k.FieldOfView = 70
	local c = ich.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if h then
		k.CameraSubject = h
	end
	figurZeigen(true)
	ProximityPromptService.Enabled = true
end

local function einsteigen(m: Model)
	if m:GetAttribute("Pilot") ~= ich.UserId or Flug.modell() == m then
		return
	end
	if Flug.einsteigen(m) then
		FlugzeugAnsicht.eigen = m
		sitzen(true)
		ProximityPromptService.Enabled = false
		Kamera.setze(1)
		Steuerung.aktiv = not Oberflaeche.offen()
		local d = Flug.daten()
		if d then
			task.spawn(Cockpit.bauen, d)
			Oberflaeche.melde(string.format("Willkommen an Bord! Abheben bei %d Knoten. C wechselt die Kamera.", d.vr), nil, 6)
		end
		-- Ziel eines laufenden Auftrags uebernehmen
		Flug.setzeZiel(Flug.ziel)
	end
end

local flugOrdner = workspace:WaitForChild("Flugzeuge")
flugOrdner.ChildAdded:Connect(function(m)
	task.defer(einsteigen, m :: Model)
end)
for _, m in flugOrdner:GetChildren() do
	task.spawn(einsteigen, m :: Model)
end
flugOrdner.ChildRemoved:Connect(function(m)
	if FlugzeugAnsicht.eigen == m or (mitflug and mitflug.modell == m) then
		zuFuss()
	end
end)

local function auftragsZiel(p: any)
	local a = p and p.auftrag
	if not a then
		return
	end
	if a.m.ziel and a.phase == 1 then
		Flug.setzeZiel({ name = "Einsatzort", punkt = Vector3.new(a.m.ziel.x, 0, a.m.ziel.z) })
	else
		local f = Welt.FlughafenNach[a.m.nach]
		if not Flug.ziel or Flug.ziel.flughafen ~= f then
			Flug.setzeZiel({ name = f.name, flughafen = f })
		end
	end
end

local letzterAuftrag = ""
local function neuesProfil(p: any)
	if not p then
		return
	end
	Oberflaeche.neuesProfil(p)
	local a = p.auftrag
	local k = if a then a.m.id .. a.m.titel .. a.phase else ""
	if k ~= letzterAuftrag then
		letzterAuftrag = k
		auftragsZiel(p)
	end
end

local AUF: { [string]: (...any) -> () } = {
	profil = neuesProfil,
	aufprall = function(ort, punkte)
		Effekte.aufprall(ort, punkte)
	end,
	explosion = function(ort, g)
		Effekte.explosion(ort, g)
	end,
	platsch = function(ort)
		Effekte.platsch(ort)
	end,
	blitz = function(w, weite, saat)
		Himmel.blitz(w, weite, saat)
	end,
	landung = Oberflaeche.landung,
	hinweis = function(t)
		Oberflaeche.melde(t, nil, 5)
	end,
	auftragPhase = function(t)
		Oberflaeche.melde(t, Color3.fromRGB(48, 160, 100), 6)
	end,
	auftragEnde = function(gut, t, lohn, ep, punkte)
		if gut then
			Oberflaeche.melde(string.format("Geschafft: %s! +%d Münzen, +%d Erfahrung (Landung %d Punkte)", t, lohn, ep, punkte), Color3.fromRGB(48, 160, 100), 9)
		else
			Oberflaeche.melde(t, Color3.fromRGB(200, 60, 50), 6)
		end
	end,
	level = function(n)
		Oberflaeche.melde("Level " .. n .. " erreicht! Schau nach neuen Flugzeugen.", Color3.fromRGB(46, 140, 255), 8)
	end,
	zurueck = function()
		Oberflaeche.melde("Das Flugzeug ist im Hangar. Dort kannst du es reparieren.", nil, 6)
		Oberflaeche.oeffne(true, "Hangar")
	end,
	mitflug = function(m)
		local w = m and m:WaitForChild("Wurzel", 10)
		local d = m and Flugzeuge.Nach[m:GetAttribute("Muster")]
		if w and d then
			mitflug = { modell = m, wurzel = w, d = d }
			Kamera.setze(2)
			sitzen(true)
			ProximityPromptService.Enabled = false
			Steuerung.aktiv = true
			Oberflaeche.melde("Du fliegst mit. Zum Aussteigen im Stand: Leertaste.", nil, 6)
		end
	end,
}
ereignis.OnClientEvent:Connect(function(was: string, ...: any)
	local f = AUF[was]
	if f then
		f(...)
	end
end)

-- Mitflieger steigen mit Springen aus, Piloten nur ueber das Menue
UserInputService.JumpRequest:Connect(function()
	if mitflug and not Flug.modell() then
		local ok, x = pcall(function()
			return anfrage:InvokeServer("aussteigen")
		end)
		if ok and x then
			zuFuss()
		end
	end
end)
ich.CharacterAdded:Connect(function(c)
	local h = c:WaitForChild("Humanoid", 10) :: Humanoid?
	if h then
		h:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		h.Died:Connect(function()
			if not Flug.modell() then
				zuFuss()
			end
		end)
	end
	if not Flug.modell() then
		zuFuss()
	end
end)

-- ===== Bedienung =====
local function kameraWechsel()
	if Flug.modell() or mitflug then
		Oberflaeche.melde("Kamera: " .. Kamera.wechseln(), nil, 1.5)
	end
end
Oberflaeche.kamera = kameraWechsel
Steuerung.taste = function(t: string)
	if t == "menue" then
		Oberflaeche.oeffne(not Oberflaeche.offen())
	elseif t == "kamera" then
		kameraWechsel()
	elseif t == "hud" then
		hudAus = not hudAus
	elseif Flug.modell() and not Oberflaeche.offen() then
		Flug.schalte(t, 1)
	end
end

local hebel: string? = nil
local gezogen = 0
Steuerung.klick = function(ort: Vector2, r: number): boolean
	hebel = nil
	if not Kamera.innen() or not Flug.modell() then
		return false
	end
	local n = Cockpit.unter(ort.X, ort.Y)
	if not n then
		return false
	end
	if n == "schub" or n == "klappen" or n == "trimmung" then
		if math.abs(r) == 1 then
			hebel, gezogen = n, 0
			if n == "klappen" and UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
				Flug.schalte("klappenRund", 1)
			end
			return true
		end
	end
	Flug.schalte(n, r)
	Ton.einmal("Schalter", nil, 0.5, 1)
	return true
end
Steuerung.ziehen = function(d: Vector2)
	if hebel == "schub" then
		Flug.setzeSchub(Flug.schub() - d.Y * 0.004)
	elseif hebel then
		gezogen += d.Y
		if math.abs(gezogen) > 26 then
			Flug.schalte(hebel, if (gezogen > 0) == (hebel == "klappen") then 1 else -1)
			gezogen = 0
		end
	end
end

-- ===== Bildschleife =====
local ortAlt: Vector3? = nil
RunService:BindToRenderStep("Himmelsweit", Enum.RenderPriority.Camera.Value + 1, function(dt)
	Steuerung.schritt(dt)
	local s = Flug.stand
	local wurzel: BasePart? = s and s.wurzel or (mitflug and mitflug.wurzel)
	local innen = false
	local auge: CFrame? = nil
	local kam: CFrame
	if wurzel and wurzel.Parent then
		local d = if s then s.d else (mitflug :: any).d
		innen = Kamera.innen() and s ~= nil
		if not s and Kamera.innen() then
			Kamera.setze(2) -- das Cockpit gehoert dem Piloten
		end
		kam, auge = Kamera.schritt(dt, wurzel, d, s == nil)
		figurZeigen(false)
	else
		Steuerung.blick, Steuerung.zoom = Vector2.zero, 0
		kam = workspace.CurrentCamera.CFrame
		Kamera.drehtempo = 0
	end
	local tempo = if wurzel then wurzel.AssemblyLinearVelocity else Vector3.zero
	if not wurzel and ortAlt then
		local v = (kam.Position - ortAlt) / math.max(dt, 1 / 240)
		tempo = if v.Magnitude < 200 then v else Vector3.zero
	end
	ortAlt = kam.Position
	FlugzeugAnsicht.eigenerStand = s and s.ansicht or nil
	FlugzeugAnsicht.schritt(dt, kam.Position, Himmel.nacht)
	-- im Cockpit stoert der eigene Rumpf von innen: vorn ausblenden
	local a = s and FlugzeugAnsicht.liste[s.modell]
	if a then
		local w = if innen then 1 else 0
		for _, st in a.stuecke do
			if st.teil == "Rumpf" and st.p and st.p.LocalTransparencyModifier ~= w and (st.art == nil or st.art == "fenster") then
				st.p.LocalTransparencyModifier = w
			end
		end
	end
	if s and auge then
		Cockpit.schritt(dt, auge, s, innen)
		Oberflaeche.hinweisCockpit = if innen then Cockpit.hinweis else ""
	end
	Himmel.schritt(dt, kam, tempo, wurzel, s ~= nil and s.licht, innen)
	Landschaft.fensterLicht(Himmel.nacht)
	Ton.flugzeuge(FlugzeugAnsicht.liste, s and s.modell or nil, innen)
	Oberflaeche.hud(s, innen, hudAus)
end)

-- Laeuft das Bild zu langsam und ist "Automatisch" gewaehlt, eine Stufe herunterschalten
task.spawn(function()
	task.wait(25)
	local bilder = 0
	RunService.RenderStepped:Connect(function()
		bilder += 1
	end)
	while true do
		bilder = 0
		task.wait(8)
		if bilder / 8 < 27 and not Oberflaeche.einst.grafik then
			local i = table.find(Konfig.GRAFIK.Reihenfolge, stufe) :: number
			if i > 1 then
				stufe = Konfig.GRAFIK.Reihenfolge[i - 1]
				grafik(stufe)
				Oberflaeche.melde("Grafik auf " .. stufe .. " gestellt, damit es flüssig läuft.", nil, 4)
				task.wait(8)
			end
		end
	end
end)

-- ===== Los geht's =====
local p: any = nil
repeat
	local ok, x = pcall(function()
		return anfrage:InvokeServer("laden")
	end)
	p = ok and x or nil
	if not p then
		task.wait(1)
	end
until p
neuesProfil(p)
ich:SetAttribute("HimmelsweitBereit", true)
if not Flug.modell() then
	Oberflaeche.oeffne(true, "Fliegen")
end
