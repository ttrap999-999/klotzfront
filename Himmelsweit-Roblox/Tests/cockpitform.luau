local L = require("./lader")
local fs, serde, process = require("@lune/fs"), require("@lune/serde"), require("@lune/process")
local F, C = L.lade("Flugzeuge"), L.lade("CockpitForm")
for _, d in F.Liste do
	local t, s = C.baue(d)
	local o, tri = {}, 0
	local arten = {}
	for _, x in t do
		if x.art then arten[x.art] = arten[x.art] or tostring(x.gelenk) assert(arten[x.art] == tostring(x.gelenk), d.id .. " Gelenk " .. x.art) end
		local v, n, i = {}, {}, {}
		for k, q in x.netz.v do local w, m = x.gelenk * q, x.gelenk:VectorToWorldSpace(x.netz.n[k])
			assert(w.X == w.X) for _, c in { w.X, w.Y, w.Z } do table.insert(v, c) end for _, c in { m.X, m.Y, m.Z } do table.insert(n, c) end end
		for _, q in x.netz.t do for k = 1, 3 do table.insert(i, q[k] - 1) end end
		tri += #x.netz.t
		table.insert(o, { v = v, n = n, t = i, f = x.farbe, s = x.stoff, d = 0 })
	end
	for _, q in s do
		local v, n = {}, {}
		for _, e in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do local w = q.lage * L.umg.Vector3.new(e[1] * q.groesse.X / 2, e[2] * q.groesse.Y / 2, 0.002)
			for _, c in { w.X, w.Y, w.Z } do table.insert(v, c) end local m = -q.lage.LookVector for _, c in { m.X, m.Y, m.Z } do table.insert(n, c) end end
		table.insert(o, { v = v, n = n, t = { 0, 1, 2, 0, 2, 3 }, f = { 0.02, 0.15, 0.3 }, s = "Glass", d = 0 })
	end
	if process.args[1] then fs.writeFile(process.args[1] .. "/ck_" .. d.id .. ".json", serde.encode("json", o)) end
	print(d.id, #t .. " Netze", tri .. " Dreiecke", #s .. " Schirme")
end
