--!strict
-- Zeichnet die Cockpit-Instrumente: Fluglage, Navigation, Triebwerke, Schaden, Autopilot und die Rundinstrumente der Cessna
local Gemeinsam = game:GetService("ReplicatedStorage"):WaitForChild("Himmelsweit")
local Konfig = require(Gemeinsam.Konfig)
local Flugzeuge = require(Gemeinsam.Flugzeuge)
local Schaden = require(Gemeinsam.Schaden)
local Welt = require(Gemeinsam.Welt)
local Autopilot = require(Gemeinsam.Autopilot)

local M = {}
local C = Color3.fromRGB
local WEISS, GRUEN, CYAN, MAGENTA, GELB, ROT, GRAU, SCHWARZ = C(240, 240, 240), C(60, 255, 110), C(70, 220, 255), C(255, 90, 255), C(255, 205, 40), C(255, 60, 45), C(120, 125, 130), C(6, 8, 10)
local FETT = Enum.Font.RobotoMono

local function kasten(e: Instance, x: number, y: number, b: number, h: number, farbe: Color3?, z: number?): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.Position, f.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(b, h)
	f.BackgroundColor3 = farbe or SCHWARZ
	f.BackgroundTransparency = if farbe then 0 else 1
	f.ZIndex = z or 1
	f.Parent = e
	return f
end
local function text(e: Instance, x: number, y: number, b: number, h: number, t: string, farbe: Color3?, z: number?, seite: Enum.TextXAlignment?): TextLabel
	local l = Instance.new("TextLabel")
	l.BorderSizePixel, l.BackgroundTransparency = 0, 1
	l.Position, l.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(b, h)
	l.Text, l.TextColor3, l.Font, l.TextSize = t, farbe or WEISS, FETT, h
	l.TextXAlignment = seite or Enum.TextXAlignment.Center
	l.ZIndex = z or 1
	l.Parent = e
	return l
end
local function rund(f: GuiObject, r: number?)
	local u = Instance.new("UICorner")
	u.CornerRadius = if r then UDim.new(0, r) else UDim.new(0.5, 0)
	u.Parent = f
end
local function rand(f: GuiObject, farbe: Color3, d: number)
	local s = Instance.new("UIStroke")
	s.Color, s.Thickness = farbe, d
	s.Parent = f
end
-- Nur aendern, wenn noetig: spart viel Zeichenarbeit
local function setze(o: any, k: string, w: any)
	if o[k] ~= w then
		o[k] = w
	end
end
-- drehbarer Traeger um die Mitte (x, y)
local function dreher(e: Instance, x: number, y: number, r: number, z: number?): Frame
	local f = kasten(e, x, y, 2 * r, 2 * r, nil, z)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	return f
end

