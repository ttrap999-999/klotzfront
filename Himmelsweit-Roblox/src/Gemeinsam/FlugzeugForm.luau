--!strict
--!native
-- Prozedurale Modellierung: baut aus den Flugzeugdaten alle sichtbaren Teile (in Metern, Ursprung = Schwerpunkt).
local G = require(script.Parent.Geometrie)
local Flugzeuge = require(script.Parent.Flugzeuge)

export type Stueck = {
	teil: string, -- Bauteil mit Schadenswert
	netz: G.Netz,
	farbe: { number }, stoff: string, glanz: number, durch: number, pbr: boolean,
	art: string?, -- bewegliches Teil: querruder, klappe, stoer, hoehenruder, seitenruder, fan, propeller, scheibe, bugrad, hauptrad, rad, licht
	gelenk: CFrame, seite: number, nr: number,
}

local M = {}
local sin, cos, pi, sqrt, clamp, abs, rad, floor, max, min = math.sin, math.cos, math.pi, math.sqrt, math.clamp, math.abs, math.rad, math.floor, math.max, math.min
local function lerp(a: any, b: any, t: any): number
	return a + (b - a) * t
end
local function glatt(t: number): number
	t = clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Rumpfquerschnitt an der Laengsstelle z: halbe Breite, Oberkante, Unterkante
function M.querschnitt(d: Flugzeuge.Daten, z: number): (number, number, number)
	local f = d.form
	local R, H = f.radius, f.hoehe
	local s = (z - f.bug) / f.bugLang
	local ende = f.bug + d.laenge
	local t = (z - (ende - f.heckLang)) / f.heckLang
	if f.rumpfTyp == "klein" then
		-- Cessna: Motorhaube, Windschutzscheibe, Kabine, schlankes Heck
		local w = if s < 1 then lerp(0.36, 0.5, sqrt(clamp(s, 0, 1))) else lerp(0.5, R, glatt((s - 1) / 0.5))
		local oben = if z < -0.98 then lerp(0.3, 0.42, sqrt(clamp(s, 0, 1))) else lerp(0.42, H, glatt((z + 0.98) / 0.68))
		local unten = lerp(-0.42, -0.62, glatt(s))
		if t > 0 then
			w = lerp(w, 0.07, t ^ 0.85)
			oben = lerp(oben, 0.42, glatt(t * 1.35))
			unten = lerp(unten, 0.12, t)
		end
		if s < 0.06 then
			local k = sqrt(max(s / 0.06, 0))
			w, oben, unten = w * lerp(0.55, 1, k) :: any, lerp(0.1, oben, k), lerp(-0.2, unten, k)
		end
		return w, oben, unten
	end
	local w, oben, unten = R, H, -H
	if s < 1 then
		local k = (1 - (1 - clamp(s, 0, 1)) ^ 2.1)
		w = R * k ^ (if f.rumpfTyp == "buckel" then 0.5 else 0.56)
		local yc = -0.26 * H * (1 - s) ^ 1.6
		oben = yc + (H - yc) * k ^ 0.82
		unten = yc + (-H - yc) * k ^ 0.55
	end
	if f.rumpfTyp == "buckel" then
		local b = glatt((z - f.bug - 1.6) / 6.6) * (1 - glatt((z - f.bug - 24) / 12))
		oben += H * 0.44 * b
	end
	if t > 0 then
		w = R * (1 - 0.93 * t ^ 1.55)
		oben = H * (1 - 0.18 * t ^ 1.6)
		unten = -H + H * 1.62 * t ^ 1.35
	end
	return w, oben, unten
end

-- Punkt auf der Rumpfhaut; winkel 0 = rechts, 90 Grad = oben
function M.haut(d: Flugzeuge.Daten, z: number, winkel: number, abstand: number): Vector3
	local w, o, u = M.querschnitt(d, z)
	local c, s = cos(winkel), sin(winkel)
	local mitte = if d.form.rumpfTyp == "buckel" then (u + min(o, d.form.hoehe * 1.0)) / 2 else (o + u) / 2
	local k = if d.form.rumpfTyp == "klein" then 0.62 else 1
	local cx = math.sign(c) * abs(c) ^ k
	local sy = math.sign(s) * abs(s) ^ k
	local x = w * cx
	if d.form.rumpfTyp == "buckel" and s > 0 then
		-- Oberdeck schmaler als der Hauptrumpf
		local b = clamp((o - d.form.hoehe) / (d.form.hoehe * 0.44), 0, 1)
		x *= 1 - 0.2 * b * s
	end
	local y = mitte + sy * (if s > 0 then o - mitte else mitte - u)
	local r = Vector3.new(c, s, 0)
	return Vector3.new(x, y, z) + r * abstand
end

type Sammler = { stuecke: { Stueck }, nach: { [string]: Stueck } }

local function lege(s: Sammler, teil: string, netz: G.Netz, farbe: { number }, stoff: string, o: any?)
	local w = o or {}
	local schluessel = table.concat({ teil, farbe[1], farbe[2], farbe[3], stoff, w.art or "", w.nr or 0, w.seite or 0, tostring(w.pbr), w.durch or 0, w.gelenk and tostring(w.gelenk) or "" }, "|")
	local da = s.nach[schluessel]
	if da and #da.netz.t + #netz.t < 15000 then
		G.dazu(da.netz, netz)
		return
	end
	local st: Stueck = {
		teil = teil, netz = netz, farbe = farbe, stoff = stoff, glanz = w.glanz or 0, durch = w.durch or 0, pbr = w.pbr == true,
		art = w.art, gelenk = w.gelenk or CFrame.identity, seite = w.seite or 0, nr = w.nr or 0,
	}
	s.nach[schluessel] = st
	table.insert(s.stuecke, st)
end

