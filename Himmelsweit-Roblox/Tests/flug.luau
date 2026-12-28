-- Fliegt mit jedem Muster einen kompletten Flug: Start, Steigen, Route, automatische Landung; dazu Schaeden und Stroemungsabriss
local L = require("./lader")
local F, M, A, K = L.lade("Flugzeuge"), L.lade("Flugmodell"), L.lade("Autopilot"), L.lade("Konfig")
local Vector3, CFrame = L.umg.Vector3, L.umg.CFrame
local fehler, anzahl = 0, 0
local function pruefe(ok, text)
	anzahl += 1
	if not ok then fehler += 1 print("  FEHLER: " .. text) end
end
local boden = function() return 10, Vector3.yAxis end
local function sim(d, z, dauer, dt, wind, tu)
	local t = 0
	while t < dauer do
		local e = tu(t, z)
		if not e then break end
		z.pos, z.rot = M.schritt(d, z, e, wind, boden, dt)
		if z.pos.X ~= z.pos.X then error("NaN") end
		if z.pos.Y < 10 - 5 then return t, true end
		t += dt
	end
	return t, false
end
local nur = require("@lune/process").args[1]
for _, d in F.Liste do
	if nur and nur ~= d.id then continue end
	print("== " .. d.name)
	local st = F.standhoehe(d)
	for _, dt in { 1 / 60, 1 / 30 } do
		local wind = Vector3.new(4, 0, 2)
		local z = M.neu(d, Vector3.new(0, 10 + st, 0), CFrame.new())
		z.zuladung = d.zuladung
		local e, p = M.eingabe(), A.neu()
		e.klappen = if d.masse > 5000 then 0.4 else 0.2
		e.schub = 1
		p.zFahrt = d.reise p.zHoehe = 1900
		p.ziel = { x = 24000 / 3, z = -20000 / 3, h = 10, kurs = 60, laenge = 1300 }
		local ab, maxBank, maxG, auf, imax = nil, 0, 1, nil, 0
		local letzte = ""
		local dauer, tief = sim(d, z, 900, dt, wind, function(t)
			local nick, bank = A.lage(z.rot)
			maxBank = math.max(maxBank, math.abs(bank)) if not auf and not z.info.boden then maxG = math.max(maxG, z.info.g) end
			if not p.an and not auf then
				local s = if z.info.ias > d.vr then 0.75 else 0
				if ab then s = 0.0 p.nickSoll = math.min(p.nickSoll, 9) end
				e.nick, e.roll, e.gier = A.steuerhilfe(d, z, p, s, 0, if z.info.boden then math.clamp(-z.pos.X * 0.03 - select(3, A.lage(z.rot)) * 0 + A.winkel(-select(3, A.lage(z.rot))) * 0.08, -1, 1) else 0, dt)
				if not ab and not z.info.boden and z.info.hoeheGrund > 2 then ab = -z.pos.Z end
				if z.info.hoeheGrund > 60 then p.an, p.nav, p.fahrt = true, true, true p.iSchub = 1 e.fahrwerk = false e.klappen = 0 end
			end
			A.schritt(d, z, p, e, dt)
			if ab and z.info.boden and not auf then auf = { sink = z.info.sinken, ias = z.info.ias, quer = select(2, A.anflugdaten(z.pos, p.ziel)), vor = -A.anflugdaten(z.pos, p.ziel) } end
			if p.phase == "GELANDET" then return nil end
			if ab and z.info.ias < d.vs * 0.9 and not auf and not z.info.boden then letzte = "zu langsam" end
			return e
		end)
		local vor, quer = A.anflugdaten(z.pos, p.ziel)
		print(string.format("  dt 1/%d: abgehoben nach %s m, Dauer %.0f s, Bank max %.0f, g max %.2f, Aufsetzen %.2f m/s bei %.0f kt, %.0f m hinter Schwelle, quer %.1f; Halt bei %.0f m, quer %.1f %s",
			1 / dt, ab and string.format("%.0f", ab) or "-", dauer, maxBank, maxG, auf and auf.sink or -1, auf and auf.ias or 0, auf and auf.vor or 0, auf and auf.quer or 0, -vor, quer, p.phase .. letzte))
		pruefe(ab and ab < 1350, "hebt nicht auf der Bahn ab")
		pruefe(p.phase == "GELANDET" and not tief, "automatische Landung nicht beendet")
		pruefe(auf and auf.sink < 2.2, "Aufsetzen zu hart")
		pruefe(auf and math.abs(auf.quer) < 9 and auf.vor > -20 and auf.vor < 650, "Aufsetzpunkt")
		pruefe(-vor < 1600 and math.abs(quer) < 14, "bleibt nicht auf der Bahn")
		pruefe(maxBank < 40 and maxG < 2, "Flug zu unruhig")
	end
	local function luftstart()
		local z = M.neu(d, Vector3.new(0, 800, 0), CFrame.new())
		z.v = Vector3.new(0, 0, -d.reise * K.KT) z.fahrwerk = if d.form.fest then 1 else 0
		for i in z.n1 do z.n1[i] = 0.7 end
		local e = M.eingabe() e.schub = 0.6 e.fahrwerk = false
		return z, e
	end
	-- Rudersinn
	for _, r in { { "nick", 1 }, { "roll", 2 }, { "gier", 3 } } do
		local z, e = luftstart()
		sim(d, z, 1, 1 / 60, Vector3.zero, function(t) e[r[1]] = 0.3 return e end)
		local n, b, k = A.lage(z.rot)
		local w = ({ n, b, A.winkel(k) })[r[2]]
		pruefe(w > 0.2, "Rudersinn " .. r[1] .. " " .. w)
	end
	-- Abriss: ohne Schub, voll gezogen, ohne Hilfe
	local z, e = luftstart()
	local abriss = false
	e.schub = 0
	sim(d, z, 60, 1 / 60, Vector3.zero, function(t) e.nick = math.min(t / 20, 1) abriss = abriss or z.info.abriss if z.pos.Y < 50 then return nil end return e end)
	pruefe(abriss, "kein Stroemungsabriss")
	-- fehlender linker Fluegel: rollt nach links weg und verliert Hoehe
	z, e = luftstart()
	z.schaden.FluegelL = 0
	local gedreht = 0
	sim(d, z, 4, 1 / 60, Vector3.zero, function() gedreht = math.max(gedreht, z.rot:VectorToObjectSpace(z.w).Z) return e end)
	pruefe(gedreht > 0.4, "rollt nicht weg " .. gedreht) pruefe(z.v.Y < -5, "verliert keine Hoehe")
	-- Motorausfall
	local a, ea = luftstart() local b, eb = luftstart()
	for i in d.motoren do b.schaden["Motor" .. i] = 0 end
	sim(d, a, 10, 1 / 60, Vector3.zero, function() ea.nick = A.halten(d, a, A.neu(), 2, 0, 1 / 60) return ea end)
	sim(d, b, 10, 1 / 60, Vector3.zero, function() eb.nick = A.halten(d, b, A.neu(), 2, 0, 1 / 60) return eb end)
	pruefe(b.v.Magnitude < a.v.Magnitude, "Motorschaden ohne Wirkung")
	-- steht still
	local s = M.neu(d, Vector3.new(0, 10 + st, 0), CFrame.new()) local es = M.eingabe() es.bremse = 1
	sim(d, s, 10, 1 / 30, Vector3.new(6, 0, 0), function() return es end)
	pruefe((s.pos - Vector3.new(0, 10 + st, 0)).Magnitude < 0.6 and s.v.Magnitude < 0.05, "steht nicht still: " .. tostring(s.pos) .. " " .. s.v.Magnitude)
end
print(anzahl .. " Pruefungen, " .. fehler .. " Fehler")
if fehler > 0 then require("@lune/process").exit(1) end