-- ===== Fluglage (PFD) =====
local function pfd(g: Instance)
	local PX = 7 -- Bildpunkte je Grad
	local himmel = dreher(g, 256, 256, 700)
	local innen = kasten(himmel, 0, 0, 1400, 1400)
	kasten(innen, 0, -700, 1400, 1400, C(38, 120, 210))
	kasten(innen, 0, 700, 1400, 1400, C(120, 78, 38))
	kasten(innen, 0, 698, 1400, 4, WEISS, 2)
	for n = -40, 40, 5 do
		if n ~= 0 then
			local b = if n % 10 == 0 then 120 else 60
			kasten(innen, 700 - b / 2, 700 - n * PX - 1, b, 3, WEISS, 2)
			if n % 10 == 0 then
				text(innen, 700 + b / 2 + 4, 700 - n * PX - 10, 34, 20, tostring(math.abs(n)), WEISS, 2)
				text(innen, 700 - b / 2 - 38, 700 - n * PX - 10, 34, 20, tostring(math.abs(n)), WEISS, 2)
			end
		end
	end
	-- Bankskala
	local skala = dreher(g, 256, 256, 200, 3)
	for _, w in { -45, -30, -20, -10, 10, 20, 30, 45 } do
		local s = dreher(skala, 200, 200, 200, 3)
		s.Rotation = w
		kasten(s, 199, 28, 3, if w % 30 == 0 then 18 else 11, WEISS, 3)
	end
	local zeiger = dreher(g, 256, 256, 200, 4)
	local spitze = kasten(zeiger, 191, 36, 18, 18, GELB, 4)
	spitze.Rotation = 45
	-- Flugzeugsymbol
	kasten(g, 136, 253, 80, 7, GELB, 5)
	kasten(g, 296, 253, 80, 7, GELB, 5)
	kasten(g, 252, 252, 9, 9, GELB, 5)
	kasten(g, 209, 253, 7, 20, GELB, 5)
	kasten(g, 296, 253, 7, 20, GELB, 5)
	-- Flugleitanzeige
	local fdH, fdV = kasten(g, 196, 254, 120, 4, MAGENTA, 5), kasten(g, 254, 196, 4, 120, MAGENTA, 5)

	-- Baender
	local function band(x: number, b: number, schritt: number, px: number, seite: Enum.TextXAlignment): (Frame, (number) -> ())
		local f = kasten(g, x, 56, b, 400, C(28, 32, 36), 6)
		f.ClipsDescendants = true
		f.BackgroundTransparency = 0.15
		local z = {}
		for i = 1, 11 do
			z[i] = { text(f, if seite == Enum.TextXAlignment.Right then 0 else 16, 0, b - 18, 22, "", WEISS, 7, seite), kasten(f, if seite == Enum.TextXAlignment.Right then b - 12 else 0, 0, 12, 2, WEISS, 7) }
		end
		return f, function(w: number)
			local unten = math.floor(w / schritt) - 5
			for i, e in z do
				local n = (unten + i) * schritt
				local y = 200 - (n - w) * px
				setze(e[1], "Text", if n < 0 and seite == Enum.TextXAlignment.Right then "" else tostring(n))
				e[1].Position = UDim2.fromOffset(e[1].Position.X.Offset, y - 11)
				e[2].Position = UDim2.fromOffset(e[2].Position.X.Offset, y - 1)
			end
		end
	end
	local fBand, fahrt = band(0, 86, 10, 4, Enum.TextXAlignment.Right)
	local _, hoehe = band(400, 92, 100, 0.42, Enum.TextXAlignment.Left)
	local rotOben, rotUnten = kasten(fBand, 80, 0, 6, 10, ROT, 8), kasten(fBand, 80, 0, 6, 10, ROT, 8)
	local fZiel = kasten(fBand, 74, 0, 12, 8, MAGENTA, 9)
	local function fenster(x: number, b: number): TextLabel
		local k = kasten(g, x, 238, b, 36, SCHWARZ, 9)
		rand(k, GELB, 2)
		return text(k, 0, 4, b, 28, "", GRUEN, 10)
	end
	local fText, hText = fenster(0, 74), fenster(412, 100)
	-- Steigrate
	kasten(g, 494, 96, 18, 320, C(28, 32, 36), 6)
	local vsZeiger = kasten(g, 494, 255, 18, 3, GRUEN, 8)
	local vsText = text(g, 440, 60, 72, 18, "", GRUEN, 8, Enum.TextXAlignment.Right)
	-- Kursband
	local kurs = kasten(g, 90, 470, 306, 42, C(28, 32, 36), 6)
	kurs.ClipsDescendants = true
	local kz = {}
	for i = 1, 9 do
		kz[i] = { text(kurs, 0, 14, 60, 22, "", WEISS, 7), kasten(kurs, 0, 0, 2, 12, WEISS, 7) }
	end
	kasten(g, 241, 470, 4, 16, GELB, 8)
	-- Autopilotzeile
	local fma = kasten(g, 0, 0, 512, 52, SCHWARZ, 9)
	local z1, z2, z3, z4 = text(fma, 0, 4, 128, 22, "", GRUEN, 10), text(fma, 128, 4, 128, 22, "", GRUEN, 10), text(fma, 256, 4, 128, 22, "", GRUEN, 10), text(fma, 384, 4, 128, 22, "", CYAN, 10)
	local ziele = text(fma, 0, 29, 512, 19, "", CYAN, 10)
	-- Landehilfe
	local gs, loc = kasten(g, 384, 250, 12, 12, MAGENTA, 8), kasten(g, 250, 448, 12, 12, MAGENTA, 8)
	gs.Rotation, loc.Rotation = 45, 45
	local punkte = {}
	for _, o in { -80, -40, 40, 80 } do
		table.insert(punkte, kasten(g, 386, 252 + o, 6, 6, WEISS, 7))
		table.insert(punkte, kasten(g, 252 + o, 450, 6, 6, WEISS, 7))
	end
	local radar = text(g, 206, 410, 100, 26, "", GRUEN, 8)
	local warn = text(g, 156, 120, 200, 40, "", ROT, 12)

	return function(s: any)
		himmel.Rotation = -s.bank
		innen.Position = UDim2.fromOffset(0, math.clamp(s.nickGrad, -45, 45) * PX)
		zeiger.Rotation = -s.bank
		fahrt(math.max(s.ias, 0))
		hoehe(s.hoeheFt)
		setze(fText, "Text", string.format("%d", s.ias))
		setze(hText, "Text", string.format("%d", math.floor(s.hoeheFt / 10 + 0.5) * 10))
		local function fy(kt: number): number
			return math.clamp(200 - (kt - s.ias) * 4, 0, 400)
		end
		local yo, yu = fy(s.d.vne), fy(s.vsAkt)
		rotOben.Size, rotUnten.Position, rotUnten.Size = UDim2.fromOffset(6, yo), UDim2.fromOffset(80, yu), UDim2.fromOffset(6, 400 - yu)
		local p = s.pilot
		fZiel.Position = UDim2.fromOffset(74, fy(p.zFahrt) - 4)
		setze(fZiel, "Visible", p.fahrt)
		vsZeiger.Position = UDim2.fromOffset(494, 255 - math.clamp(s.vsFpm / 2500, -1, 1) * 155)
		setze(vsText, "Text", if math.abs(s.vsFpm) > 100 then string.format("%+d", math.floor(s.vsFpm / 100 + 0.5) * 100) else "")
		local kUnten = math.floor(s.kurs / 10) - 4
		for i, e in kz do
			local n = (kUnten + i) * 10
			local x = 153 + (n - s.kurs) * 4.6
			setze(e[1], "Text", string.format("%02d", (n / 10) % 36))
			e[1].Position, e[2].Position = UDim2.fromOffset(x - 30, 14), UDim2.fromOffset(x - 1, 0)
		end
		setze(z1, "Text", if p.fahrt then "FAHRT" else "")
		setze(z2, "Text", if p.anflug then (if p.phase == "" then "ANFLUG" else p.phase) elseif p.an and p.nav then "ROUTE" elseif p.an and p.kurs then "KURS" else "")
		setze(z3, "Text", if p.anflug then "GLEITPFAD" elseif p.an and (p.hoehe or p.nav) then "HÖHE" else "")
		setze(z4, "Text", if p.an then "AP 1" else "")
		setze(ziele, "Text", string.format("%03d kt   %03d°   %d ft", p.zFahrt, p.zKurs, p.zHoehe))
		local fd = p.an
		setze(fdH, "Visible", fd)
		setze(fdV, "Visible", fd)
		if fd then
			fdH.Position = UDim2.fromOffset(196, 254 - math.clamp((p.nickSoll - s.nickGrad) * 9, -90, 90))
			fdV.Position = UDim2.fromOffset(254 + math.clamp((p.bankSoll - s.bank) * 2.4, -90, 90), 196)
		end
		local ils = s.ils
		setze(gs, "Visible", ils ~= nil)
		setze(loc, "Visible", ils ~= nil)
		for _, q in punkte do
			setze(q, "Visible", ils ~= nil)
		end
		if ils then
			gs.Position = UDim2.fromOffset(384, 250 - math.clamp(-ils.gleit / 0.7, -1, 1) * 80)
			loc.Position = UDim2.fromOffset(250 - math.clamp(ils.quer / (math.max(ils.vor, 200) * 0.045), -1, 1) * 80, 448)
		end
		setze(radar, "Text", if s.hoeheGrund < 760 and s.hoeheGrund > 0.5 then tostring(math.floor(s.hoeheGrund / Konfig.FT / 10 + 0.5) * 10) else "")
		setze(warn, "Text", if s.abriss then "STALL" elseif s.zuTief then "PULL UP" else "")
	end
