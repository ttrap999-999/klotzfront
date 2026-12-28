-- Ganzes Spiel in der nachgebildeten Engine: beitreten, Menues, Auftrag, Flug mit Autopilot, Landung, Lohn, Schaden, Reparatur, Speichern
local E = require("./motor")
local proc = require("@lune/process")
local art = proc.args[1] or "flug"
if art == "einfach" then E.keineNetze = true end
if art == "touch" then local u = E.klassen.UserInputService u.TouchEnabled, u.KeyboardEnabled, u.MouseEnabled = true, false, false end
local n, schlecht = 0, 0
local function pruefe(ok, t) n += 1 if not ok then schlecht += 1 print("FEHLER: " .. t) end end
local D = E.dienste
E.ordner("src/Gemeinsam", D.ReplicatedStorage)
local so = E.ordner("src/Server", D.ServerScriptService)
local U = E.umgebung()
-- Gelaende: nur wenige Kacheln wirklich rechnen
local bau = U.require(so.WeltBau)
local echt, zahl = bau.kachel, 0
bau.kachel = function(x, z) zahl += 1 if zahl % 400 == 1 then return echt(x, z) end return true end
local function starte(pfad, s, u) E.task.spawn(function() E.lade(pfad, s, u) end) end
starte("src/Server/Start.server.luau", so.Start, U)
local spieler = E.beitritt()
local ps = E.klassen.DataModel -- nur damit Dienste stehen
local co = E.ordner("src/Client", spieler)
local CU = E.umgebung()
starte("src/Client/Start.client.luau", co.Start, CU)
local zu = E.ordner("src/Zuerst", D.ReplicatedFirst)
starte("src/Zuerst/Ladebild.client.luau", zu.Ladebild, E.umgebung())
local Welt = CU.require(D.ReplicatedStorage.Himmelsweit.Welt)
E.strahl = function(o, r)
	if r.Y < -100 then local h = Welt.boden(o.X, o.Z) if o.Y >= h and o.Y + r.Y <= h then return { Position = U.Vector3.new(o.X, h, o.Z), Normal = U.Vector3.yAxis } end end
	return nil
end
local function laufe(sek, dt, bis) local e = E.zeit + sek while E.zeit < e do E.schritt(dt or 1 / 30) if bis and bis() then return true end end return false end
local Flug, Kamera, Ober, Ansicht, Cockpit, Steuerung = CU.require(co.Flug), CU.require(co.Kamera), CU.require(co.Oberflaeche), CU.require(co.FlugzeugAnsicht), CU.require(co.Cockpit), CU.require(co.Steuerung)
local Daten, Flotte = U.require(so.Daten), U.require(so.Flotte)
local anfrage = D.ReplicatedStorage.Himmelsweit:FindFirstChild("Netz").Anfrage
local function frage(...) local a, r = table.pack(...), nil E.task.spawn(function() r = table.pack(anfrage:InvokeServer(table.unpack(a, 1, a.n))) end) laufe(30, 1 / 30, function() return r ~= nil end) return r and r[1], r and r[2] end

