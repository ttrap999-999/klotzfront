-- Prueft alle Flugzeugnetze und schreibt sie auf Wunsch als JSON fuer die Bildkontrolle
local L = require("./lader")
local fs, serde, process = require("@lune/fs"), require("@lune/serde"), require("@lune/process")
local F, B, G = L.lade("Flugzeuge"), L.lade("FlugzeugForm"), L.lade("Geometrie")
local E = L.lade("FlugzeugModell")
local nur = process.args[2]
local fehler = 0
local function p(ok, t) if not ok then fehler += 1 print("  FEHLER: " .. t) end end
for _, quelle in { "echt", "Ersatz" } do
for _, d in F.Liste do
	if nur and d.id ~= nur then continue end
	if quelle == "echt" then
		for i = 0, L.lade({ datei = "src/Gemeinsam/Modelle/" .. d.id .. "/init.luau" }).seiten - 1 do p(buffer.len(E.bild(d.id, i)) == 4 * 1024 * 1024, "Bildseite") end
	end
	for _, fein in { 0.6, 1, 1.3 } do
		local t0 = os.clock()
		local s = if quelle == "echt" then E.baue(d, fein) else B.baue(d, fein)
		local tri, teile = 0, {}
		local lo, hi = Vector3 or L.umg.Vector3.new(1e9, 1e9, 1e9), L.umg.Vector3.new(-1e9, -1e9, -1e9)
		for _, x in s do
			tri += #x.netz.t
			teile[x.teil] = true
			p(#x.netz.t > 0 and #x.netz.t < 20000 and #x.netz.v < 60000, "Netzgroesse " .. x.teil .. " " .. #x.netz.t)
			p(#x.netz.v == #x.netz.n and #x.netz.v == #x.netz.uv, "Listenlaenge " .. x.teil .. (x.art or ""))
			local falsch = 0
			for _, t in x.netz.t do
				local a, b, c = x.netz.v[t[1]], x.netz.v[t[2]], x.netz.v[t[3]]
				if (b - a):Cross(c - a):Dot(x.netz.n[t[1]] + x.netz.n[t[2]] + x.netz.n[t[3]]) < 0 then falsch += 1 end
			end
			p(falsch <= math.max(#x.netz.t * (if x.art == "fan" then 0.2 else 0.1), 4), "Normalen " .. x.teil .. " " .. (x.art or "") .. " " .. falsch .. "/" .. #x.netz.t)
			for _, v in x.netz.v do
				local w = x.gelenk * v
				p(v.X == v.X and v.Y == v.Y and v.Z == v.Z, "NaN " .. x.teil)
				if x.art ~= "rad" then lo = lo:Min(w) hi = hi:Max(w) end
			end
		end
		for _, t in F.teile(d) do p(teile[t], "kein sichtbares Teil fuer " .. t) end
		local g = hi - lo
		-- Raeder muessen genau dort stehen, wo die Physik den Boden erwartet
		local unten = 1e9
		for _, x in s do if x.art == "rad" then local b for _, y in s do if y.seite == x.seite and (y.art == "hauptrad" or y.art == "bugrad") then b = y.gelenk end end for _, v in x.netz.v do unten = math.min(unten, (b * x.gelenk * v).Y) end end end
		p(math.abs(unten + F.standhoehe(d)) < 0.08, "Radunterkante " .. unten .. " statt " .. -F.standhoehe(d))
		p(math.abs(g.X - d.spannweite) < d.spannweite * 0.12, "Spannweite " .. g.X)
		p(math.abs(g.Z - d.laenge) < d.laenge * 0.1, "Laenge " .. g.Z)
		if fein == 1 then print(string.format(quelle .. " %s: %d Netze, %d Dreiecke, %.1f x %.1f x %.1f m, %.0f ms", d.name, #s, tri, g.X, g.Y, g.Z, (os.clock() - t0) * 1000)) end
		if quelle == "echt" and process.args[1] and process.args[1] ~= "-" and fein == 1 then
			local o = {}
			-- drittes Argument: Ruder und Klappen ausgeschlagen zeigen (gleiche Drehungen wie FlugzeugAnsicht)
			if process.args[3] then
				local C, r, ti = L.umg.CFrame, math.rad, d.form.tiefeInnen
				for _, x in s do
					local g = if x.art == "querruder" then C.Angles(x.seite * r(20), 0, 0) elseif x.art == "klappe" then C.new(0, -ti * 0.02, ti * 0.04) * C.Angles(r(36), 0, 0)
						elseif x.art == "stoer" then C.Angles(r(-50), 0, 0) elseif x.art == "hoehenruder" then C.Angles(r(-24), 0, 0) elseif x.art == "seitenruder" then C.Angles(r(26), 0, 0) else C.identity
					x.gelenk *= g
				end
			end
			for _, x in s do
				local function liste(net, art, farbe)
					local v, n, t, u = {}, {}, {}, {}
					for i, q in net.v do
						local w, m = x.gelenk * q, x.gelenk:VectorToWorldSpace(net.n[i])
						if x.art == "rad" then -- Radgelenk liegt im Bein
							local b = nil
							for _, y in s do if y.teil == "Fahrwerk" and y.seite == x.seite and (y.art == "hauptrad" or y.art == "bugrad") then b = y.gelenk break end end
							w = b * w m = b:VectorToWorldSpace(m)
						end
						table.insert(u, net.uv[i].X) table.insert(u, net.uv[i].Y)
						table.insert(v, w.X) table.insert(v, w.Y) table.insert(v, w.Z)
						table.insert(n, m.X) table.insert(n, m.Y) table.insert(n, m.Z)
					end
					for _, q in net.t do for k = 1, 3 do table.insert(t, q[k] - 1) end end
					table.insert(o, { v = v, n = n, t = t, u = u, bild = x.bild, f = farbe or x.farbe, s = x.stoff, d = x.durch, teil = x.teil, art = art })
				end
				liste(x.netz)
				if x.teil == "Rumpf" and #x.netz.t > 500 then liste(G.kratzer(x.netz, 60, 7), "kratzer", { 0.1, 0.1, 0.1 }) end
			end
			fs.writeFile(process.args[1] .. "/" .. d.id .. ".json", serde.encode("json", o))
		end
	end
end
end
print(if fehler == 0 then "Netze: 0 Fehler" else "Netze: " .. fehler .. " Fehler")
if fehler > 0 then process.exit(1) end