end

-- ===== Navigation =====
local function nd(g: Instance)
	kasten(g, 0, 0, 512, 512, SCHWARZ)
	local rose = dreher(g, 256, 270, 190, 2)
	for w = 0, 355, 5 do
		local s = dreher(rose, 190, 190, 190, 2)
		s.Rotation = w
		kasten(s, 189, 0, 2, if w % 10 == 0 then 16 else 9, WEISS, 2)
		if w % 30 == 0 then
			text(s, 170, 18, 40, 24, ({ [0] = "N", [90] = "O", [180] = "S", [270] = "W" })[w] or tostring(w / 10), if w % 90 == 0 then GELB else WEISS, 2)
		end
	end
	local ring = dreher(g, 256, 270, 95, 2)
	rund(ring)
	rand(ring, C(70, 75, 80), 1.5)
	local soll = dreher(rose, 190, 190, 190, 3)
	kasten(soll, 178, -6, 24, 10, MAGENTA, 3)
	local marken = {}
	for _, f in Welt.Flughaefen do
		local m = kasten(g, 0, 0, 14, 14, nil, 4)
		rund(m)
		rand(m, CYAN, 2)
		marken[f.id] = { m, text(m, 18, -4, 90, 20, f.id, CYAN, 4, Enum.TextXAlignment.Left), f }
	end
	local einsatz = kasten(g, 0, 0, 16, 16, MAGENTA, 4)
	einsatz.Rotation = 45
	local linie = kasten(g, 0, 0, 3, 100, MAGENTA, 3)
	linie.AnchorPoint = Vector2.new(0.5, 0.5)
	local bahn = kasten(g, 0, 0, 5, 30, WEISS, 4)
	bahn.AnchorPoint = Vector2.new(0.5, 0.5)
	kasten(g, 253, 252, 6, 38, GELB, 6)
	kasten(g, 236, 266, 40, 6, GELB, 6)
	kasten(g, 246, 284, 20, 5, GELB, 6)
	local kopf = text(g, 206, 34, 100, 34, "", GRUEN, 6)
	rand(kopf, WEISS, 2)
	local links, rechts = text(g, 10, 8, 250, 22, "", GRUEN, 6, Enum.TextXAlignment.Left), text(g, 262, 8, 242, 22, "", WEISS, 6, Enum.TextXAlignment.Right)
	local rechts2, mass = text(g, 262, 32, 242, 22, "", GRUEN, 6, Enum.TextXAlignment.Right), text(g, 10, 484, 200, 20, "", GRAU, 6, Enum.TextXAlignment.Left)

	return function(s: any)
		rose.Rotation = -s.kurs
		soll.Rotation = s.pilot.zKurs
		setze(soll, "Visible", s.pilot.kurs or s.pilot.nav or s.pilot.anflug)
		local ziel = s.zielPunkt
		-- Massstab: das Ziel soll moeglichst auf den Schirm passen
		local weit = if ziel then math.clamp((Vector2.new(ziel.X, ziel.Z) - Vector2.new(s.ort.X, s.ort.Z)).Magnitude, 3000, 40000) else 12000
		local bereich = if weit < 5000 then 6000 elseif weit < 11000 then 12000 elseif weit < 23000 then 24000 else 48000
		local k = 190 / bereich
		local w = math.rad(s.kurs)
		local function lage(x: number, z: number): (number, number)
			local dx, dz = (x - s.ort.X) * k, (z - s.ort.Z) * k
			return 256 + dx * math.cos(w) + dz * math.sin(w), 270 - dx * math.sin(w) + dz * math.cos(w)
		end
		for _, m in marken do
			local x, y = lage(m[3].x, m[3].z)
			m[1].Position = UDim2.fromOffset(x - 7, y - 7)
			setze(m[1], "Visible", x > 5 and x < 500 and y > 60 and y < 500)
		end
		setze(einsatz, "Visible", s.einsatz ~= nil)
		if s.einsatz then
			local x, y = lage(s.einsatz.X, s.einsatz.Z)
			einsatz.Position = UDim2.fromOffset(math.clamp(x, 10, 500) - 8, math.clamp(y, 64, 500) - 8)
		end
		setze(linie, "Visible", ziel ~= nil)
		if ziel then
			local x, y = lage(ziel.X, ziel.Z)
			local d = Vector2.new(x - 256, y - 270)
			local l = math.min(d.Magnitude, 188)
			local r = if d.Magnitude > 1 then d.Unit else Vector2.yAxis
			linie.Size = UDim2.fromOffset(3, l)
			linie.Position = UDim2.fromOffset(256 + r.X * l / 2, 270 + r.Y * l / 2)
			linie.Rotation = math.deg(math.atan2(r.X, -r.Y))
			setze(rechts, "Text", s.zielName)
			setze(rechts2, "Text", string.format("%.1f km", weit / Konfig.STUD / 1000))
		else
			setze(rechts, "Text", "KEIN ZIEL")
			setze(rechts2, "Text", "")
		end
		local fh = s.zielFlughafen
		setze(bahn, "Visible", fh ~= nil)
		if fh then
			local x, y = lage(fh.x, fh.z)
			bahn.Position = UDim2.fromOffset(x, y)
			bahn.Size = UDim2.fromOffset(5, math.max(Welt.BAHN_LAENGE * k, 10))
			bahn.Rotation = fh.kurs - s.kurs
		end
		setze(kopf, "Text", string.format("%03d", s.kurs))
		setze(links, "Text", string.format("GS %d  WIND %03d/%d", s.grundKt, s.windVon, s.windKt))
		setze(mass, "Text", string.format("Bereich %d km", bereich / 3000))
	end
