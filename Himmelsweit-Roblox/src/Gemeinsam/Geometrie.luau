--!strict
--!native
-- Bausteine fuer die prozedurale Modellierung. Ein Netz besteht aus Ecken, Normalen, UVs (in Metern) und Dreiecken (gegen den Uhrzeigersinn von aussen).
export type Netz = { v: { Vector3 }, n: { Vector3 }, uv: { Vector2 }, t: { { number } } }

local G = {}
local sin, cos, pi, max, min, floor = math.sin, math.cos, math.pi, math.max, math.min, math.floor

function G.neu(): Netz
	return { v = {}, n = {}, uv = {}, t = {} }
end

local function ecke(m: Netz, p: Vector3, uv: Vector2?): number
	table.insert(m.v, p)
	table.insert(m.uv, uv or Vector2.zero)
	return #m.v
end
G.ecke = ecke

local function dreieck(m: Netz, a: number, b: number, c: number)
	if (m.v[b] - m.v[a]):Cross(m.v[c] - m.v[a]).Magnitude > 1e-9 then
		table.insert(m.t, { a, b, c })
	end
end
G.dreieck = dreieck

function G.normalen(m: Netz)
	local n = table.create(#m.v, Vector3.zero)
	for _, t in m.t do
		local a, b, c = m.v[t[1]], m.v[t[2]], m.v[t[3]]
		local k = (b - a):Cross(c - a)
		n[t[1]] += k
		n[t[2]] += k
		n[t[3]] += k
	end
	for i, k in n do
		n[i] = if k.Magnitude > 1e-12 then k.Unit else Vector3.yAxis
	end
	m.n = n
	return m
end

function G.volumen(m: Netz): number
	local s = 0
	local o = m.v[1] or Vector3.zero
	for _, t in m.t do
		s += (m.v[t[1]] - o):Dot((m.v[t[2]] - o):Cross(m.v[t[3]] - o)) / 6
	end
	return s
end

function G.umdrehen(m: Netz)
	for _, t in m.t do
		t[2], t[3] = t[3], t[2]
	end
	if #m.n > 0 then
		G.normalen(m)
	end
	return m
end

-- Geschlossenes Netz so drehen, dass die Flaechen nach aussen zeigen
function G.aussen(m: Netz): Netz
	if G.volumen(m) < 0 then
		G.umdrehen(m)
	end
	return G.normalen(m)
end

-- Flaeche ueber Ringe mit gleicher Punktzahl. deckel: Enden schliessen
function G.haut(ringe: { { Vector3 } }, zu: boolean, deckel: boolean?): Netz
	local m = G.neu()
	local n = #ringe[1]
	local idx = {}
	for i, r in ringe do
		idx[i] = {}
		local u = 0
		local kante = 0
		if i > 1 then
			kante = ringe[i][1].Z - ringe[1][1].Z
			if math.abs(kante) < 1e-3 then
				kante = (ringe[i][1] - ringe[1][1]).Magnitude
			end
		end
		for j = 1, n + (if zu then 1 else 0) do
			local p = r[(j - 1) % n + 1]
			if j > 1 then
				u += (p - r[(j - 2) % n + 1]).Magnitude
			end
			idx[i][j] = ecke(m, p, Vector2.new(u, kante))
		end
	end
	for i = 1, #ringe - 1 do
		for j = 1, #idx[i] - 1 do
			local a, b, c, d = idx[i][j], idx[i][j + 1], idx[i + 1][j + 1], idx[i + 1][j]
			dreieck(m, a, b, c)
			dreieck(m, a, c, d)
		end
	end
	if deckel then
		for _, e in { 1, #ringe } do
			local mitte = Vector3.zero
			for _, p in ringe[e] do
				mitte += p / n
			end
			local c = ecke(m, mitte)
			local rand = {}
			for j = 1, n do
				rand[j] = ecke(m, ringe[e][j], Vector2.new(ringe[e][j].X, ringe[e][j].Y))
			end
			for j = 1, n do
				local a, b = rand[j], rand[j % n + 1]
				if e == 1 then
					dreieck(m, c, b, a)
				else
					dreieck(m, c, a, b)
				end
			end
		end
	end
	return m
end

-- Naht eines geschlossenen Schlauchs glaetten (doppelte Eckpunkte)
function G.naht(m: Netz, ringe: number, n: number)
	for i = 0, ringe - 1 do
		local a, b = i * (n + 1) + 1, i * (n + 1) + n + 1
		local s = m.n[a] + m.n[b]
		if s.Magnitude > 1e-6 then
			m.n[a], m.n[b] = s.Unit, s.Unit
		end
	end
end

-- Drehkoerper um die Z-Achse; profil = {{z, r}, ...} von vorn nach hinten
function G.drehen(profil: { { number } }, n: number, cf: CFrame?): Netz
	local ringe = {}
	for i, p in profil do
		local r = {}
		for j = 1, n do
			local a = (j - 1) / n * 2 * pi
			local q = Vector3.new(cos(a) * p[2], sin(a) * p[2], p[1])
			r[j] = if cf then cf * q else q
		end
		ringe[i] = r
	end
	local m = G.normalen(G.haut(ringe, true))
	G.naht(m, #ringe, n)
	return m
end

function G.quader(cf: CFrame, g: Vector3): Netz
	local m = G.neu()
	local h = g / 2
	for _, f in { { Vector3.xAxis, Vector3.yAxis }, { Vector3.yAxis, Vector3.zAxis }, { Vector3.zAxis, Vector3.xAxis } } do
		for _, s in { 1, -1 } do
			local a, b = f[1], f[2]
			local n = a:Cross(b) * s
			local pa, pb, pn = a * h, b * h * s, n * h
			local w, l = pa.Magnitude * 2, pb.Magnitude * 2
			local e1, e2, e3, e4 = ecke(m, cf * (pn - pa - pb), Vector2.zero), ecke(m, cf * (pn + pa - pb), Vector2.new(w, 0)), ecke(m, cf * (pn + pa + pb), Vector2.new(w, l)), ecke(m, cf * (pn - pa + pb), Vector2.new(0, l))
			dreieck(m, e1, e2, e3)
			dreieck(m, e1, e3, e4)
		end
	end
	return G.normalen(m)
end

-- Rohr zwischen zwei Punkten
function G.stab(a: Vector3, b: Vector3, r1: number, r2: number, n: number, deckel: boolean?): Netz
	local l = (b - a).Magnitude
	local z = (b - a).Unit
	local x = (if math.abs(z.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis):Cross(z).Unit
	local cf = CFrame.fromMatrix(a, x, z:Cross(x), z)
	local p = { { 0, r1 }, { l, r2 } }
	if deckel ~= false then
		p = { { 0, 0 }, { 0, r1 }, { 0, r1 }, { l, r2 }, { l, r2 }, { l, 0 } }
	end
	return G.aussen(G.drehen(p, n, cf))
end

function G.dazu(ziel: Netz, m: Netz, cf: CFrame?): Netz
	local o = #ziel.v
	for i, p in m.v do
		table.insert(ziel.v, if cf then cf * p else p)
		table.insert(ziel.n, if cf then cf:VectorToWorldSpace(m.n[i]) else m.n[i])
		table.insert(ziel.uv, m.uv[i])
	end
	for _, t in m.t do
		table.insert(ziel.t, { t[1] + o, t[2] + o, t[3] + o })
	end
	return ziel
end

-- An der Ebene x = 0 spiegeln
function G.spiegeln(m: Netz): Netz
	local s = G.neu()
	for i, p in m.v do
		s.v[i] = Vector3.new(-p.X, p.Y, p.Z)
		s.n[i] = Vector3.new(-m.n[i].X, m.n[i].Y, m.n[i].Z)
		s.uv[i] = m.uv[i]
	end
	for i, t in m.t do
		s.t[i] = { t[1], t[3], t[2] }
	end
	return s
end

-- Verbeultes Ersatzmodell: Eckpunkte mit Rauschen nach innen druecken
function G.verbeulen(m: Netz, tiefe: number, saat: number): Netz
	local s: Netz = { v = {}, n = {}, uv = m.uv, t = m.t }
	local f = 0.55 / max(tiefe, 0.05)
	for i, p in m.v do
		local r = math.noise(p.X * f * 0.35 + saat, p.Y * f * 0.35, p.Z * f * 0.35)
		local r2 = math.noise(p.X * f + saat * 3, p.Y * f, p.Z * f)
		s.v[i] = p - m.n[i] * tiefe * (max(r, 0) * 1.6 + math.abs(r2) * 0.5) + Vector3.new(r2, r, -r2) * tiefe * 0.25
	end
	return G.normalen(s)
end

-- Kratzer: duenne Streifen dicht ueber zufaelligen Dreiecken
function G.kratzer(m: Netz, anzahl: number, saat: number): Netz
	local k = G.neu()
	local z = Random and Random.new(saat) or nil
	local x = saat
	local function zufall(): number
		if z then
			return z:NextNumber()
		end
		x = (x * 16807 + 11) % 2147483647
		return x / 2147483647
	end
	for _ = 1, min(anzahl, #m.t) do
		local t = m.t[floor(zufall() * #m.t) + 1]
		local a, b, c = m.v[t[1]], m.v[t[2]], m.v[t[3]]
		local n = (b - a):Cross(c - a).Unit
		local mitte = (a + b + c) / 3 + n * 0.012
		local richtung = (a:Lerp(b, zufall()) - c)
		richtung = richtung - n * richtung:Dot(n)
		local l = min(richtung.Magnitude * 0.3, 0.9)
		if l > 0.03 then
			local r = richtung.Unit
			local q = n:Cross(r) * min(0.012 + l * 0.02, 0.03)
			local e1, e2, e3 = ecke(k, mitte - r * l * 0.5 - q), ecke(k, mitte + r * l * 0.5), ecke(k, mitte - r * l * 0.35 + q)
			dreieck(k, e1, e2, e3)
			if #k.t > 0 and (k.v[e2] - k.v[e1]):Cross(k.v[e3] - k.v[e1]):Dot(n) < 0 then
				k.t[#k.t] = { e1, e3, e2 }
			end
		end
	end
	return G.normalen(k)
end

-- Laenge in Studs umrechnen
function G.skaliert(m: Netz, f: number): Netz
	local s: Netz = { v = {}, n = m.n, uv = m.uv, t = m.t }
	for i, p in m.v do
		s.v[i] = p * f
	end
	return s
end

return G
