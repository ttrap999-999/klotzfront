--!strict
-- Alle Menues und Anzeigen auf Deutsch: Fluganzeige, Touch-Tasten, Auftraege, Karte, Flugzeuge, Hangar, Einstellungen, Hilfe
local AssetService = game:GetService("AssetService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Gemeinsam = game:GetService("ReplicatedStorage"):WaitForChild("Himmelsweit")
local Konfig = require(Gemeinsam.Konfig)
local Flugzeuge = require(Gemeinsam.Flugzeuge)
local Schaden = require(Gemeinsam.Schaden)
local Welt = require(Gemeinsam.Welt)
local Flug = require(script.Parent.Flug)
local Steuerung = require(script.Parent.Steuerung)
local Ton = require(script.Parent.Ton)

local M = {}
M.profil = nil :: any
M.einst = { grafik = nil, hilfe = true, umkehrNick = false, ton = true, bewegung = true, empfindlich = 1 } :: { [string]: any }
M.anwenden = nil :: (() -> ())?
M.kamera = nil :: (() -> ())?
M.hinweisCockpit = ""
local anfrage: RemoteFunction
local C, U = Color3.fromRGB, UDim2.new
local TIEF, FLAECHE, FELD, HELL, BLAU, GRUEN, GELB, ROT, MATT = C(9, 18, 32), C(16, 30, 50), C(28, 46, 72), C(240, 245, 250), C(46, 140, 255), C(48, 200, 120), C(255, 196, 60), C(240, 76, 66), C(150, 168, 190)
local FETT, NORMAL = Enum.Font.GothamBold, Enum.Font.GothamMedium

local gui: Frame -- Flaeche, die auf jede Bildschirmgroesse skaliert wird
local menue: Frame
local seite: ScrollingFrame
local reiter: { [string]: TextButton } = {}
local aktuell = "Fliegen"
local hud: { [string]: any } = {}
local touch: Frame

local function tausend(n: number): string
	local s = tostring(math.floor(n))
	local r
	repeat
		s, r = s:gsub("^(-?%d+)(%d%d%d)", "%1.%2")
	until r == 0
	return s
end

local function neu(klasse: string, eltern: Instance?, w: { [string]: any }): any
	local i = Instance.new(klasse)
	if i:IsA("GuiObject") then
		i.BorderSizePixel = 0
	end
	for k, v in w do
		(i :: any)[k] = v
	end
	i.Parent = eltern
	return i
end
local function ecke(o: Instance, r: number)
	neu("UICorner", o, { CornerRadius = UDim.new(0, r) })
end
local function rand(o: Instance, l: number, oben: number?)
	neu("UIPadding", o, { PaddingLeft = UDim.new(0, l), PaddingRight = UDim.new(0, l), PaddingTop = UDim.new(0, oben or l), PaddingBottom = UDim.new(0, oben or l) })
end
local function schrift(eltern: Instance, t: string, g: number, w: { [string]: any }?): TextLabel
	local l = neu("TextLabel", nil, { BackgroundTransparency = 1, Text = t, TextSize = g, Font = NORMAL, TextColor3 = HELL, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Size = U(1, 0, 0, g + 6), AutomaticSize = Enum.AutomaticSize.Y })
	for k, v in w or {} do
		(l :: any)[k] = v
	end
	l.Parent = eltern
	return l
end
local function knopf(eltern: Instance, t: string, farbe: Color3, w: { [string]: any }, tun: () -> ()): TextButton
	local b = neu("TextButton", nil, { Text = t, TextSize = 18, Font = FETT, TextColor3 = HELL, BackgroundColor3 = farbe, Size = U(0, 170, 0, 44), AutoButtonColor = true })
	for k, v in w do
		(b :: any)[k] = v
	end
	ecke(b, 8)
	b.Parent = eltern
	b.Activated:Connect(function()
		Ton.einmal("Schalter", nil, 0.4, 1)
		tun()
	end)
	return b
end
local function spalte(o: Instance, abstand: number)
	neu("UIListLayout", o, { Padding = UDim.new(0, abstand), SortOrder = Enum.SortOrder.LayoutOrder })
end
local function karte(eltern: Instance, hoehe: number?): Frame
	local f = neu("Frame", eltern, { BackgroundColor3 = FLAECHE, Size = U(1, 0, 0, hoehe or 0), AutomaticSize = Enum.AutomaticSize.Y })
	ecke(f, 10)
	rand(f, 14, 12)
	spalte(f, 6)
	return f
end
local function reihe(eltern: Instance): Frame
	local f = neu("Frame", eltern, { BackgroundTransparency = 1, Size = U(1, 0, 0, 44), AutomaticSize = Enum.AutomaticSize.Y })
	neu("UIListLayout", f, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Wraps = true })
	return f
end

-- ===== Meldungen =====
local melder: Frame
function M.melde(t: string, farbe: Color3?, dauer: number?)
	local l = neu("TextLabel", melder, { Text = t, TextSize = 18, Font = FETT, TextColor3 = HELL, BackgroundColor3 = farbe or TIEF, BackgroundTransparency = 0.15, AutomaticSize = Enum.AutomaticSize.XY, TextWrapped = false })
	ecke(l, 8)
	rand(l, 14, 8)
	task.delay(dauer or 3, function()
		local tw = TweenService:Create(l, TweenInfo.new(0.35), { TextTransparency = 1, BackgroundTransparency = 1 })
		tw:Play()
		tw.Completed:Wait()
		l:Destroy()
	end)
	local alle: { Instance } = {}
	for _, k in melder:GetChildren() do
		if k:IsA("TextLabel") then
			table.insert(alle, k)
		end
	end
	if #alle > 4 then
		alle[1]:Destroy()
	end