end

-- ===== Triebwerke und Warnungen =====
local function ecam(g: Instance, d: Flugzeuge.Daten)
	kasten(g, 0, 0, 512, 552, SCHWARZ)
	local n = #d.motoren
	local uhr = {}
	local b = 500 / n
	for i = 1, n do
		local x, r = (i - 0.5) * b + 6, math.min(b * 0.42, 88)
		local kreis = dreher(g, x, 120, r, 2)
		rund(kreis)
		rand(kreis, GRAU, 3)
		for w = 0, 10 do
			local s = dreher(g, x, 120, r, 2)
			s.Rotation = -130 + w * 22
			kasten(s, r - 1, 0, 3, 10, if w == 10 then ROT else WEISS, 2)
		end
		local nadel = dreher(g, x, 120, r, 3)
		kasten(nadel, r - 2, 6, 5, r - 6, GRUEN, 3)
		local t = text(g, x - 50, 130 + r * 0.25, 100, 28, "", GRUEN, 4)
		text(g, x - 50, 120 + r + 6, 100, 18, (if d.propeller then "NP " else "N1 ") .. i .. " %", CYAN, 4)
		uhr[i] = { nadel, t }
	end
	local tank = text(g, 14, 256, 300, 24, "", GRUEN, 3, Enum.TextXAlignment.Left)
	local klappen = text(g, 260, 256, 240, 24, "", GRUEN, 3, Enum.TextXAlignment.Right)
	local balken = kasten(g, 270, 286, 228, 8, C(50, 54, 58), 3)
	local kb = kasten(balken, 0, 0, 10, 8, GRUEN, 4)
	kasten(g, 10, 306, 492, 2, GRAU, 3)
	local zeilen = {}
	for i = 1, 8 do
		zeilen[i] = text(g, 14, 286 + i * 29, 490, 23, "", GRUEN, 3, Enum.TextXAlignment.Left)
	end
	return function(s: any)
		for i, u in uhr do
			local w = s.n1[i] or 0
			u[1].Rotation = -130 + math.clamp(w, 0, 1.05) * 220
			local schlecht = (s.schaden["Motor" .. i] or 100) < 50
			setze(u[2], "Text", string.format("%.1f", w * 100))
			setze(u[2], "TextColor3", if schlecht then GELB else GRUEN)
		end
		setze(tank, "Text", string.format("KRAFTSTOFF %d %%", s.tank))
		setze(tank, "TextColor3", if s.tank < 15 then GELB else GRUEN)
		setze(klappen, "Text", string.format("KLAPPEN %d", s.klappen * 40))
		kb.Size = UDim2.fromOffset(228 * s.klappen, 8)
		for i, z in zeilen do
			local e = s.meldungen[i]
			setze(z, "Text", if e then e[1] else "")
			if e then
				setze(z, "TextColor3", if e[2] == 3 then ROT elseif e[2] == 2 then GELB else GRUEN)
			end
		end
	end