-- Rumpfausschnitt als eigene Flaeche (Fenster, Tueren, Streifen)
local function feld(d: Flugzeuge.Daten, z0: number, z1: number, w0: number, w1: number, ab: number, nz: number, nw: number, schraeg: number?): G.Netz
	local ringe = {}
	for i = 0, nz do
		local r = {}
		for j = 0, nw do
			local wi = lerp(w0, w1, j / nw)
			r[j + 1] = M.haut(d, lerp(z0, z1, i / nz) + (schraeg or 0) * (j / nw), wi, ab)
		end
		ringe[i + 1] = r
	end
	local m = G.normalen(G.haut(ringe, false))
	-- nach aussen drehen
	local p, n = m.v[1], m.n[1]
	local _, o, u = M.querschnitt(d, p.Z)
	if n:Dot(Vector3.new(p.X, p.Y - (o + u) / 2, 0)) < 0 then
		G.normalen(G.umdrehen(m))
	end
	return m
end

local function profil(x: number, dicke: number): number
	return 5 * dicke * (0.2969 * sqrt(x) - 0.126 * x - 0.3516 * x * x + 0.2843 * x ^ 3 - 0.1036 * x ^ 4)
end

type Schnitt = { p: Vector3, c: number, d: number, hoch: Vector3 } -- Vorderkante, Tiefe, Dicke, Richtung nach oben

-- Tragflaechenstueck zwischen zwei Tiefenanteilen
local function flaeche(schnitte: { Schnitt }, c0: number, c1: number, n: number): G.Netz
	local ringe = {}
	for i, s in schnitte do
		local r = {}
		local function pt(x: number, seite: number): Vector3
			local w = 0.02 * 4 * x * (1 - x)
			return s.p + Vector3.zAxis * (x * s.c) + s.hoch * ((w + seite * max(profil(x, s.d), 0.0015)) * s.c)
		end
		for k = 0, n do
			local x = c0 + (c1 - c0) * (1 - (k / n)) ^ (if c0 == 0 then 1.7 else 1)
			table.insert(r, pt(x, 1))
		end
		for k = (if c0 == 0 then 1 else 0), n do
			local x = c0 + (c1 - c0) * (k / n) ^ (if c0 == 0 then 1.7 else 1)
			table.insert(r, pt(x, -1))
		end
		ringe[i] = r
	end
	return G.aussen(G.haut(ringe, true, true))
end

-- Schnitt zwischen zwei Schnitten an der Stelle t
local function zwischen(a: Schnitt, b: Schnitt, t: number): Schnitt
	return { p = a.p:Lerp(b.p, t), c = lerp(a.c, b.c, t), d = lerp(a.d, b.d, t), hoch = a.hoch:Lerp(b.hoch, t).Unit }
end

-- Klappe oder Ruder mit eigenem Gelenk
local function ruder(s: Sammler, teil: string, a: Schnitt, b: Schnitt, c0: number, farbe: { number }, art: string, seite: number, nr: number)
	local pa, pb = a.p + Vector3.zAxis * (a.c * c0), b.p + Vector3.zAxis * (b.c * c0)
	local achse = (pb - pa).Unit
	if achse.X < -0.5 or achse.Y < -0.7 then
		achse = -achse
	end
	local y = Vector3.zAxis:Cross(achse).Unit
	local z = achse:Cross(y).Unit
	local gelenk = CFrame.fromMatrix((pa + pb) / 2, achse, y, z)
	local m = flaeche({ a, b }, c0 + 0.006, 1, 4)
	local inv = gelenk:Inverse()
	local lokal = G.dazu(G.neu(), m, inv)
	lege(s, teil, lokal, farbe, "Metal", { art = art, gelenk = gelenk, seite = seite, nr = nr, pbr = true })
end

local GRAU, DUNKEL, SILBER, SCHWARZ = { 0.62, 0.64, 0.66 }, { 0.09, 0.095, 0.1 }, { 0.78, 0.79, 0.8 }, { 0.035, 0.035, 0.04 }
local GLAS = { 0.03, 0.045, 0.06 }