end

local function frage(...: any): (any, any)
	local a = { ... }
	local ok, x, y = pcall(function()
		return anfrage:InvokeServer(unpack(a))
	end)
	if not ok then
		return nil, "Keine Verbindung zum Server."
	end
	return x, y
end
local beschaeftigt = false
local function tue(erfolg: string?, ...: any): boolean
	if beschaeftigt then
		return false
	end
	beschaeftigt = true
	local x, y = frage(...)
	beschaeftigt = false
	if x then
		if type(y) == "string" then
			M.melde(y, GRUEN)
		elseif erfolg then
			M.melde(erfolg, GRUEN)
		end
		return true
	end
	M.melde(if type(y) == "string" then y else "Das hat nicht geklappt.", ROT)
	return false
end

-- ===== Seiten =====
local SEITEN: { [string]: () -> () } = {}
local zeige: (string) -> ()
local wahl = { muster = Konfig.START_FLUGZEUG, ort = nil :: string? }

local function besitz(): { Flugzeuge.Daten }
	local l = {}
	for _, d in Flugzeuge.Liste do
		if M.profil and M.profil.flugzeuge[d.id] then
			table.insert(l, d)
		end
	end
	return l
end
local function schadenswerte(d: Flugzeuge.Daten): { [string]: number }
	local e = M.profil.flugzeuge[d.id]
	local w = {}
	for _, t in Flugzeuge.teile(d) do
		w[t] = e and e.schaden[t] or 100
	end
	-- das aktive Flugzeug hat aktuellere Werte
	local m = Flug.modell()
	if m and m:GetAttribute("Muster") == d.id then
		for t in w do
			w[t] = (m:GetAttribute("S_" .. t) or 100) :: number
		end
	end
	return w
end

function SEITEN.Fliegen()
	local p = M.profil
	schrift(seite, "Flugzeug wählen", 22, { Font = FETT })
	local r = reihe(seite)
	for _, d in besitz() do
		local z = Schaden.gesamt(schadenswerte(d))
		knopf(r, d.name .. string.format("\nZustand %d %%", z), if wahl.muster == d.id then BLAU else FELD, { Size = U(0, 215, 0, 62), TextSize = 16 }, function()
			wahl.muster = d.id
			zeige("Fliegen")
		end)
	end
	schrift(seite, "Startflughafen", 22, { Font = FETT })
	local ort = wahl.ort or p.ort
	local r2 = reihe(seite)
	for _, f in Welt.Flughaefen do
		knopf(r2, f.name, if ort == f.id then BLAU else FELD, { Size = U(0, 215, 0, 48), TextSize = 16 }, function()
			wahl.ort = f.id
			zeige("Fliegen")
		end)
	end
	local d = Flugzeuge.Nach[wahl.muster]
	local k = karte(seite)
	schrift(k, d.name, 20, { Font = FETT })
	schrift(k, string.format("Abheben bei %d Knoten  •  Reise %d Knoten  •  Landen bei %d Knoten  •  höchstens %d Knoten", d.vr, d.reise, d.vref, d.vne), 16, { TextColor3 = MATT })
	local r3 = reihe(seite)
	local function los(platz: string)
		M.melde("Flugzeug wird bereitgestellt …", nil, 2)
		if tue(nil, "starten", wahl.muster, ort, platz) then
			M.oeffne(false)
		end
	end
	knopf(r3, "Am Vorfeld starten", GRUEN, { Size = U(0, 230, 0, 52) }, function()
		los("vorfeld")
	end)
	knopf(r3, "Direkt auf die Startbahn", BLAU, { Size = U(0, 260, 0, 52) }, function()
		los("bahn")
	end)
	if Flug.modell() then
		knopf(r3, "Aussteigen", FELD, { Size = U(0, 150, 0, 52) }, function()
			if tue("Du bist ausgestiegen.", "aussteigen") then
				M.oeffne(false)
			end
		end)
		knopf(r3, "Zurück in den Hangar", ROT, { Size = U(0, 230, 0, 52) }, function()
			tue("Das Flugzeug steht wieder im Hangar.", "zurueck")
		end)
	end
end