end

-- ===== Systemseite: Schadensbild des Flugzeugs =====
local function system(g: Instance, d: Flugzeuge.Daten)
	kasten(g, 0, 0, 512, 450, SCHWARZ)
	text(g, 0, 8, 512, 24, "ZUSTAND  " .. string.upper(d.name), WEISS, 2)
	local t = {}
	t.Rumpf = kasten(g, 236, 60, 40, 300, GRUEN, 2)
	rund(t.Rumpf)
	t.FluegelL, t.FluegelR = kasten(g, 50, 190, 180, 34, GRUEN, 2), kasten(g, 282, 190, 180, 34, GRUEN, 2)
	t.FluegelL.Rotation, t.FluegelR.Rotation = -12, 12
	t.Leitwerk = kasten(g, 186, 330, 140, 22, GRUEN, 2)
	t.Fahrwerk = kasten(g, 240, 250, 32, 32, GRUEN, 4)
	rund(t.Fahrwerk)
	for i, m in d.motoren do
		t["Motor" .. i] = kasten(g, 256 + math.clamp(m.x / (d.spannweite / 2), -1, 1) * 200 - 14, if math.abs(m.x) < 0.5 then 40 else 160, 28, 40, GRUEN, 3)
		rund(t["Motor" .. i], 6)
	end
	for _, f in t do
		rand(f, SCHWARZ, 2)
	end
	local unten = text(g, 10, 384, 492, 22, "", WEISS, 2)
	local unten2 = text(g, 10, 412, 492, 22, "", CYAN, 2)
	return function(s: any)
		for name, f in t do
			local st = Schaden.stufe(s.schaden[name] or 100)
			setze(f, "BackgroundColor3", if st == 0 then GRUEN elseif st == 1 then C(180, 230, 60) elseif st == 2 then GELB else ROT)
		end
		setze(unten, "Text", string.format("GEWICHT %.1f t   LAST %.1f g   TRIMM %+d", (d.masse + s.zuladung) / 1000, s.g, s.trimmung * 100))
		setze(unten2, "Text", s.uhr .. "   " .. s.lageText)
	end