local function fluegelBau(s: Sammler, d: Flugzeuge.Daten, seite: number, fein: number)
	local f = d.form
	local teil = if seite < 0 then "FluegelL" else "FluegelR"
	local halb = d.spannweite / 2
	local klein = f.rumpfTyp == "klein"
	local wurzel = f.radius * (if klein then 0.4 else 0.55)
	local pf = math.tan(rad(d.pfeilung + (if klein then 0 else 2)))
	local vf = math.tan(rad(f.vForm))
	local knick = 0.34
	local tK = if klein then f.tiefeInnen else f.tiefeInnen * 0.6
	if f.pfeilung == 0 or d.pfeilung < 5 then
		tK = f.tiefeInnen
		knick = 0.45
	end
	-- mittlere Fluegeltiefe liegt beim Schwerpunkt
	local le0 = f.fluegelZ - f.tiefeInnen * 0.32 - pf * halb * 0.3
	local function schnitt(t: number): Schnitt
		local x = lerp(wurzel, halb, t)
		local c = if t < knick then lerp(f.tiefeInnen, tK, t / knick) else lerp(tK, f.tiefeAussen, (t - knick) / (1 - knick))
		local biegung = if d.masse > 100000 then 1.6 * t * t else 0
		return { p = Vector3.new(seite * x, f.fluegelY + (x - wurzel) * vf + biegung, le0 + (x - wurzel) * pf), c = c, d = lerp(if klein then 0.12 else 0.135, 0.095, t), hoch = Vector3.yAxis }
	end
	local ts = { 0, knick * 0.5, knick, lerp(knick, 1, 0.33), lerp(knick, 1, 0.66), 1 }
	local liste = {}
	for i, t in ts do
		liste[i] = schnitt(t)
	end
	local haut = if klein then f.farbe else GRAU
	local n = floor(7 * fein + 0.5)
	lege(s, teil, flaeche(liste, 0, 0.74, n), haut, "Metal", { pbr = true, glanz = 0.12 })
	-- Hinterkante: Wurzel, Klappen, Querruder, Spitze
	local a0, a1, a2, a3 = 0.07, knick - 0.01, if klein then 0.52 else 0.68, 0.94
	lege(s, teil, flaeche({ schnitt(0), schnitt(a0 - 0.004) }, 0.735, 1, 4), haut, "Metal", { pbr = true, glanz = 0.12 })
	lege(s, teil, flaeche({ schnitt(a3 + 0.004), schnitt(1) }, 0.735, 1, 4), haut, "Metal", { pbr = true, glanz = 0.12 })
	ruder(s, teil, schnitt(a0), schnitt(a1), 0.74, haut, "klappe", seite, 1)
	ruder(s, teil, schnitt(a1 + 0.006), schnitt(a2 - 0.004), 0.74, haut, "klappe", seite, 2)
	ruder(s, teil, schnitt(a2), schnitt(a3), 0.74, haut, "querruder", seite, 1)
	-- Stoerklappen auf der Oberseite
	if not klein then
		for i = 0, 3 do
			local t0, t1 = lerp(0.14, 0.62, i / 4), lerp(0.14, 0.62, (i + 0.94) / 4)
			local sa, sb = schnitt(t0), schnitt(t1)
			local function oben(q: Schnitt, x: number): Vector3
				return q.p + Vector3.new(0, (0.08 * x * (1 - x) + profil(x, q.d)) * q.c + 0.015, x * q.c)
			end
			local pa, pb = oben(sa, 0.58), oben(sb, 0.58)
			local achse = (pb - pa).Unit
			if achse.X < 0 then
				achse = -achse
			end
			local y = Vector3.zAxis:Cross(achse).Unit
			local gelenk = CFrame.fromMatrix((pa + pb) / 2, achse, y, achse:Cross(y).Unit)
			local tiefe = (sa.c + sb.c) / 2 * 0.15
			local neig = math.atan((oben(sa, 0.73).Y - pa.Y) / (sa.c * 0.15))
			lege(s, teil, G.quader(CFrame.Angles(-neig, 0, 0) * CFrame.new(0, 0, tiefe / 2), Vector3.new((pb - pa).Magnitude, 0.03, tiefe)), GRAU, "Metal", { art = "stoer", gelenk = gelenk, seite = seite, nr = i + 1 })
		end
		-- Klappenschienen
		for _, t in { 0.22, 0.45, 0.6 } do
			local q = schnitt(t)
			lege(s, teil, G.drehen({ { 0, 0.01 }, { q.c * 0.12, q.c * 0.025 }, { q.c * 0.4, q.c * 0.03 }, { q.c * 0.62, 0.01 } }, 8, CFrame.new(q.p + Vector3.new(0, -q.c * 0.035, q.c * 0.5))), haut, "Metal", { pbr = true, glanz = 0.12 })
		end
	else
		-- Fluegelstrebe
		lege(s, teil, G.stab(Vector3.new(seite * 0.55, -0.42, f.fluegelZ), schnitt(0.44).p + Vector3.new(0, -0.02, 0.5), 0.045, 0.045, 8), f.farbe, "Metal")
	end
	-- Fluegelspitze
	local spitze = schnitt(1)
	local hoehe = if f.spitze == "hoch" then 2.4 elseif f.spitze == "bogen" then 3.4 else 0
	if hoehe > 0 then
		local teile = {}
		local N = 6
		for i = 0, N do
			local t = i / N
			local w = t ^ 0.8 * rad(if f.spitze == "hoch" then 82 else 66)
			local vor: Vector3 = if i == 0 then spitze.p else teile[i].p
			local schritt = hoehe / N
			teile[i + 1] = {
				p = if i == 0 then vor else vor + Vector3.new(seite * cos(w) * schritt, sin(w) * schritt, schritt * 0.75),
				c = lerp(spitze.c, 0.42, t), d = 0.09, hoch = Vector3.new(-seite * sin(w), cos(w), 0),
			}
		end
		lege(s, teil, flaeche(teile, 0, 1, 5), f.zier, "Metal", { pbr = true, glanz = 0.15 })
		spitze = teile[#teile]
	elseif f.spitze == "pfeil" then
		local e = spitze
		lege(s, teil, flaeche({ e, { p = e.p + Vector3.new(seite * 2.2, 0.25, 3.1), c = 0.5, d = 0.08, hoch = Vector3.yAxis } }, 0, 1, 5), haut, "Metal", { pbr = true })
	end
	-- Positionslichter
	local lichtP = schnitt(0.985)
	local lg = clamp(d.spannweite / 35, 0.4, 1.3)
	lege(s, teil, G.quader(CFrame.new(lichtP.p + Vector3.new(0, 0, 0.02)), Vector3.new(0.22, 0.09, 0.16) * lg), if seite < 0 then { 1, 0.03, 0.02 } else { 0.02, 1, 0.2 }, "Neon", { art = "licht", nr = 1, seite = seite })
	lege(s, teil, G.quader(CFrame.new(spitze.p + Vector3.new(0, 0, spitze.c)), Vector3.new(0.14, 0.08, 0.1) * lg), { 1, 1, 1 }, "Neon", { art = "licht", nr = 2, seite = seite })
	lege(s, teil, G.quader(CFrame.new(schnitt(0.03).p + Vector3.new(seite * 0.2, 0, 0.03)), Vector3.new(0.4, 0.14, 0.12) * lg), { 1, 0.97, 0.86 }, "Neon", { art = "licht", nr = 3, seite = seite })
end

local function leitwerkBau(s: Sammler, d: Flugzeuge.Daten)
	local f = d.form
	local ende = f.bug + d.laenge
	local klein = f.rumpfTyp == "klein"
	local _, obenH = M.querschnitt(d, ende - f.slwTiefe * 1.05)
	local yT = obenH - 0.12
	-- Seitenleitwerk
	local a: Schnitt = { p = Vector3.new(0, yT, ende - f.slwTiefe * 1.28), c = f.slwTiefe, d = 0.1, hoch = Vector3.new(-1, 0, 0) }
	local b: Schnitt = { p = Vector3.new(0, yT + f.slwHoehe, ende - f.slwTiefe * 1.28 + f.slwHoehe * (if klein then 0.5 else 0.82)), c = f.slwTiefe * (if klein then 0.55 else 0.38), d = 0.09, hoch = Vector3.new(-1, 0, 0) }
	if f.leitwerkTyp == "T" then
		b.p = Vector3.new(0, yT + f.slwHoehe, ende - f.slwTiefe * 1.28 + f.slwHoehe * 0.42)
		b.c = f.slwTiefe * 0.6
	end
	lege(s, "Leitwerk", flaeche({ a, zwischen(a, b, 0.5), b }, 0, 0.7, 6), f.zier, "Metal", { pbr = true, glanz = 0.12 })
	ruder(s, "Leitwerk", zwischen(a, b, 0.04), zwischen(a, b, 0.97), 0.7, f.zier, "seitenruder", 0, 1)
	-- Rueckenflosse
	lege(s, "Leitwerk", flaeche({ { p = a.p + Vector3.new(0, -0.05, -f.slwTiefe * 0.5), c = f.slwTiefe * 0.9, d = 0.05, hoch = a.hoch }, { p = zwischen(a, b, 0.16).p, c = f.slwTiefe * 0.5, d = 0.05, hoch = a.hoch } }, 0, 1, 4), f.zier, "Metal", { pbr = true, glanz = 0.12 })
	-- Hoehenleitwerk
	for _, seite in { -1, 1 } do
		local y, z0
		if f.leitwerkTyp == "T" then
			y, z0 = b.p.Y - 0.06, b.p.Z - 0.1
		else
			local _, o, u = M.querschnitt(d, ende - f.hlwTiefe * 1.1)
			y, z0 = lerp(u, o, 0.62), ende - f.hlwTiefe * 1.42
		end
		local pf = if klein or f.leitwerkTyp == "T" then 0.12 else 0.68
		local h = f.hlwSpann / 2
		local i: Schnitt = { p = Vector3.new(0, y, z0), c = f.hlwTiefe * 1.3, d = 0.1, hoch = Vector3.yAxis }
		local au: Schnitt = { p = Vector3.new(seite * h, y + h * (if f.leitwerkTyp == "T" or klein then 0 else 0.1), z0 + h * pf), c = f.hlwTiefe * (if klein then 0.95 else 0.55), d = 0.09, hoch = Vector3.yAxis }
		lege(s, "Leitwerk", flaeche({ i, zwischen(i, au, 0.5), au }, 0, 0.68, 5), if klein then f.farbe else GRAU, "Metal", { pbr = true, glanz = 0.12 })
		ruder(s, "Leitwerk", zwischen(i, au, if klein then 0.08 else 0.16), zwischen(i, au, 0.98), 0.68, if klein then f.farbe else GRAU, "hoehenruder", seite, 1)
	end
	lege(s, "Leitwerk", G.quader(CFrame.new(b.p + Vector3.new(0, 0.05, b.c * 0.4)), Vector3.new(0.12, 0.12, 0.25)), { 1, 0.05, 0.03 }, "Neon", { art = "licht", nr = 4, seite = 0 })
end

local function motorBau(s: Sammler, d: Flugzeuge.Daten, nr: number, fein: number)
	local f, mo = d.form, d.motoren[nr]
	local teil = "Motor" .. nr
	local seg = floor(24 * fein / 2 + 0.5) * 2
	local klein = f.rumpfTyp == "klein"
	if d.propeller then
		local r = mo.d / 2
		local spitze = mo.z - (if klein then 0.2 else mo.l * 0.5)
		if not klein then
			-- Gondel der Turboprop unter dem Fluegel
			lege(s, teil, G.drehen({ { 0, 0.3 }, { 0.25, 0.42 }, { 1.2, 0.56 }, { 3, 0.6 }, { 4.6, 0.45 }, { 5.8, 0.12 } }, seg, CFrame.new(mo.x, mo.y - 0.12, spitze + 0.25)), f.farbe, "Metal", { pbr = true, glanz = 0.12 })
			lege(s, teil, G.quader(CFrame.new(mo.x, mo.y - 0.55, spitze + 0.42), Vector3.new(0.55, 0.26, 0.3)), DUNKEL, "Metal")
			lege(s, teil, G.stab(Vector3.new(mo.x + 0.5, mo.y - 0.05, spitze + 2.8), Vector3.new(mo.x + 0.72, mo.y - 0.08, spitze + 3.6), 0.16, 0.18, 10), DUNKEL, "Metal")
		else
			lege(s, teil, G.quader(CFrame.new(-0.22, -0.02, f.bug + 0.02), Vector3.new(0.24, 0.16, 0.05)), SCHWARZ, "Metal")
			lege(s, teil, G.quader(CFrame.new(0.22, -0.02, f.bug + 0.02), Vector3.new(0.24, 0.16, 0.05)), SCHWARZ, "Metal")
			lege(s, teil, G.stab(Vector3.new(0.2, -0.45, -1.35), Vector3.new(0.24, -0.72, -1.2), 0.035, 0.035, 8), DUNKEL, "Metal")
		end
		local gelenk = CFrame.new(mo.x, if klein then mo.y else mo.y - 0.12, spitze)
		local pr = G.drehen({ { -0.34 * (if klein then 0.8 else 1.4), 0.005 }, { -0.2, r * 0.09 }, { 0.02, r * 0.15 }, { 0.22, r * 0.16 } }, 16)
		lege(s, teil, pr, f.zier, "Metal", { art = "propeller", gelenk = gelenk, nr = nr, glanz = 0.2 })
		local bl = if klein then 2 else 6
		local blatt = G.neu()
		for i = 1, bl do
			local liste = {}
			for k = 0, 4 do
				local t = k / 4
				local w = lerp(1.05, 0.32, t)
				local c = r * lerp(0.13, 0.17, sin(t * pi)) * (if k == 4 then 0.5 else 1)
				-- Blatt entlang +X, Tiefe durch Verwindung gedreht
				local ring = {}
				for j = 0, 7 do
					local a = j / 8 * 2 * pi
					local u, v = cos(a) * c * 0.5, sin(a) * c * 0.06
					ring[j + 1] = Vector3.new(lerp(0.08, 1, t) * r, u * cos(w) - v * sin(w), u * sin(w) + v * cos(w))
				end
				liste[k + 1] = ring
			end
			G.dazu(blatt, G.aussen(G.haut(liste, true, true)), CFrame.Angles(0, 0, i / bl * 2 * pi))
		end
		lege(s, teil, blatt, DUNKEL, "SmoothPlastic", { art = "propeller", gelenk = gelenk, nr = nr })
		lege(s, teil, G.drehen({ { -0.01, r * 0.1 }, { -0.01, r } }, 32), { 0.55, 0.55, 0.57 }, "SmoothPlastic", { art = "scheibe", gelenk = gelenk, nr = nr, durch = 0.82 })
		return
	end
	-- Mantelstromtriebwerk
	local r = mo.d / 2
	local L = mo.l
	local cf = CFrame.new(mo.x, mo.y, mo.z)
	local v = -L / 2
	lege(s, teil, G.drehen({ { v + 0.1, r * 1.03 }, { v + 0.35, r * 1.12 }, { v + L * 0.35, r * 1.17 }, { v + L * 0.62, r * 1.08 }, { v + L * 0.78, r * 0.92 }, { v + L * 0.78, r * 0.86 }, { v + L * 0.6, r * 0.82 } }, seg, cf), f.farbe, "Metal", { pbr = true, glanz = 0.12 })
	-- Einlauflippe aus blankem Metall
	lege(s, teil, G.drehen({ { v + 0.32, r * 0.93 }, { v + 0.08, r * 0.94 }, { v, r * 0.985 }, { v + 0.03, r * 1.02 }, { v + 0.12, r * 1.045 } }, seg, cf), SILBER, "Metal", { glanz = 0.45 })
	lege(s, teil, G.drehen({ { v + L * 0.3, 0.02 }, { v + L * 0.3, r * 0.93 }, { v + L * 0.3, r * 0.93 }, { v + 0.3, r * 0.93 } }, seg, cf), SCHWARZ, "Metal")
	lege(s, teil, G.umdrehen(G.drehen({ { v + L * 0.6, r * 0.82 }, { v + L * 0.6, r * 0.5 } }, seg, cf)), SCHWARZ, "Metal")
	-- Kerntriebwerk und Duese
	lege(s, teil, G.drehen({ { v + L * 0.55, r * 0.6 }, { v + L * 0.8, r * 0.56 }, { v + L * 0.97, r * 0.4 }, { v + L * 0.97, r * 0.36 }, { v + L * 0.85, r * 0.3 } }, seg, cf), { 0.42, 0.4, 0.37 }, "Metal", { glanz = 0.25 })
	lege(s, teil, G.drehen({ { v + L * 0.84, r * 0.3 }, { v + L * 0.98, r * 0.2 }, { v + L * 1.12, 0.01 } }, seg, cf), { 0.3, 0.28, 0.26 }, "Metal", { glanz = 0.2 })
	-- Fan mit verwundenen Schaufeln
	local gelenk = cf * CFrame.new(0, 0, v + L * 0.17)
	local fan = G.neu()
	local n = if fein < 0.8 then 14 else 22
	for i = 1, n do
		local ring = {}
		for k = 0, 3 do
			local t = k / 3
			local R = lerp(0.26, 0.915, t) * r
			local w = lerp(0.5, 1.1, t)
			local c = r * lerp(0.17, 0.3, t)
			ring[k + 1] = { Vector3.new(R, -c / 2 * sin(w), -c / 2 * cos(w)), Vector3.new(R, 0, r * 0.012), Vector3.new(R, c / 2 * sin(w), c / 2 * cos(w)), Vector3.new(R, 0, -r * 0.012) }
		end
		G.dazu(fan, G.aussen(G.haut(ring, true)), CFrame.Angles(0, 0, i / n * 2 * pi))
	end
	lege(s, teil, fan, { 0.24, 0.25, 0.27 }, "Metal", { art = "fan", gelenk = gelenk, nr = nr, glanz = 0.2 })
	lege(s, teil, G.drehen({ { -r * 0.42, 0.005 }, { -r * 0.25, r * 0.15 }, { 0, r * 0.27 }, { r * 0.1, r * 0.28 } }, 18), { 0.16, 0.17, 0.18 }, "Metal", { art = "fan", gelenk = gelenk, nr = nr })
	local wirbel = G.neu()
	for i = 0, 6 do
		local w = i * 0.42
		local q = r * lerp(0.05, 0.25, i / 6)
		G.dazu(wirbel, G.quader(CFrame.Angles(0, 0, w) * CFrame.new(q, 0, -r * lerp(0.4, 0.05, (i / 6) ^ 1.5)), Vector3.new(r * 0.05, r * 0.07, r * 0.04)))
	end
	lege(s, teil, wirbel, { 0.95, 0.95, 0.95 }, "SmoothPlastic", { art = "fan", gelenk = gelenk, nr = nr })
	-- Pylon
	local halb = d.spannweite / 2
	local yF = f.fluegelY + (abs(mo.x) - f.radius * 0.55) * math.tan(rad(f.vForm)) + (if d.masse > 100000 then 1.6 * (abs(mo.x) / halb) ^ 2 else 0)
	local yO = mo.y + r * 1.0
	lege(s, teil, G.quader(CFrame.new(mo.x, (yO + yF) / 2, mo.z + L * 0.42) * CFrame.Angles(-0.12, 0, 0), Vector3.new(r * 0.24, max(yF - yO, 0.2) + 0.3, L * 0.95)), GRAU, "Metal", { pbr = true })
end

local function fahrwerkBau(s: Sammler, d: Flugzeuge.Daten)
	local f = d.form
	local boden = -Flugzeuge.standhoehe(d)
	local r = f.rad
	local function rad3(x: number, z: number, art: string, gelenk: CFrame, seite: number, nr: number, breite: number, y: number?)
		-- Reifen und Felge drehen sich um die eigene Achse
		local ort = Vector3.new(x, (y or boden) + r, z)
		local achse = CFrame.new(ort)
		local q = CFrame.Angles(0, pi / 2, 0)
		local b = breite
		lege(s, "Fahrwerk", G.drehen({ { -b * 0.4, r * 0.55 }, { -b * 0.5, r * 0.8 }, { -b * 0.32, r * 0.98 }, { 0, r }, { b * 0.32, r * 0.98 }, { b * 0.5, r * 0.8 }, { b * 0.4, r * 0.55 } }, 20, q), SCHWARZ, "Rubber", { art = "rad", gelenk = gelenk:Inverse() * achse, seite = seite, nr = nr })
		local felge = G.drehen({ { -b * 0.36, 0.01 }, { -b * 0.36, r * 0.3 }, { -b * 0.42, r * 0.57 }, { b * 0.42, r * 0.57 }, { b * 0.36, r * 0.3 }, { b * 0.36, 0.01 } }, 14, q)
		for i = 1, 5 do
			G.dazu(felge, G.quader(CFrame.Angles(i / 5 * 2 * pi, 0, 0) * CFrame.new(0, r * 0.38, 0), Vector3.new(b * 0.86, r * 0.16, r * 0.1)))
		end
		lege(s, "Fahrwerk", felge, SILBER, "Metal", { art = "rad", gelenk = gelenk:Inverse() * achse, seite = seite, nr = nr })
	end
	local function lokal(m: G.Netz, gelenk: CFrame): G.Netz
		return G.dazu(G.neu(), m, gelenk:Inverse())
	end
	-- Bugrad: klappt nach vorn
	do
		local z = f.bugrad.z
		local _, _, u = M.querschnitt(d, z)
		local g = CFrame.new(0, u + 0.25, z)
		local b = if f.rumpfTyp == "klein" then 0.14 else r * 0.62
		local paar = if f.rumpfTyp == "klein" then { 0 } else { -b * 0.85, b * 0.85 }
		for i, x in paar do
			rad3(x, z, "bugrad", g, 0, i, b)
		end
		lege(s, "Fahrwerk", lokal(G.stab(Vector3.new(0, u + 0.3, z), Vector3.new(0, boden + r, z), b * 0.34, b * 0.26, 10), g), SILBER, "Metal", { art = "bugrad", gelenk = g })
		lege(s, "Fahrwerk", lokal(G.stab(Vector3.new(0, u + 0.2, z - r * 1.5), Vector3.new(0, lerp(u, boden, 0.5), z), b * 0.15, b * 0.15, 8), g), GRAU, "Metal", { art = "bugrad", gelenk = g })
		if #paar == 2 then
			lege(s, "Fahrwerk", lokal(G.stab(Vector3.new(-b * 0.9, boden + r, z), Vector3.new(b * 0.9, boden + r, z), b * 0.16, b * 0.16, 8), g), SILBER, "Metal", { art = "bugrad", gelenk = g })
			lege(s, "Fahrwerk", lokal(G.quader(CFrame.new(0, lerp(u, boden, 0.35), z - b * 0.5), Vector3.new(b * 0.9, 0.16, 0.1)), g), { 1, 0.97, 0.86 }, "Neon", { art = "bugrad", gelenk = g, nr = 9 })
		end
	end
	for _, seite in { -1, 1 } do
		local h = f.hauptrad
		local x = seite * h.x
		if f.fest then
			local g = CFrame.new(seite * 0.5, -0.5, h.z)
			lege(s, "Fahrwerk", lokal(G.stab(Vector3.new(seite * 0.45, -0.52, h.z - 0.1), Vector3.new(x - seite * 0.08, boden + r, h.z), 0.06, 0.035, 8), g), f.farbe, "Metal", { art = "hauptrad", gelenk = g, seite = seite })
			rad3(x, h.z, "hauptrad", g, seite, 1, 0.16)
		else
			local yOben = if d.id == "ATR72" then -f.hoehe + 0.35 else f.fluegelY - 0.1
			local g = CFrame.new(x, yOben, h.z)
			local b = r * 0.72
			local reihen = h.hinter
			local mitteZ = h.z
			for q = 1, reihen do
				local z = mitteZ + (q - (reihen + 1) / 2) * r * 2.35
				for i, dx in { -b * 0.8, b * 0.8 } do
					rad3(x + dx, z, "hauptrad", g, seite, (q - 1) * 2 + i, b)
				end
				lege(s, "Fahrwerk", lokal(G.stab(Vector3.new(x - b * 0.9, boden + r, z), Vector3.new(x + b * 0.9, boden + r, z), b * 0.16, b * 0.16, 8), g), SILBER, "Metal", { art = "hauptrad", gelenk = g, seite = seite })
			end
			if reihen > 1 then
				lege(s, "Fahrwerk", lokal(G.quader(CFrame.new(x, boden + r, mitteZ), Vector3.new(b * 0.4, b * 0.4, r * 2.6)), g), SILBER, "Metal", { art = "hauptrad", gelenk = g, seite = seite })
			end
			lege(s, "Fahrwerk", lokal(G.stab(Vector3.new(x, yOben, mitteZ), Vector3.new(x, boden + r, mitteZ), b * 0.36, b * 0.26, 12), g), SILBER, "Metal", { art = "hauptrad", gelenk = g, seite = seite })
			lege(s, "Fahrwerk", lokal(G.stab(Vector3.new(x - seite * r * 1.9, yOben, mitteZ), Vector3.new(x, lerp(yOben, boden, 0.55), mitteZ), b * 0.14, b * 0.14, 8), g), GRAU, "Metal", { art = "hauptrad", gelenk = g, seite = seite })
			lege(s, "Fahrwerk", lokal(G.quader(CFrame.new(x + seite * b * 0.95, lerp(yOben, boden, 0.42), mitteZ), Vector3.new(0.05, (yOben - boden) * 0.62, r * 2)), g), GRAU, "Metal", { art = "hauptrad", gelenk = g, seite = seite })
		end
	end
end

local function rumpfBau(s: Sammler, d: Flugzeuge.Daten, fein: number)
	local f = d.form
	local klein = f.rumpfTyp == "klein"
	local ende = f.bug + d.laenge * (if klein then 0.985 else 1)
	local nw = floor(16 * fein + 0.5) * 2
	local zs = {}
	local nb, nk, nh = floor(14 * fein), floor((if klein then 12 else 10) * fein), floor(12 * fein)
	for i = 0, nb do
		table.insert(zs, f.bug + f.bugLang * (i / nb) ^ 1.9)
	end
	local z1, z2 = f.bug + f.bugLang, ende - f.heckLang
	for i = 1, nk do
		table.insert(zs, lerp(z1, z2, i / nk))
	end
	for i = 1, nh do
		table.insert(zs, lerp(z2, ende, i / nh))
	end
	-- Haut in oberem (Lack) und unterem Teil (grau) gleicher Form
	local ringe = {}
	for i, z in zs do
		local r = {}
		for j = 1, nw do
			r[j] = M.haut(d, z, (j - 1) / nw * 2 * pi, 0)
		end
		ringe[i] = r
	end
	local m = G.haut(ringe, true, true)
	if G.volumen(m) < 0 then
		G.umdrehen(m)
	end
	G.normalen(m)
	G.naht(m, #ringe, nw)
	lege(s, "Rumpf", m, f.farbe, "Metal", { pbr = true, glanz = 0.12 })

	if klein then
		-- Windschutzscheibe, Seiten- und Heckfenster
		lege(s, "Rumpf", feld(d, -0.96, -0.36, rad(28), rad(152), 0.012, 5, 14), GLAS, "Glass", { glanz = 0.35, durch = 0.35 })
		for _, w in { { rad(9), rad(52) }, { rad(128), rad(171) } } do
			lege(s, "Rumpf", feld(d, -0.5, 0.35, w[1], w[2], 0.012, 4, 5), GLAS, "Glass", { glanz = 0.35, durch = 0.35 })
			lege(s, "Rumpf", feld(d, 0.45, 1.15, w[1], w[2], 0.012, 4, 5), GLAS, "Glass", { glanz = 0.35, durch = 0.35 })
		end
		for _, w in { { rad(-22), rad(-6) }, { rad(186), rad(202) } } do
			lege(s, "Rumpf", feld(d, -2.0, 5.9, w[1], w[2], 0.018, 50, 3), f.zier, "Metal", { glanz = 0.15 })
		end
		return
	end
	-- Cockpitfenster: sechs Scheiben mit Stegen
	local kante = f.bug + f.bugLang * (if f.rumpfTyp == "buckel" then 0.62 else 0.36)
	local tiefe = f.bugLang * (if f.rumpfTyp == "buckel" then 0.14 else 0.19)
	for _, w in { { 52, 88 }, { 92, 128 } } do
		lege(s, "Rumpf", feld(d, kante, kante + tiefe, rad(w[1]), rad(w[2]), 0.015, 4, 6), GLAS, "Glass", { glanz = 0.45 })
	end
	for _, w in { { 27, 50, 0 }, { 130, 153, 0 } } do
		lege(s, "Rumpf", feld(d, kante + tiefe * 0.25, kante + tiefe * 1.45, rad(w[1]), rad(w[2]), 0.015, 4, 4), GLAS, "Glass", { glanz = 0.45 })
	end
	for _, w in { { 27, 46 }, { 134, 153 } } do
		lege(s, "Rumpf", feld(d, kante + tiefe * 1.55, kante + tiefe * 2.3, rad(w[1]), rad(w[2]), 0.015, 3, 3), GLAS, "Glass", { glanz = 0.45 })
	end
	-- Fensterband
	local fb, fe = f.bug + f.bugLang * 1.15, ende - f.heckLang * 0.72
	local wF = rad(13)
	local halbH = 0.17 / f.hoehe
	if f.fenster > 0 then
		local fenster, rahmen = G.neu(), G.neu()
		for i = 0, f.fenster - 1 do
			local z = lerp(fb, fe, i / (f.fenster - 1))
			for _, w in { wF, pi - wF } do
				G.dazu(fenster, feld(d, z - 0.115, z + 0.115, w - halbH, w + halbH, 0.02, 1, 2))
				G.dazu(rahmen, feld(d, z - 0.15, z + 0.15, w - halbH * 1.25, w + halbH * 1.25, 0.01, 1, 2))
			end
		end
		lege(s, "Rumpf", rahmen, SILBER, "Metal", { glanz = 0.2 })
		lege(s, "Rumpf", fenster, GLAS, "Glass", { art = "fenster", glanz = 0.3 })
	end
	-- Tueren mit Rahmen und Griff
	local tz = if d.fracht then { fb } else { fb - 0.9, fe + 0.9 }
	for _, z in tz do
		for _, w in { rad(8), pi - rad(8) } do
			local vz = if w < 1 then 1 else -1
			lege(s, "Rumpf", feld(d, z - 0.5, z + 0.5, w - vz * 0.55 / f.hoehe * 0.9, w + vz * 0.95 / f.hoehe * 0.9, 0.012, 2, 8), { 0.5, 0.52, 0.54 }, "Metal")
			lege(s, "Rumpf", feld(d, z - 0.45, z + 0.45, w - vz * 0.5 / f.hoehe * 0.9, w + vz * 0.9 / f.hoehe * 0.9, 0.022, 2, 8), f.farbe, "Metal", { glanz = 0.12 })
			lege(s, "Rumpf", feld(d, z - 0.1, z + 0.1, w + vz * 0.35 / f.hoehe, w + vz * 0.6 / f.hoehe, 0.03, 1, 2), GLAS, "Glass", { glanz = 0.3 })
		end
	end
	if d.fracht then
		-- grosse Frachttuer hinten links
		lege(s, "Rumpf", feld(d, 11.0, 14.6, pi - rad(-6), pi - rad(44), 0.014, 5, 10), { 0.45, 0.47, 0.5 }, "Metal")
		lege(s, "Rumpf", feld(d, 11.08, 14.52, pi - rad(-4.6), pi - rad(42.6), 0.024, 5, 10), f.farbe, "Metal", { glanz = 0.12 })
	end
	-- Zierstreifen
	for _, w in { rad(-14), pi + rad(14) } do
		local b = 0.09
		lege(s, "Rumpf", feld(d, f.bug + f.bugLang * 0.55, ende - f.heckLang * 0.35, w - b, w + b, 0.035, floor(60 * fein), 2), f.zier, "Metal", { glanz = 0.15 })
	end
	-- Bauchverkleidung am Fluegel
	if f.fluegelY < 0 then
		local L = f.tiefeInnen * 0.78
		lege(s, "Rumpf", G.drehen({ { -L, 0.02 }, { -L * 0.8, f.radius * 0.5 }, { -L * 0.4, f.radius * 0.84 }, { L * 0.3, f.radius * 0.86 }, { L * 0.75, f.radius * 0.55 }, { L, 0.02 } }, 20, CFrame.new(0, -f.hoehe * 0.42, f.fluegelZ + L * 0.25)), GRAU, "Metal", { pbr = true })
	else
		lege(s, "Rumpf", G.drehen({ { -2.4, 0.02 }, { -1.6, 0.55 }, { 1.4, 0.6 }, { 2.8, 0.02 } }, 16, CFrame.new(0, f.hoehe - 0.05, f.fluegelZ)), f.farbe, "Metal", { pbr = true })
		-- Fahrwerksgondeln der Turboprop
		lege(s, "Rumpf", G.drehen({ { -2.4, 0.02 }, { -1.4, 0.55 }, { 1.4, 0.6 }, { 2.8, 0.02 } }, 14, CFrame.new(0, -f.hoehe + 0.35, 0.7) * CFrame.new(-1.15, 0, 0)), f.farbe, "Metal", { pbr = true })
		lege(s, "Rumpf", G.drehen({ { -2.4, 0.02 }, { -1.4, 0.55 }, { 1.4, 0.6 }, { 2.8, 0.02 } }, 14, CFrame.new(0, -f.hoehe + 0.35, 0.7) * CFrame.new(1.15, 0, 0)), f.farbe, "Metal", { pbr = true })
	end
	-- Antennen, Hilfsturbine
	for _, z in { f.bug + f.bugLang * 1.6, 0.5 } do
		lege(s, "Rumpf", G.quader(CFrame.new(M.haut(d, z, pi / 2, 0.12)), Vector3.new(0.04, 0.34, 0.3)), f.farbe, "Metal")
	end
	lege(s, "Rumpf", G.quader(CFrame.new(M.haut(d, -1, pi / 2, 0.05)), Vector3.new(0.2, 0.14, 0.2)), { 1, 0.05, 0.03 }, "Neon", { art = "licht", nr = 4, seite = 1 })
end

-- Alle sichtbaren Teile. fein: 0.6 (Handy) bis 1.3 (Ultra)
function M.baue(d: Flugzeuge.Daten, fein: number): { Stueck }
	local s: Sammler = { stuecke = {}, nach = {} }
	rumpfBau(s, d, fein)
	fluegelBau(s, d, -1, fein)
	fluegelBau(s, d, 1, fein)
	leitwerkBau(s, d)
	for i = 1, #d.motoren do
		motorBau(s, d, i, fein)
	end
	fahrwerkBau(s, d)
	return s.stuecke
end

-- Nur das Fahrwerk (fuer echte Modelle, die keines mitbringen)
function M.fahrwerk(d: Flugzeuge.Daten): { Stueck }
	local s: Sammler = { stuecke = {}, nach = {} }
	fahrwerkBau(s, d)
	return s.stuecke
end

-- Grobe Kollisionskoerper fuer den Server: {teil, Groesse, Lage} in Metern
function M.koerper(d: Flugzeuge.Daten): { { any } }
	local f = d.form
	local k = {}
	local halb = d.spannweite / 2
	local klein = f.rumpfTyp == "klein"
	local rumpfVorn = f.bug + (if klein then 0.2 else f.bugLang * 0.45)
	local rumpfHinten = f.bug + d.laenge - f.heckLang * 0.8
	table.insert(k, { "Rumpf", Vector3.new(f.radius * 1.5, f.hoehe * 1.55, rumpfHinten - rumpfVorn), CFrame.new(0, 0, (rumpfVorn + rumpfHinten) / 2) })
	if not klein then
		table.insert(k, { "Rumpf", Vector3.new(f.radius, f.hoehe, f.bugLang * 0.55), CFrame.new(0, -f.hoehe * 0.12, f.bug + f.bugLang * 0.3) })
	end
	local pf = math.tan(rad(d.pfeilung))
	for _, s in { -1, 1 } do
		local teil = if s < 0 then "FluegelL" else "FluegelR"
		for i = 0, 2 do
			local x0, x1 = lerp(f.radius * 0.8, halb, i / 3), lerp(f.radius * 0.8, halb, (i + 1) / 3)
			local x = (x0 + x1) / 2
			local c = lerp(f.tiefeInnen, f.tiefeAussen, ((i + 0.5) / 3) ^ 0.7)
			table.insert(k, { teil, Vector3.new(x1 - x0, max(c * 0.1, 0.2), c * 0.8), CFrame.new(s * x, f.fluegelY + x * math.tan(rad(f.vForm)), f.fluegelZ + (x - halb * 0.4) * pf + c * 0.05) })
		end
	end
	local ende = f.bug + d.laenge
	table.insert(k, { "Leitwerk", Vector3.new(f.radius * 0.8, f.hoehe * 0.9, f.heckLang * 0.7), CFrame.new(0, f.hoehe * 0.35, ende - f.heckLang * 0.4) })
	table.insert(k, { "Leitwerk", Vector3.new(0.25, f.slwHoehe * 0.95, f.slwTiefe * 0.8), CFrame.new(0, f.hoehe * 0.6 + f.slwHoehe * 0.5, ende - f.slwTiefe * 0.5) })
	table.insert(k, { "Leitwerk", Vector3.new(f.hlwSpann, 0.25, f.hlwTiefe * 0.8), CFrame.new(0, if f.leitwerkTyp == "T" then f.hoehe * 0.9 + f.slwHoehe else f.hoehe * 0.35, ende - f.hlwTiefe * 0.4) })
	for i, m in d.motoren do
		local g = if d.propeller then (if klein then 0.6 else 1) else m.d * 1.1
		table.insert(k, { "Motor" .. i, Vector3.new(g, g, m.l), CFrame.new(m.x, m.y, if klein then m.z + 0.3 else m.z) })
	end
	return k
end

return M