function SEITEN.Auftraege()
	local a = M.profil.auftrag
	if a then
		local k = karte(seite)
		schrift(k, "Dein Auftrag: " .. a.m.titel, 20, { Font = FETT })
		schrift(k, a.m.text, 16)
		schrift(k, string.format("Lohn bis zu %s Münzen  •  %d Erfahrung", tausend(a.m.lohn * 1.1), a.m.ep), 16, { TextColor3 = GELB })
		knopf(k, "Auftrag abbrechen", ROT, { Size = U(0, 210, 0, 44) }, function()
			tue(nil, "abbrechen")
			zeige("Auftraege")
		end)
		return
	end
	local liste, warum = frage("auftraege")
	if aktuell ~= "Auftraege" or not menue.Visible then
		return
	end
	if not liste then
		schrift(seite, if type(warum) == "string" then warum else "Keine Aufträge.", 18, { TextColor3 = MATT })
		return
	end
	local FARBE = { Passagiere = BLAU, Fracht = GELB, Rettung = ROT }
	for i, m in liste do
		local k = karte(seite)
		schrift(k, m.titel, 19, { Font = FETT, TextColor3 = (FARBE :: any)[m.art] })
		schrift(k, m.text, 16)
		schrift(k, string.format("%s Münzen  •  %d Erfahrung  •  %d Minuten Zeit", tausend(m.lohn), m.ep, m.zeit / 60), 16, { TextColor3 = MATT })
		knopf(k, "Annehmen", GRUEN, { Size = U(0, 150, 0, 42) }, function()
			if tue("Auftrag angenommen. Guten Flug!", "annehmen", i) then
				M.oeffne(false)
			end
		end)
	end
end

local kartenBild: any = nil
local RAND = { x0 = -16500, z0 = -28500, b = 43000 }
function SEITEN.Karte()
	schrift(seite, "Tippe auf einen Flughafen, um ihn als Ziel zu setzen. Der Autopilot kann dorthin fliegen und landen.", 16, { TextColor3 = MATT })
	local f = neu("Frame", seite, { BackgroundColor3 = C(16, 62, 92), Size = U(0, 520, 0, 520), ClipsDescendants = true })
	ecke(f, 10)
	if kartenBild == nil then
		kartenBild = false
		pcall(function()
			local n = 260
			local b = buffer.create(n * n * 4)
			for y = 0, n - 1 do
				for x = 0, n - 1 do
					local h = Welt.hoehe(RAND.x0 + x / n * RAND.b, RAND.z0 + y / n * RAND.b)
					local c = if h < 0 then C(16, 62, 92):Lerp(C(40, 120, 150), math.clamp((h + 40) / 40, 0, 1)) elseif h < 8 then C(214, 200, 156) elseif h > 600 then C(240, 243, 248) else C(92, 130, 66):Lerp(C(120, 104, 84), math.clamp(h / 420, 0, 1))
					buffer.writeu32(b, (y * n + x) * 4, bit32.bor(math.floor(c.R * 255), bit32.lshift(math.floor(c.G * 255), 8), bit32.lshift(math.floor(c.B * 255), 16), 0xFF000000))
				end
				if y % 20 == 0 then
					task.wait()
				end
			end
			local e = AssetService:CreateEditableImage({ Size = Vector2.new(n, n) })
			e:WritePixelsBuffer(Vector2.zero, e.Size, b)
			kartenBild = Content.fromObject(e)
		end)
		if not f.Parent then
			return
		end
	end
	if kartenBild then
		neu("ImageLabel", f, { Size = U(1, 0, 1, 0), BackgroundTransparency = 1, ImageContent = kartenBild })
	else
		for _, i in Welt.Inseln do
			local r = i.r / RAND.b * 2
			local k = neu("Frame", f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = U((i.x - RAND.x0) / RAND.b, 0, (i.z - RAND.z0) / RAND.b, 0), Size = U(r, 0, r, 0), BackgroundColor3 = C(84, 120, 62) })
			neu("UICorner", k, { CornerRadius = UDim.new(0.5, 0) })
		end
	end
	local function ort(x: number, z: number): UDim2
		return U((x - RAND.x0) / RAND.b, 0, (z - RAND.z0) / RAND.b, 0)
	end
	for _, i in Welt.Inseln do
		schrift(f, i.name, 13, { AnchorPoint = Vector2.new(0.5, 0), Position = ort(i.x, i.z) + U(0, 0, 0, 16), Size = U(0, 140, 0, 16), TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.5 })
	end
	for _, h in Welt.Flughaefen do
		local ziel = Flug.ziel and Flug.ziel.flughafen == h
		knopf(f, h.id, if ziel then GRUEN else BLAU, { AnchorPoint = Vector2.new(0.5, 0.5), Position = ort(h.x, h.z), Size = U(0, 52, 0, 28), TextSize = 14 }, function()
			Flug.setzeZiel({ name = h.name, flughafen = h })
			M.melde("Ziel: " .. h.name .. ". Nach dem Abheben „Route“ drücken.", GRUEN)
			zeige("Karte")
		end)
	end
	local s = Flug.stand
	if s then
		neu("TextLabel", f, { Text = "▲", TextSize = 24, Font = FETT, TextColor3 = GELB, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = U(0, 26, 0, 26), Position = ort(s.ort.X, s.ort.Z), Rotation = s.kurs, ZIndex = 5 })
	end
end

function SEITEN.Flugzeuge()
	local p = M.profil
	for _, d in Flugzeuge.Liste do
		local k = karte(seite)
		schrift(k, d.name, 20, { Font = FETT })
		schrift(k, string.format("%s  •  %s kg  •  Spannweite %s m  •  Reise %d Knoten  •  Zuladung %s kg", d.art, tausend(d.masse), (tostring(d.spannweite):gsub("%.", ",")), d.reise, tausend(d.zuladung)), 16, { TextColor3 = MATT })
		if p.flugzeuge[d.id] then
			schrift(k, "Gehört dir", 17, { TextColor3 = GRUEN, Font = FETT })
		elseif p.level < d.level then
			schrift(k, string.format("Ab Level %d  •  %s Münzen", d.level, tausend(d.preis)), 17, { TextColor3 = GELB })
		else
			knopf(k, "Kaufen: " .. tausend(d.preis) .. " Münzen", if p.muenzen >= d.preis then GRUEN else FELD, { Size = U(0, 270, 0, 44) }, function()
				if tue(d.name .. " gehört jetzt dir!", "kaufen", d.id) then
					zeige("Flugzeuge")
				end
			end)
		end
	end