end

local function fcu(g: Instance)
	kasten(g, 0, 0, 1040, 48, C(14, 14, 12))
	local BERN = C(255, 176, 60)
	local f = {}
	for i, n in { "SPD", "HDG", "ALT", "V/S" } do
		text(g, (i - 1) * 273 + 6, 2, 110, 14, n, C(170, 170, 160), 2, Enum.TextXAlignment.Left)
		f[i] = text(g, (i - 1) * 273 + 6, 14, 200, 32, "", BERN, 2, Enum.TextXAlignment.Left)
	end
	return function(s: any)
		local p = s.pilot
		setze(f[1], "Text", string.format("%03d%s", p.zFahrt, if p.fahrt then " •" else ""))
		setze(f[2], "Text", string.format("%03d%s", p.zKurs % 360, if p.kurs or p.nav then " •" else ""))
		setze(f[3], "Text", string.format("%05d%s", p.zHoehe, if p.hoehe or p.nav then " •" else ""))
		setze(f[4], "Text", string.format("%+05d", math.floor(s.vsFpm / 100 + 0.5) * 100))
	end
end

-- ===== Rundinstrumente =====
local function rundUhr(g: Instance, x: number, y: number, r: number, titel: string): Frame
	local k = dreher(g, x, y, r, 1)
	k.BackgroundTransparency, k.BackgroundColor3 = 0, C(12, 12, 13)
	rund(k)
	rand(k, C(70, 70, 74), 4)
	text(g, x - r, y + r * 0.36, 2 * r, r * 0.17, titel, C(200, 200, 200), 3)
	return k
end
local function skala(g: Instance, x: number, y: number, r: number, von: number, bis: number, schritt: number, w0: number, w1: number, teiler: number, farben: any?)
	for v = von, bis, schritt / 2 do
		local w = w0 + (v - von) / (bis - von) * (w1 - w0)
		local s = dreher(g, x, y, r, 2)
		s.Rotation = w
		local lang = (v - von) % schritt < 0.01
		kasten(s, r - 1, 4, 3, r * (if lang then 0.15 else 0.08), WEISS, 2)
		if lang then
			local a = math.rad(w)
			text(g, x + math.sin(a) * r * 0.68 - 25, y - math.cos(a) * r * 0.68 - r * 0.1, 50, r * 0.2, tostring(math.floor(v / teiler + 0.5)), WEISS, 2)
		end
	end
	for _, f in farben or {} do
		for v = f[1], f[2], (bis - von) / 90 do
			local s = dreher(g, x, y, r, 2)
			s.Rotation = w0 + (v - von) / (bis - von) * (w1 - w0)
			kasten(s, r - 4, 0, 9, 6, f[3], 2)
		end
	end
end
local function nadel(g: Instance, x: number, y: number, r: number, lang: number, dick: number, farbe: Color3?): Frame
	local n = dreher(g, x, y, r, 4)
	kasten(n, r - dick / 2, r - lang, dick, lang + r * 0.15, farbe or WEISS, 4)
	local m = dreher(g, x, y, r * 0.07, 5)
	m.BackgroundTransparency, m.BackgroundColor3 = 0, C(50, 50, 52)
	rund(m)
	return n
end