laufe(6)
local p = Daten.hole(spieler)
pruefe(p ~= nil and p.muenzen == 2500, "Spielstand geladen")
pruefe(Ober.profil ~= nil, "Client kennt den Spielstand")
pruefe(spieler.Character ~= nil, "Spielfigur da")
for _, s in { "Fliegen", "Auftraege", "Karte", "Flugzeuge", "Hangar", "Einstellungen", "Hilfe" } do E.task.spawn(Ober.oeffne, true, s) laufe(1.5) end
print("Menues geoeffnet, Flughaefen " .. #Welt.Flughaefen .. ", Netze " .. E.netze .. ", Dreiecke " .. E.dreiecke)

-- Betrug
pruefe(not frage("kaufen", "B748F"), "Kauf ohne Geld und Level abgelehnt")
pruefe(not frage("starten", "B738", "HIM", "bahn"), "fremdes Flugzeug abgelehnt")
pruefe(frage("geschenk", 1e9) == nil, "unbekannte Anfrage abgelehnt")
pruefe(not frage("starten", 0 / 0, {}, "x"), "Unsinn abgelehnt")

local muster = if art == "jet" then "B748F" elseif art == "atr" then "ATR72" elseif art == "airbus" then "A20N" else "C172"
if muster ~= "C172" then p.ep, p.muenzen = 1e5, 1e7 pruefe(frage("kaufen", muster), "Kauf " .. muster) end
local ok, warum = frage("starten", muster, "HIM", "bahn")
pruefe(ok, "Start: " .. tostring(warum))
E.task.spawn(Ober.oeffne, false)
pruefe(laufe(60, 1 / 30, function() local a = Flug.modell() and Ansicht.liste[Flug.modell()] return a and a.fertig end), "Flugzeug sichtbar aufgebaut")
laufe(3)
local f = Flotte.fluege[spieler]
pruefe(f ~= nil and Flug.modell() == f.modell, "Client steuert das Flugzeug")
pruefe((f.wurzel.Position.Y - Welt.boden(f.wurzel.Position.X, f.wurzel.Position.Z)) > 1, "steht auf dem Boden")
pruefe(f.vAlt.Magnitude < 1, "steht still")
local liste, w2 = frage("auftraege")
pruefe(liste and #liste >= 3, "Auftraege: " .. tostring(w2))
local nr = 1
for i, m in liste do if m.nach == "SON" and nr == 1 then nr = i end end
pruefe(frage("annehmen", nr), "Auftrag angenommen")
laufe(0.5)
pruefe(Flug.ziel and Flug.ziel.flughafen and Flug.ziel.flughafen.id == liste[nr].nach, "Ziel gesetzt")
print("Auftrag: " .. liste[nr].titel)
local vorher = p.muenzen
-- Start von Hand: Klappen, Vollgas, ziehen
Flug.schalte("klappen+", 1)
E.tasten.LeftShift = true
laufe(3)
E.tasten.LeftShift = nil
pruefe(Flug.stand.schub > 0.95, "Vollgas ueber Tastatur")
local d = Flug.daten()
pruefe(laufe(90, 1 / 30, function() return Flug.stand.ias > d.vr end), "Abhebetempo erreicht")
E.tasten.S = true
pruefe(laufe(25, 1 / 30, function() return Flug.stand.hoeheGrund > 25 end), "abgehoben: " .. Flug.stand.hoeheGrund)
E.tasten.S = nil
laufe(0.5)
Flug.schalte("fahrwerk", 1)
Flug.schalte("nav", 1)
Flug.schalte("klappen-", 1)
pruefe(Flug.stand.pilot.an and Flug.stand.pilot.fahrt, "Autopilot und Tempomat an")
for i = 1, 4 do laufe(4) Kamera.wechseln() end
laufe(4)
Kamera.setze(1)
if proc.args[2] then -- Oberflaechen als JSON ausgeben: lune run Tests/spiel.luau flug <Ordner>
	local fs, serde = require("@lune/fs"), require("@lune/serde")
	local function ud(u) return { u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset } end
	local function rgb(c) return { math.floor(c.R * 255), math.floor(c.G * 255), math.floor(c.B * 255) } end
	local function dump(p)
		local o = { k = p.ClassName, n = p.Name, c = {} }
		local g = p:IsA("GuiObject")
		if g then
			if not p.Visible then return nil end
			o.p, o.s, o.r, o.bg, o.bt, o.a, o.z, o.clip, o.as, o.o = ud(p.Position), ud(p.Size), p.Rotation, rgb(p.BackgroundColor3), p.BackgroundTransparency, { p.AnchorPoint.X, p.AnchorPoint.Y }, p.ZIndex, p.ClipsDescendants, p.AutomaticSize.Name, p.LayoutOrder
			if p:IsA("TextLabel") or p:IsA("TextButton") then o.t, o.ts, o.tc, o.ta, o.f, o.w = p.Text, p.TextSize, rgb(p.TextColor3), p.TextXAlignment.Name, tostring(p.Font), p.TextWrapped end
		elseif o.k == "UICorner" then o.cr = { p.CornerRadius.Scale, p.CornerRadius.Offset }
		elseif o.k == "UIStroke" then o.sc, o.sw = rgb(p.Color), p.Thickness
		elseif o.k == "UIListLayout" then o.pad, o.dir = p.Padding.Offset, p.FillDirection.Name
		elseif o.k == "UIPadding" then o.pp = { p.PaddingTop.Offset, p.PaddingRight.Offset, p.PaddingBottom.Offset, p.PaddingLeft.Offset }
		elseif o.k == "SurfaceGui" then o.cs = { p.CanvasSize.X, p.CanvasSize.Y } end
		for _, q in p:GetChildren() do local e = dump(q) if e then table.insert(o.c, e) end end
		return o
	end
	local alle = {}
	laufe(25)
	for _, q in D.Workspace:FindFirstChild("Cockpit"):GetDescendants() do if q.ClassName == "SurfaceGui" then table.insert(alle, dump(q)) end end
	Kamera.setze(2) laufe(1)
	table.insert(alle, dump(spieler.PlayerGui.Himmelsweit))
	for _, sn in { "Fliegen", "Auftraege", "Flugzeuge", "Hangar" } do E.task.spawn(Ober.oeffne, true, sn) laufe(2) table.insert(alle, dump(spieler.PlayerGui.Himmelsweit)) end
	E.task.spawn(Ober.oeffne, false)
	fs.writeFile(proc.args[2] .. "/gui.json", serde.encode("json", alle))
	proc.exit(0)
end
local t0 = E.zeit
local fertig = laufe(700, 1 / 15, function() return p.statistik.fluege > 0 or Flotte.fluege[spieler] ~= f end)
print(string.format("Flug: %d s, Landung: %s Punkte, %s, Sinkrate %.2f m/s, Schaden %s", E.zeit - t0, f.letzteLandung and f.letzteLandung.punkte or "-", f.letzteLandung and f.letzteLandung.text or "-", f.letzteLandung and f.letzteLandung.sinken or -1, tostring(f.zerstoert)))
pruefe(fertig and p.statistik.fluege == 1, "Auftrag erfuellt")
pruefe(p.muenzen > vorher, "Lohn: " .. p.muenzen - vorher)
pruefe(not frage("annehmen", nr), "alter Auftrag nicht nochmal")
print("Lohn " .. p.muenzen - vorher .. ", EP " .. p.ep .. ", Tank " .. math.floor(f.tank))

-- Alle Cockpitschalter in beide Richtungen
for name in Cockpit.NAMEN do Flug.schalte(name, 1) laufe(0.1) Flug.schalte(name, -1) laufe(0.1) Flug.schalte(name, 2) Flug.schalte(name, -2) end
for _ = 1, 4 do laufe(0.3) Kamera.wechseln() end
if not Flug.stand.parkbremse then Flug.schalte("park", 1) end
Flug.setzeSchub(0) laufe(3)
-- Schaden: gleichmaessig steigend, Truemmer weg nach 30 s
f.vAlt = U.Vector3.zero
Flotte.schade(f, "FluegelL", 30) laufe(0.5)
Flotte.schade(f, "FluegelL", 30) laufe(0.5)
local a = Ansicht.liste[f.modell]
pruefe(a and a.stufen.FluegelL == 2, "Fluegel sichtbar verbeult")
Flotte.schade(f, "Motor1", 80) laufe(1)
Flotte.schade(f, "FluegelL", 50) laufe(1)
local tr = D.Workspace:FindFirstChild("Truemmer")
pruefe(#tr:GetChildren() >= 1, "Fluegel abgebrochen")
pruefe(a.stufen.FluegelL == 3, "Fluegel am Flugzeug weg")
laufe(31, 1 / 10)
pruefe(#tr:GetChildren() == 0, "Truemmer nach 30 s weg")
-- Reparieren nur am Hangar
Flug.setzeSchub(0) laufe(2)
pruefe(not frage("reparieren", muster), "Reparatur fern vom Hangar abgelehnt")
local fh = Welt.flughafenBei(f.wurzel.Position.X, f.wurzel.Position.Z)
f.ort = Welt.hangar(fh)
f.wurzel.CFrame = U.CFrame.new(Welt.hangar(fh) + U.Vector3.new(0, 6, 0)) f.wurzel.AssemblyLinearVelocity = U.Vector3.zero
f.erzeugt = E.zeit
f.vAlt = U.Vector3.zero
local geld = p.muenzen
local r, rt = frage("reparieren", muster)
pruefe(r and p.muenzen < geld, "Reparatur: " .. tostring(rt))
laufe(2)
local f2 = Flotte.fluege[spieler]
pruefe(f2 and f2.schaden.FluegelL == 100 and f2.haupt.FluegelL, "Fluegel wieder dran")
print(tostring(rt)) print(select(2, frage("tanken", muster)))
-- Teleport wird erkannt
laufe(4)
f2.wurzel.CFrame += U.Vector3.new(20000, 500, 0)
laufe(2.2)
pruefe(f2.ungueltig, "Sprung erkannt")
-- Absturz
f2 = Flotte.fluege[spieler]
if f2 then Flotte.schade(f2, "Rumpf", 200) laufe(9) pruefe(Flotte.fluege[spieler] == nil, "Wrack geraeumt") pruefe(Flug.modell() == nil, "Client wieder zu Fuss") end
pruefe(not frage("starten", muster, "HIM", "bahn"), "Totalschaden startet nicht")
pruefe(frage("reparieren", muster), "Totalschaden im Hangar repariert")
-- Blitz, Regen, Grafikstufen
local z = D.ReplicatedStorage.Himmelsweit.Zustand
z:SetAttribute("Regen", 1) z:SetAttribute("Nebel", 0.5) z:SetAttribute("Gewitter", 1) z:SetAttribute("ZeitBasis", z:GetAttribute("ZeitBasis") - 700)
laufe(20)
for _, g in { "Niedrig", "Ultra", "Hoch" } do Ober.einst.grafik = g Ober.anwenden() laufe(3) end
E.schliessen_ = nil
E.task.spawn(E.schliessen) laufe(3)
local s = E.speicher["Himmelsweit_v1S_1"]
pruefe(s and s.daten.muenzen == p.muenzen and s.sperre == nil, "gespeichert und freigegeben")
-- Echte Modelle und ihre Bilder muessen geladen worden sein (ausser wenn Netze gesperrt sind)
if not E.keineNetze then
	for t in E.warnungen do pruefe(not t:find("nicht ladbar") and not t:find("nicht moeglich"), t) end
	pruefe((E.aufrufe.haut or 0) > 0 or art == "touch", --[[ Handy: Farbbild ohne PBR ]] "PBR-Oberflaechen benutzt")
end
for t, k in E.fehler do schlecht += 1 end
for t, k in E.unbekannt do print("pruefen x" .. k .. ": " .. t:sub(1, 160)) end
print("Aufrufe", E.aufrufe.WriteVoxels, E.aufrufe.FillBlock, "Netze", E.netze, "Dreiecke", E.dreiecke)
print(string.format("%d Pruefungen, %d Fehler", n, schlecht))
proc.exit(if schlecht > 0 then 1 else 0)