end

local TEILE = { Rumpf = "Rumpf", FluegelL = "Flügel links", FluegelR = "Flügel rechts", Leitwerk = "Leitwerk", Fahrwerk = "Fahrwerk" } :: { [string]: string }
function SEITEN.Hangar()
	for _, d in besitz() do
		local k = karte(seite)
		local w = schadenswerte(d)
		schrift(k, d.name, 20, { Font = FETT })
		local r = reihe(k)
		for _, t in Flugzeuge.teile(d) do
			local st = Schaden.stufe(w[t])
			local l = neu("TextLabel", r, { Text = string.format("%s\n%s", TEILE[t] or t:gsub("Motor", "Motor "), if st == 0 then "heil" elseif st == 1 then "Kratzer" elseif st == 2 then "verbeult" else "ab"), TextSize = 14, Font = NORMAL, TextColor3 = HELL, BackgroundColor3 = if st == 0 then C(30, 92, 66) elseif st == 1 then C(120, 112, 36) elseif st == 2 then C(160, 92, 24) else C(150, 40, 36), Size = U(0, 108, 0, 44) })
			ecke(l, 6)
		end
		local preis = Schaden.reparaturpreis(d.preis, w, Konfig.REPARATUR_FAKTOR)
		local tank = M.profil.flugzeuge[d.id].tank
		local m = Flug.modell()
		if m and m:GetAttribute("Muster") == d.id then
			tank = m:GetAttribute("Tank") or tank
		end
		local r2 = reihe(k)
		if preis > 0 then
			knopf(r2, "Reparieren: " .. tausend(preis) .. " Münzen", GRUEN, { Size = U(0, 280, 0, 44) }, function()
				tue(nil, "reparieren", d.id)
				zeige("Hangar")
			end)
		end
		knopf(r2, string.format("Tanken (%d %% voll)", tank), BLAU, { Size = U(0, 220, 0, 44) }, function()
			tue(nil, "tanken", d.id)
			zeige("Hangar")
		end)
	end
	schrift(seite, "Ein Flugzeug, das draußen steht, wird am Hangar repariert: hinrollen und anhalten.", 15, { TextColor3 = MATT })
end

function SEITEN.Einstellungen()
	local e = M.einst
	local function sichern()
		if M.anwenden then
			M.anwenden()
		end
		task.spawn(frage, "einstellungen", e)
		zeige("Einstellungen")
	end
	schrift(seite, "Grafik", 20, { Font = FETT })
	local r = reihe(seite)
	knopf(r, "Automatisch", if not e.grafik then BLAU else FELD, { Size = U(0, 150, 0, 44) }, function()
		e.grafik = nil
		sichern()
	end)
	for _, n in Konfig.GRAFIK.Reihenfolge do
		knopf(r, n, if e.grafik == n then BLAU else FELD, { Size = U(0, 120, 0, 44) }, function()
			e.grafik = n
			sichern()
		end)
	end
	local function schalter(titel: string, text: string, k: string)
		local f = karte(seite)
		schrift(f, titel, 18, { Font = FETT })
		schrift(f, text, 15, { TextColor3 = MATT })
		knopf(f, if e[k] then "An" else "Aus", if e[k] then GRUEN else FELD, { Size = U(0, 100, 0, 38) }, function()
			e[k] = not e[k]
			sichern()
		end)
	end
	schalter("Flughilfe", "Hält das Flugzeug ruhig, wenn du loslässt, und verhindert starke Schräglage.", "hilfe")
	schalter("Höhenruder umkehren", "Oben und unten vertauschen.", "umkehrNick")
	schalter("Kamerabewegung", "Kopfbewegung und Bewegungsunschärfe.", "bewegung")
	schalter("Ton", "Alle Geräusche.", "ton")
	schrift(seite, "Empfindlichkeit", 18, { Font = FETT })
	local r2 = reihe(seite)
	for _, w in { 0.6, 0.8, 1, 1.3, 1.7 } do
		knopf(r2, string.format("%d %%", w * 100 + 0.5), if e.empfindlich == w then BLAU else FELD, { Size = U(0, 90, 0, 40) }, function()
			e.empfindlich = w
			sichern()
		end)
	end
end