local function uhren(g: Instance, d: Flugzeuge.Daten)
	kasten(g, 0, 0, 768, 512, C(24, 24, 25))
	local r = 116
	local X, Y = { 128, 384, 640 }, { 130, 384 }
	rundUhr(g, X[1], Y[1], r, "KNOTEN")
	skala(g, X[1], Y[1], r, 0, 200, 40, 0, 330, 1, { { d.vs, 129, GRUEN }, { 129, d.vne, GELB }, { d.vne, d.vne + 2, ROT } })
	local fahrt = nadel(g, X[1], Y[1], r, r * 0.78, 6)
	-- Kuenstlicher Horizont in eigener Gruppe, damit er rund abgeschnitten wird
	local gr = Instance.new("CanvasGroup")
	gr.Position, gr.Size = UDim2.fromOffset(X[2] - r, Y[1] - r), UDim2.fromOffset(2 * r, 2 * r)
	gr.BorderSizePixel, gr.BackgroundColor3 = 0, SCHWARZ
	gr.Parent = g
	rund(gr)
	local hor = dreher(gr, r, r, 260)
	local innen = kasten(hor, 0, 0, 520, 520)
	kasten(innen, 0, -260, 520, 520, C(60, 140, 215))
	kasten(innen, 0, 260, 520, 520, C(105, 70, 40))
	kasten(innen, 0, 258, 520, 4, WEISS, 2)
	for n = -20, 20, 10 do
		if n ~= 0 then
			kasten(innen, 230, 260 - n * 3.6, 60, 2, WEISS, 2)
		end
	end
	kasten(gr, r - 60, r - 2, 42, 5, C(255, 140, 20), 3)
	kasten(gr, r + 18, r - 2, 42, 5, C(255, 140, 20), 3)
	kasten(gr, r - 3, r - 3, 7, 7, C(255, 140, 20), 3)
	rundUhr(g, X[3], Y[1], r, "FUSS")
	skala(g, X[3], Y[1], r, 0, 900, 100, 0, 324, 100)
	local h1, h2 = nadel(g, X[3], Y[1], r, r * 0.45, 11), nadel(g, X[3], Y[1], r, r * 0.8, 5)
	rundUhr(g, X[1], Y[2], r, "2 MIN")
	local kurve = dreher(g, X[1], Y[2], r, 4)
	kasten(kurve, r * 0.25, r - 4, r * 1.5, 8, WEISS, 4)
	kasten(kurve, r - 4, r * 0.75, 8, r * 0.3, WEISS, 4)
	for _, w in { -112, -90, 90, 112 } do
		local s = dreher(g, X[1], Y[2], r, 2)
		s.Rotation = w
		kasten(s, r - 2, 4, 4, 20, WEISS, 2)
	end
	local rohr = kasten(g, X[1] - 46, Y[2] + r * 0.6, 92, 20, C(190, 200, 160), 3)
	rund(rohr)
	local kugel = kasten(rohr, 36, 1, 18, 18, SCHWARZ, 4)
	rund(kugel)
	rundUhr(g, X[2], Y[2], r, "")
	local rose = dreher(g, X[2], Y[2], r, 2)
	for w = 0, 350, 10 do
		local s = dreher(rose, r, r, r, 2)
		s.Rotation = w
		kasten(s, r - 1, 4, 3, if w % 30 == 0 then 14 else 8, WEISS, 2)
		if w % 30 == 0 then
			text(s, r - 20, 20, 40, 22, ({ [0] = "N", [90] = "O", [180] = "S", [270] = "W" })[w] or tostring(w / 10), WEISS, 2)
		end
	end
	local soll = dreher(rose, r, r, r, 3)
	kasten(soll, r - 7, 0, 14, 10, C(255, 120, 20), 3)
	kasten(g, X[2] - 2, Y[2] - 50, 5, 100, C(255, 140, 20), 4)
	kasten(g, X[2] - 34, Y[2] - 8, 70, 6, C(255, 140, 20), 4)
	rundUhr(g, X[3], Y[2], r, "FT/MIN")
	for i = -2, 2 do
		local s = dreher(g, X[3], Y[2], r, 2)
		s.Rotation = -90 + i * 80
		kasten(s, r - 1, 4, 3, 16, WEISS, 2)
		local a = math.rad(-90 + i * 80)
		text(g, X[3] + math.sin(a) * r * 0.66 - 20, Y[2] - math.cos(a) * r * 0.66 - 11, 40, 22, tostring(math.abs(i) * 10), WEISS, 2)
	end
	local vs = nadel(g, X[3], Y[2], r, r * 0.75, 5)
	return function(s: any)
		fahrt.Rotation = math.clamp(s.ias, 0, 205) / 200 * 330
		hor.Rotation = -s.bank
		innen.Position = UDim2.fromOffset(0, math.clamp(s.nickGrad, -30, 30) * 3.6)
		h1.Rotation = (s.hoeheFt / 10000 * 360) % 360
		h2.Rotation = (s.hoeheFt / 1000 * 360) % 360
		kurve.Rotation = math.clamp(s.dreh / 3 * 22, -45, 45)
		kugel.Position = UDim2.fromOffset(36 - math.clamp(s.beta * 4, -34, 34), 1)
		rose.Rotation = -s.kurs
		soll.Rotation = s.pilot.zKurs
		vs.Rotation = -90 + math.clamp(s.vsFpm / 2000, -1, 1) * 160
	end
end

