-- Gelaende, Flughaefen, Schaden, Auftraege
local L = require("./lader")
local process, serde, fs = require("@lune/process"), require("@lune/serde"), require("@lune/fs")
local W, S, K = L.lade("Welt"), L.lade("Schaden"), L.lade("Konfig")
local fehler, n = 0, 0
local function p(ok, t) n += 1 if not ok then fehler += 1 print("  FEHLER: " .. t) end end
for _, f in W.Flughaefen do
	for lx = -300, 1300, 100 do for lz = -2900, 2900, 100 do
		local q = W.rahmen(f) * L.umg.Vector3.new(lx, 0, lz)
		p(math.abs(W.hoehe(q.X, q.Z) - f.hoehe) < 0.01, f.id .. " nicht eben")
		local a, b = W.lokal(f, q.X, q.Z) p(math.abs(a - lx) < 0.01 and math.abs(b - lz) < 0.01, "lokal") end end
	-- Hindernisfreiheit im Anflug (2,2 Grad)
	for _, ende in { 1, 2 } do
		local b = W.bahn(f, ende)
		local s, c = math.sin(math.rad(b.kurs)), -math.cos(math.rad(b.kurs))
		for weg = 0, 22000, 200 do for quer = -400, 400, 200 do
			local x, z = b.x * 3 - s * weg - c * quer, b.z * 3 - c * weg + s * quer
			local h = W.hoehe(x, z)
			p(h < f.hoehe + 12 + math.max(weg - 600, 0) * math.tan(math.rad(2.2)), string.format("%s Bahn %s Hindernis %.0f bei %d", f.id, W.bahnName(f, ende), h, weg))
		end end
		local l = W.startlage(f, 0, ende)
		p(math.abs((l.LookVector.X * s + l.LookVector.Z * c) - 1) < 1e-3, "Startrichtung")
		p(({ L.lade("Autopilot").anflugdaten(l.Position / 3, b) })[1] < 0, "Start hinter der Schwelle")
	end
end
local hMax, land = 0, 0
for x = -16000, 26000, 100 do for z = -29000, 15000, 100 do local h = W.hoehe(x, z) hMax = math.max(hMax, h) if h > 0 then land += 1 end end end
print(string.format("Hoechster Berg %.0f Studs (%.0f m), Land %.1f km2 Studs-Masstab, %d Gebaeude", hMax, hMax / 3, land * 1e4 / 9e6, #W.gebaeude()))
p(hMax > 500, "keine Berge")
-- Schaden
p(S.aufprall("Rumpf", 1, 3, 1000, 1) < 1, "Antippen schadet") p(S.aufprall("Rumpf", 40, 0, 56000, 1) >= 100, "Vollaufprall zu schwach")
p(S.aufprall("FluegelL", 15, 5, 1000, 1) > S.aufprall("FluegelL", 8, 5, 1000, 1), "Geschwindigkeit") p(S.aufprall("Rumpf", 10, 0, 235000, 1) > S.aufprall("Rumpf", 10, 0, 1000, 1), "Masse")
p(S.aufsetzen(2, 56000) == 0 and S.aufsetzen(9, 56000) > 100, "Aufsetzen") p(S.stufe(100) == 0 and S.stufe(70) == 1 and S.stufe(30) == 2 and S.stufe(0) == 3, "Stufen")
p(S.landung(0.6, 1, 300, 0, 0) == 100 and S.landung(5, 20, 900, 12, 30) < 30, "Landebewertung")
print(n .. " Pruefungen, " .. fehler .. " Fehler")
if process.args[1] then
	local z = {} for j = -29000, 15000, 110 do for i = -16000, 26000, 110 do table.insert(z, math.floor(W.hoehe(i, j))) end end
	fs.writeFile(process.args[1], serde.encode("json", z))
end
if fehler > 0 then process.exit(1) end