function SEITEN.Hilfe()
	local function block(t: string, zeilen: { string })
		local k = karte(seite)
		schrift(k, t, 19, { Font = FETT })
		for _, z in zeilen do
			schrift(k, z, 16)
		end
	end
	block("So startest du", { "1. Klappen einmal ausfahren (F).", "2. Vollgas (Umschalttaste halten). Die Parkbremse löst sich von selbst.", "3. Mit Q und E in der Bahnmitte bleiben.", "4. Bei der Abhebe-Geschwindigkeit sanft ziehen (S).", "5. Fahrwerk einfahren (G), Klappen einfahren (V)." })
	block("So landest du", { "Klappen und Fahrwerk ausfahren, auf die Lande-Geschwindigkeit bremsen, zwei weiße und zwei rote Lichter neben der Bahn sehen, kurz vor dem Boden sanft ziehen.", "Oder: Ziel auf der Karte setzen und nach dem Abheben „Route“ drücken. Der Autopilot landet selbst." })
	block("Tastatur", { "W A S D: steuern    Q E: Seitenruder    Umschalt / Strg: Schub    B: bremsen", "F V: Klappen    G: Fahrwerk    X: Bremsklappen    R: Schubumkehr    P: Parkbremse", "T: Tempomat    Bild auf/ab: Tempo wählen    Z: Autopilot    Pfeiltasten: Kurs und Höhe wählen", "N: Route zum Ziel    K: automatische Landung    I: Triebwerke    L: Licht    C: Kamera    M: Menü    H: Anzeige", "Maus ziehen: umschauen. Im Cockpit kannst du Hebel und Knöpfe anklicken; das Mausrad dreht die Drehknöpfe." })
	block("Gamepad", { "Linker Stick: steuern    Rechter Stick: umschauen    RT / LT: Schub    LB / RB: Seitenruder    A: bremsen", "B: Fahrwerk    X: Klappen    Y: Kamera    Steuerkreuz: Bremsklappen, Autopilot, Parkbremse, Schubumkehr", "Linken Stick drücken: Route    Rechten Stick drücken: Landung    Ansicht-Taste: Menü" })
	block("Handy und Tablet", { "Links steuerst du, rechts schiebst du den Schub. Wische auf freier Fläche, um dich umzusehen." })
end

local TITEL = { { "Fliegen", "Fliegen" }, { "Auftraege", "Aufträge" }, { "Karte", "Karte" }, { "Flugzeuge", "Flugzeuge" }, { "Hangar", "Hangar" }, { "Einstellungen", "Einstellungen" }, { "Hilfe", "Hilfe" } }

zeige = function(name: string)
	aktuell = name
	for n, b in reiter do
		b.BackgroundColor3 = if n == name then BLAU else FELD
	end
	for _, k in seite:GetChildren() do
		if k:IsA("GuiObject") then
			k:Destroy()
		end
	end
	if not M.profil then
		schrift(seite, "Dein Spielstand wird geladen …", 18)
		return
	end
	-- Reihenfolge der Kinder = Reihenfolge des Einfuegens
	SEITEN[name]()
	if GuiService:IsTenFootInterface() or UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1 then
		GuiService.SelectedObject = reiter[name]
	end
end

function M.oeffne(an: boolean, name: string?)
	menue.Visible = an
	Steuerung.aktiv = not an and Flug.modell() ~= nil
	if an then
		zeige(name or aktuell)
	else
		GuiService.SelectedObject = nil
	end
end
function M.offen(): boolean
	return menue.Visible
end

function M.neuesProfil(p: any)
	if not p then
		return
	end
	local erstes = M.profil == nil
	M.profil = p
	p.erhalten = os.clock()
	hud.muenzen.Text = tausend(p.muenzen) .. " Münzen"
	local a, b = Konfig.epFuer(p.level), Konfig.epFuer(p.level + 1)
	hud.level.Text = "Level " .. p.level
	hud.balken.Size = U(math.clamp((p.ep - a) / (b - a), 0, 1), 0, 1, 0)
	if erstes then
		for k, w in p.einstellungen do
			M.einst[k] = w
		end
		if M.anwenden then
			M.anwenden()
		end
		if not p.speichern then
			M.melde("Achtung: Speichern ist gerade nicht möglich.", GELB, 8)
		end
	end
	if menue.Visible and (aktuell == "Fliegen" or erstes) then
		zeige(aktuell)
	end
end

function M.landung(l: any, muenzen: number, ep: number)
	local f = neu("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0), Position = U(0.5, 0, 0.16, 0), Size = U(0, 380, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = TIEF, BackgroundTransparency = 0.12 })
	ecke(f, 12)
	rand(f, 18, 14)
	spalte(f, 5)
	local mitte = { TextXAlignment = Enum.TextXAlignment.Center }
	schrift(f, l.text, 26, { Font = FETT, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = if l.punkte >= 60 then GRUEN elseif l.punkte >= 35 then GELB else ROT })
	schrift(f, l.punkte .. " von 100 Punkten", 20, mitte)
	schrift(f, string.format("Sinkrate %d Fuß/min  •  %s m neben der Mitte", l.sinken / Konfig.FT * 60, (string.format("%.1f", math.abs(l.quer)):gsub("%.", ","))), 16, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = MATT })
	schrift(f, string.format("+%d Münzen   +%d Erfahrung", muenzen, ep), 17, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = GELB })
	task.delay(7, function()
		f:Destroy()
	end)
end

-- ===== Fluganzeige =====
local function setze(o: any, k: string, w: any)
	if o[k] ~= w then
		o[k] = w
	end
end