local function motorUhren(g: Instance)
	kasten(g, 0, 0, 476, 512, C(24, 24, 25))
	rundUhr(g, 150, 150, 124, "U/MIN x100")
	skala(g, 150, 150, 124, 0, 3500, 500, -130, 130, 100, { { 2100, 2700, GRUEN }, { 2700, 2760, ROT } })
	local n = nadel(g, 150, 150, 124, 98, 6)
	local function klein(x: number, y: number, titel: string, farben: any): Frame
		rundUhr(g, x, y, 68, titel)
		skala(g, x, y, 68, 0, 100, 50, -60, 60, 1, farben)
		return nadel(g, x, y, 68, 52, 4)
	end
	local tank = klein(390, 90, "TANK", { { 0, 15, ROT } })
	local motor = klein(390, 250, "MOTOR", { { 0, 25, ROT }, { 60, 100, GRUEN } })
	local z = {}
	for i = 1, 6 do
		z[i] = text(g, 12, 292 + i * 32, 452, 24, "", GRUEN, 3, Enum.TextXAlignment.Left)
	end
	return function(s: any)
		n.Rotation = -130 + math.clamp((s.n1[1] or 0) * 2700, 0, 3500) / 3500 * 260
		tank.Rotation = -60 + s.tank / 100 * 120
		motor.Rotation = -60 + (s.schaden.Motor1 or 100) / 100 * 120
		for i, l in z do
			local e = s.meldungen[i]
			setze(l, "Text", if e then e[1] else "")
			if e then
				setze(l, "TextColor3", if e[2] == 3 then ROT elseif e[2] == 2 then GELB else GRUEN)
			end
		end
	end
end

local ARTEN: { [string]: any } = {
	pfd = { 512, 512, pfd }, pfd2 = { 512, 512, pfd }, nd = { 512, 512, nd }, nd2 = { 512, 512, nd }, navi = { 512, 512, nd },
	ecam = { 512, 552, ecam }, ecam2 = { 512, 450, system }, fcu = { 1040, 48, fcu }, uhren = { 768, 512, uhren }, motor = { 476, 512, motorUhren },
}

-- Legt den Inhalt eines Bildschirms an und liefert die Aktualisierung
function M.schirm(name: string, teil: BasePart, d: Flugzeuge.Daten): (any) -> ()
	local a = ARTEN[name]
	local g = Instance.new("SurfaceGui")
	g.Name = name
	g.Face = Enum.NormalId.Back
	g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	g.CanvasSize = Vector2.new(a[1], a[2])
	g.LightInfluence = if d.glas then 0 else 0.35
	g.Brightness = if d.glas then 1.6 else 1.1
	g.ClipsDescendants = true
	g.Parent = teil
	return a[3](g, d)
end

-- Meldungen fuer die Warnliste: {Text, Stufe}
function M.meldungen(s: any): { { any } }
	local l = {}
	local function m(t: string, st: number)
		table.insert(l, { t, st })
	end
	local d = s.d
	if s.abriss then
		m("STRÖMUNGSABRISS: NASE RUNTER", 3)
	end
	if s.ias > d.vne then
		m("ZU SCHNELL", 3)
	end
	for i in d.motoren do
		local w = s.schaden["Motor" .. i] or 100
		if w <= 0 then
			m("TRIEBWERK " .. i .. " FEHLT", 3)
		elseif w < 25 then
			m("TRIEBWERK " .. i .. " BRENNT", 3)
		elseif w < 60 then
			m("TRIEBWERK " .. i .. " BESCHÄDIGT", 2)
		end
	end
	for _, e in { { "FluegelL", "LINKER FLÜGEL" }, { "FluegelR", "RECHTER FLÜGEL" }, { "Leitwerk", "LEITWERK" }, { "Fahrwerk", "FAHRWERK" }, { "Rumpf", "RUMPF" } } do
		local st = Schaden.stufe(s.schaden[e[1]] or 100)
		if st == 3 then
			m(e[2] .. " AB", 3)
		elseif st == 2 then
			m(e[2] .. " VERBEULT", 2)
		end
	end
	if s.tank < 5 then
		m("KRAFTSTOFF FAST LEER", 3)
	elseif s.tank < 15 then
		m("KRAFTSTOFF NIEDRIG", 2)
	end
	if not s.boden and s.hoeheGrund < 250 and s.fahrwerk < 0.9 and s.vsFpm < -200 then
		m("FAHRWERK AUSFAHREN", 3)
	end
	if s.boden and s.parkbremse and s.schub > 0.4 then
		m("PARKBREMSE LÖSEN", 2)
	end
	if not s.an then
		m("TRIEBWERK AUS", 2)
	end
	if #l == 0 then
		m("ALLES NORMAL", 1)
	end
	if s.parkbremse then
		m("PARKBREMSE", 1)
	end
	if s.stoer > 0.1 then
		m("BREMSKLAPPEN", 1)
	end
	if s.umkehr then
		m("SCHUBUMKEHR", 1)
	end
	if s.fahrwerk > 0.95 and not d.form.fest then
		m("FAHRWERK DRAUSSEN", 1)
	end
	return l
end

M.winkel = Autopilot.winkel
return M