function M.hud(s: any, innen: boolean, aus: boolean)
	local an = s ~= nil and not menue.Visible and not aus
	setze(hud.flug, "Visible", an and not innen)
	setze(touch, "Visible", an and UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
	setze(hud.tipp, "Visible", an and innen and M.hinweisCockpit ~= "")
	setze(hud.oben, "Visible", not aus)
	local a = M.profil and M.profil.auftrag
	setze(hud.auftrag, "Visible", a ~= nil and an)
	if a and an then
		local rest = math.max(a.rest - (os.clock() - M.profil.erhalten), 0)
		setze(hud.auftrag, "Text", string.format("%s\n%s\nNoch %d:%02d", a.m.titel, if a.m.ziel and a.phase == 1 then "Zum Einsatzort fliegen, tief überfliegen" elseif s.boden and s.zielFlughafen then "Am Ziel landen und anhalten" else "Fliege nach " .. Welt.FlughafenNach[a.m.nach].name, rest // 60, rest % 60))
	end
	if not an then
		return
	end
	if innen then
		local m = UserInputService:GetMouseLocation()
		hud.tipp.Position = UDim2.fromOffset((m.X + 18) / hud.mass.Scale, (m.Y + 12) / hud.mass.Scale)
		setze(hud.tipp, "Text", M.hinweisCockpit)
		return
	end
	setze(hud.fahrt, "Text", string.format("%d", s.ias))
	setze(hud.fahrt, "TextColor3", if s.abriss or s.ias > s.d.vne then ROT else HELL)
	setze(hud.hoehe, "Text", tausend(math.max(s.hoeheFt, 0)))
	setze(hud.steig, "Text", string.format("%+d Fuß/min", math.floor(s.vsFpm / 50 + 0.5) * 50))
	setze(hud.kurs, "Text", string.format("%03d°", s.kurs % 360))
	setze(hud.schub, "Text", string.format("Schub %d %%%s", s.schub * 100, if s.umkehr then " UMKEHR" else ""))
	hud.schubBalken.Size = U(s.schub, 0, 1, 0)
	setze(hud.klappen, "Text", string.format("Klappen %d %%", s.klappenSoll * 100))
	setze(hud.rad, "Text", if s.d.form.fest then "Fahrwerk fest" elseif s.fahrwerk > 0.95 then "Fahrwerk draußen" elseif s.fahrwerk < 0.05 then "Fahrwerk drin" else "Fahrwerk läuft …")
	setze(hud.tank, "Text", string.format("Tank %d %%", s.tank))
	setze(hud.tank, "TextColor3", if s.tank < 15 then ROT else MATT)
	local p = s.pilot
	setze(hud.auto, "Text", table.concat({ if p.fahrt then "TEMPOMAT " .. p.zFahrt else "", if p.anflug then "LANDUNG" elseif p.nav then "ROUTE" elseif p.an then string.format("AUTOPILOT %03d° / %d ft", p.zKurs, p.zHoehe) else "" }, "   "))
	local m = s.meldungen[1]
	setze(hud.warn, "Text", if m[2] >= 2 then m[1] else "")
	setze(hud.warn, "TextColor3", if m[2] == 3 then ROT else GELB)
	setze(hud.ziel, "Text", if s.zielPunkt then string.format("%s  %.1f km", s.zielName, (Vector3.new(s.ort.X, 0, s.ort.Z) - Vector3.new(s.zielPunkt.X, 0, s.zielPunkt.Z)).Magnitude / 3000) else "")
	if s.zielPunkt then
		local d = s.zielPunkt - s.ort
		hud.pfeil.Rotation = math.deg(math.atan2(d.X, -d.Z)) - s.kurs
	end
	setze(hud.pfeil, "Visible", s.zielPunkt ~= nil)
	if touch.Visible then
		hud.griff.Position = U(0.5, 0, 1 - s.schub, 0)
	end
end

local function baueHud()
	-- oben: Muenzen, Level, Menue
	hud.oben = neu("Frame", gui, { BackgroundTransparency = 1, Position = U(0, 0, 0, 8), Size = U(1, -12, 0, 48) })
	local b = neu("Frame", hud.oben, { BackgroundColor3 = TIEF, BackgroundTransparency = 0.25, AnchorPoint = Vector2.new(1, 0), Position = U(1, 0, 0, 0), Size = U(0, 420, 1, 0) })
	ecke(b, 10)
	hud.level = schrift(b, "Level 1", 17, { Font = FETT, Position = U(0, 14, 0, 5), Size = U(0, 90, 0, 20) })
	local bb = neu("Frame", b, { BackgroundColor3 = FELD, Position = U(0, 14, 0, 32), Size = U(0, 90, 0, 7) })
	ecke(bb, 4)
	hud.balken = neu("Frame", bb, { BackgroundColor3 = GRUEN, Size = U(0, 0, 1, 0) })
	ecke(hud.balken, 4)
	hud.muenzen = schrift(b, "", 18, { Font = FETT, TextColor3 = GELB, Position = U(0, 116, 0, 12), Size = U(0, 190, 0, 24) })
	knopf(b, "Menü", BLAU, { AnchorPoint = Vector2.new(1, 0), Position = U(1, -6, 0, 5), Size = U(0, 96, 0, 38) }, function()
		M.oeffne(not menue.Visible)
	end)
	melder = neu("Frame", gui, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = U(0.5, 0, 0, 64), Size = U(0, 700, 0, 180), ZIndex = 20 })
	neu("UIListLayout", melder, { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center })
	hud.auftrag = schrift(gui, "", 16, { Position = U(0, 12, 0, 64), Size = U(0, 300, 0, 0), BackgroundColor3 = TIEF, BackgroundTransparency = 0.25 })
	ecke(hud.auftrag, 8)
	rand(hud.auftrag, 12, 8)
	hud.tipp = neu("TextLabel", gui, { AutomaticSize = Enum.AutomaticSize.XY, Text = "", TextSize = 17, Font = FETT, TextColor3 = HELL, BackgroundColor3 = TIEF, BackgroundTransparency = 0.1, Visible = false, ZIndex = 30 })
	ecke(hud.tipp, 6)
	rand(hud.tipp, 10, 5)

	local f = neu("Frame", gui, { BackgroundTransparency = 1, Size = U(1, 0, 1, 0), Visible = false })
	hud.flug = f
	local unten = neu("Frame", f, { BackgroundColor3 = TIEF, BackgroundTransparency = 0.3, AnchorPoint = Vector2.new(0.5, 1), Position = U(0.5, 0, 1, -14), Size = U(0, 640, 0, 104) })
	ecke(unten, 12)
	local function wert(x: number, titel: string, b2: number): TextLabel
		schrift(unten, titel, 13, { Position = U(0, x, 0, 8), Size = U(0, b2, 0, 16), TextColor3 = MATT })
		return schrift(unten, "", 32, { Font = FETT, Position = U(0, x, 0, 24), Size = U(0, b2, 0, 36), TextWrapped = false })
	end
	hud.fahrt, hud.hoehe, hud.kurs = wert(18, "KNOTEN", 90), wert(118, "HÖHE IN FUSS", 130), wert(258, "KURS", 90)
	hud.steig = schrift(unten, "", 15, { Position = U(0, 118, 0, 72), Size = U(0, 140, 0, 20), TextColor3 = MATT })
	hud.tank = schrift(unten, "", 15, { Position = U(0, 18, 0, 72), Size = U(0, 90, 0, 20) })
	hud.schub = schrift(unten, "", 15, { Position = U(0, 368, 0, 10), Size = U(0, 250, 0, 18), Font = FETT })
	local sb = neu("Frame", unten, { BackgroundColor3 = FELD, Position = U(0, 368, 0, 33), Size = U(0, 250, 0, 9) })
	ecke(sb, 4)
	hud.schubBalken = neu("Frame", sb, { BackgroundColor3 = BLAU, Size = U(0, 0, 1, 0) })
	ecke(hud.schubBalken, 4)
	hud.klappen = schrift(unten, "", 15, { Position = U(0, 368, 0, 50), Size = U(0, 110, 0, 18), TextColor3 = MATT })
	hud.rad = schrift(unten, "", 15, { Position = U(0, 484, 0, 50), Size = U(0, 150, 0, 18), TextColor3 = MATT })
	hud.auto = schrift(unten, "", 15, { Position = U(0, 258, 0, 74), Size = U(0, 370, 0, 18), TextColor3 = GRUEN, Font = FETT })
	hud.warn = schrift(f, "", 26, { Font = FETT, AnchorPoint = Vector2.new(0.5, 1), Position = U(0.5, 0, 1, -128), Size = U(0, 640, 0, 32), TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.4 })
	hud.pfeil = neu("TextLabel", f, { Text = "▲", TextSize = 28, Font = FETT, TextColor3 = GRUEN, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = U(0.5, 0, 0, 14), Size = U(0, 32, 0, 32) })
	hud.ziel = schrift(f, "", 17, { AnchorPoint = Vector2.new(0.5, 0), Position = U(0.5, 0, 0, 46), Size = U(0, 300, 0, 20), TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.5 })
end

-- ===== Touch =====
local function baueTouch()
	touch = neu("Frame", gui, { BackgroundTransparency = 1, Size = U(1, 0, 1, 0), Visible = false })
	local kreis = neu("Frame", touch, { AnchorPoint = Vector2.new(0, 1), Position = U(0, 26, 1, -30), Size = U(0, 200, 0, 200), BackgroundColor3 = TIEF, BackgroundTransparency = 0.55, Active = true })
	neu("UICorner", kreis, { CornerRadius = UDim.new(0.5, 0) })
	local knauf = neu("Frame", kreis, { AnchorPoint = Vector2.new(0.5, 0.5), Position = U(0.5, 0, 0.5, 0), Size = U(0, 76, 0, 76), BackgroundColor3 = HELL, BackgroundTransparency = 0.25 })
	neu("UICorner", knauf, { CornerRadius = UDim.new(0.5, 0) })
	local bahn = neu("Frame", touch, { AnchorPoint = Vector2.new(1, 1), Position = U(1, -26, 1, -40), Size = U(0, 64, 0, 230), BackgroundColor3 = TIEF, BackgroundTransparency = 0.45, Active = true })
	ecke(bahn, 14)
	hud.griff = neu("TextLabel", bahn, { AnchorPoint = Vector2.new(0.5, 0.5), Position = U(0.5, 0, 1, 0), Size = U(0, 72, 0, 40), BackgroundColor3 = BLAU, Text = "SCHUB", TextSize = 14, Font = FETT, TextColor3 = HELL })
	ecke(hud.griff, 10)
	local wer: { [Instance]: InputObject } = {}
	local function lies(e: InputObject)
		local p = Vector2.new(e.Position.X, e.Position.Y)
		if wer[kreis] == e then
			local r = kreis.AbsoluteSize.X / 2
			local d = (p - kreis.AbsolutePosition - kreis.AbsoluteSize / 2) / r
			if d.Magnitude > 1 then
				d = d.Unit
			end
			knauf.Position = U(0.5 + d.X * 0.5, 0, 0.5 + d.Y * 0.5, 0)
			local function k(x: number): number
				return math.sign(x) * math.abs(x) ^ 1.5
			end
			Steuerung.touch.x, Steuerung.touch.y = k(d.X), k(d.Y)
		elseif wer[bahn] == e then
			Steuerung.touch.schub = math.clamp(1 - (p.Y - bahn.AbsolutePosition.Y) / bahn.AbsoluteSize.Y, 0, 1)
		end
	end
	for _, o in { kreis, bahn } do
		o.InputBegan:Connect(function(e: InputObject)
			if e.UserInputType == Enum.UserInputType.Touch and not wer[o] then
				wer[o] = e
				lies(e)
			end
		end)
	end
	UserInputService.InputChanged:Connect(lies)
	UserInputService.InputEnded:Connect(function(e)
		if wer[kreis] == e then
			wer[kreis] = nil
			knauf.Position = U(0.5, 0, 0.5, 0)
			Steuerung.touch.x, Steuerung.touch.y = 0, 0
		elseif wer[bahn] == e then
			wer[bahn] = nil
		end
	end)
	local tasten = neu("Frame", touch, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = U(1, -108, 1, -128), Size = U(0, 276, 0, 270) })
	neu("UIGridLayout", tasten, { CellSize = UDim2.fromOffset(86, 48), CellPadding = UDim2.fromOffset(8, 8), HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Bottom, SortOrder = Enum.SortOrder.LayoutOrder })
	for i, t in { { "Kamera", "" }, { "Tempomat", "tempomat" }, { "Autopilot", "ap" }, { "Route", "nav" }, { "Landung", "anflug" }, { "Licht", "licht" }, { "Klappen", "klappenRund" }, { "Fahrwerk", "fahrwerk" }, { "Bremskl.", "stoerklappen" }, { "Umkehr", "umkehr" }, { "Park", "park" } } do
		knopf(tasten, t[1], TIEF, { LayoutOrder = i, TextSize = 14, BackgroundTransparency = 0.3 }, function()
			if t[2] == "" then
				if M.kamera then
					M.kamera()
				end
			else
				Flug.schalte(t[2], 1)
			end
		end)
	end
	local bremse = neu("TextButton", tasten, { LayoutOrder = 12, Text = "Bremse", TextSize = 14, Font = FETT, TextColor3 = HELL, BackgroundColor3 = ROT, BackgroundTransparency = 0.25 })
	ecke(bremse, 8)
	bremse.InputBegan:Connect(function()
		Steuerung.touch.bremse = true
	end)
	bremse.InputEnded:Connect(function()
		Steuerung.touch.bremse = false
	end)
end

function M.start(netz: Instance)
	anfrage = netz:WaitForChild("Anfrage") :: RemoteFunction
	local schirm = neu("ScreenGui", nil, { Name = "Himmelsweit", ResetOnSpawn = false, DisplayOrder = 5, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	gui = neu("Frame", schirm, { BackgroundTransparency = 1, Size = U(1, 0, 1, 0) })
	local mass = neu("UIScale", gui, { Scale = 1 })
	hud.mass = mass
	local function skaliere()
		local g = workspace.CurrentCamera.ViewportSize
		mass.Scale = math.clamp(math.min(g.X / 1180, g.Y / 720), 0.48, 2)
		gui.Size = U(1 / mass.Scale, 0, 1 / mass.Scale, 0)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(skaliere)
	skaliere()
	baueHud()
	baueTouch()
	menue = neu("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = U(0.5, 0, 0.53, 0), Size = U(0, 1010, 0, 590), BackgroundColor3 = TIEF, BackgroundTransparency = 0.06, Visible = false, Active = true, ZIndex = 10 })
	ecke(menue, 16)
	local links = neu("Frame", menue, { BackgroundTransparency = 1, Position = U(0, 18, 0, 18), Size = U(0, 190, 1, -36) })
	spalte(links, 8)
	schrift(links, "HIMMELSWEIT", 24, { Font = Enum.Font.GothamBlack })
	for i, t in TITEL do
		reiter[t[1]] = knopf(links, t[2], FELD, { Size = U(1, 0, 0, 46), LayoutOrder = i }, function()
			zeige(t[1])
		end)
	end
	knopf(links, "Schließen", TIEF, { Size = U(1, 0, 0, 40), LayoutOrder = 20, TextColor3 = MATT }, function()
		M.oeffne(false)
	end)
	seite = neu("ScrollingFrame", menue, { BackgroundTransparency = 1, Position = U(0, 228, 0, 18), Size = U(1, -246, 1, -36), CanvasSize = U(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 8, ScrollingDirection = Enum.ScrollingDirection.Y })
	neu("UIPadding", seite, { PaddingRight = UDim.new(0, 14) })
	spalte(seite, 10)
	schirm.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return M
