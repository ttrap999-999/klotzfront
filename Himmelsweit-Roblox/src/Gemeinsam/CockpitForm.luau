--!strict
--!native
-- Prozedurales Cockpit. Ursprung = Augen des Piloten, Meter, -Z = vorn.
local G = require(script.Parent.Geometrie)
local Flugzeuge = require(script.Parent.Flugzeuge)
local V = Vector3.new
local rad, pi = math.rad, math.pi

-- art: schub1..4, umkehr1..4, klappe, stoer, trimm, park, fahrwerk, horn, saeule, stick, pedalL, pedalR, knopf_*, taste_*
export type Teil = { netz: G.Netz, farbe: { number }, stoff: string, glanz: number, art: string?, klick: string?, gelenk: CFrame }
export type Schirm = { name: string, lage: CFrame, groesse: Vector2 }

local M = {}

function M.baue(d: Flugzeuge.Daten): ({ Teil }, { Schirm })
	local teile: { Teil } = {}
	local nach: { [string]: Teil } = {}
	local schirme: { Schirm } = {}
	local airbus = d.sidestick
	local WAND = if airbus then { 0.42, 0.47, 0.52 } else { 0.47, 0.42, 0.35 }
	local BRETT = if airbus then { 0.24, 0.31, 0.37 } else { 0.3, 0.27, 0.23 }
	local SCHWARZ, GRAU, HELL, METALL = { 0.03, 0.03, 0.035 }, { 0.2, 0.21, 0.22 }, { 0.72, 0.72, 0.7 }, { 0.6, 0.61, 0.63 }

	local function lege(netz: G.Netz, farbe: { number }, stoff: string?, art: string?, gelenk: CFrame?, klick: string?)
		local s = stoff or "SmoothPlastic"
		local k = table.concat({ farbe[1], farbe[2], farbe[3], s, art or "", klick or "" }, "|")
		local da = nach[k]
		if da then
			G.dazu(da.netz, netz)
			return
		end
		local t: Teil = { netz = G.dazu(G.neu(), netz), farbe = farbe, stoff = s, glanz = if s == "Metal" then 0.15 else 0, art = art, klick = klick, gelenk = gelenk or CFrame.identity }
		nach[k] = t
		table.insert(teile, t)
	end
	local function box(x: number, y: number, z: number, a: number, b: number, c: number): G.Netz
		return G.quader(CFrame.new(x, y, z), V(a, b, c))
	end
	local function schirm(name: string, lage: CFrame, b: number, h: number)
		table.insert(schirme, { name = name, lage = lage, groesse = Vector2.new(b, h) })
		-- Rahmen um den Bildschirm
		local r = 0.012
		for _, q in { { 0, h / 2 + r / 2, b + 2 * r, r }, { 0, -h / 2 - r / 2, b + 2 * r, r }, { -b / 2 - r / 2, 0, r, h }, { b / 2 + r / 2, 0, r, h } } do
			lege(G.quader(lage * CFrame.new(q[1], q[2], 0.006), V(q[3], q[4], 0.02)), SCHWARZ)
		end
	end
	-- runder Drehknopf, Achse zum Piloten; dreht sich um seine Z-Achse
	local function drehknopf(name: string, lage: CFrame, r: number)
		lege(G.drehen({ { -0.002, 0 }, { 0.03, 0 }, { 0.03, r * 0.85 }, { 0.026, r }, { 0, r } }, 14), GRAU, nil, "knopf_" .. name, lage, name)
		lege(box(0, r * 0.55, 0.031, 0.004, r * 0.7, 0.002), HELL, nil, "knopf_" .. name, lage, name)
	end
	local function taste(name: string, lage: CFrame, b: number, h: number)
		lege(G.quader(CFrame.new(0, 0, 0.005), V(b, h, 0.014)), GRAU, nil, "taste_" .. name, lage, name)
		lege(G.quader(CFrame.new(0, h * 0.22, 0.0125), V(b * 0.6, h * 0.14, 0.002)), { 0.25, 1, 0.35 }, "Neon", "lampe_" .. name, lage, name)
	end
	local function kipp(name: string, lage: CFrame)
		lege(G.stab(V(0, 0, 0), V(0, 0, 0.028), 0.0045, 0.006, 8), METALL, "Metal", "kipp_" .. name, lage, name)
		lege(G.drehen({ { 0.004, 0.0 }, { 0.004, 0.011 }, { -0.002, 0.011 } }, 10, lage), SCHWARZ)
	end

	if not d.glas then
		-- ==== Cessna 172: Uhreninstrumente ====
		local zP = -0.72
		local cx = 0.28
		local B = 1.08
		lege(box(cx, -0.36, zP - 0.03, B, 0.36, 0.05), { 0.13, 0.13, 0.14 })
		lege(box(cx, -0.16, zP - 0.02, B + 0.03, 0.035, 0.24), SCHWARZ, "Fabric")
		lege(box(cx, -0.63, zP - 0.02, B, 0.18, 0.06), { 0.2, 0.2, 0.21 })
		schirm("uhren", CFrame.new(-0.01, -0.35, zP), 0.42, 0.28)
		schirm("motor", CFrame.new(0.36, -0.35, zP), 0.26, 0.28)
		schirm("navi", CFrame.new(0.65, -0.33, zP), 0.22, 0.24)
		lege(box(cx, -0.68, -1.0, 1.15, 0.7, 0.04), { 0.1, 0.1, 0.11 })
		-- Steuerhoerner
		for i, x in { 0, 0.56 } do
			local g = CFrame.new(x, -0.44, zP)
			lege(G.stab(V(0, 0, 0), V(0, 0, 0.24), 0.012, 0.012, 10), METALL, "Metal", "horn", g)
			local art = "horn"
			local h = if i == 1 then art else "horn2"
			local gg = g
			if i == 2 then
				lege(G.stab(V(0, 0, 0), V(0, 0, 0.24), 0.012, 0.012, 10), METALL, "Metal", h, gg)
			end
			lege(box(0, 0, 0.245, 0.26, 0.032, 0.026), SCHWARZ, nil, h, gg)
			lege(box(-0.13, 0.045, 0.245, 0.028, 0.13, 0.028), SCHWARZ, nil, h, gg)
			lege(box(0.13, 0.045, 0.245, 0.028, 0.13, 0.028), SCHWARZ, nil, h, gg)
		end
		-- Schub (schwarz), Gemisch (rot), Klappenhebel, Parkbremse
		local gs = CFrame.new(0.27, -0.59, zP + 0.01)
		lege(G.stab(V(0, 0, 0), V(0, 0, 0.1), 0.006, 0.006, 8), METALL, "Metal", "zug", gs, "schub")
		lege(G.stab(V(0, 0, 0.1), V(0, 0, 0.125), 0.024, 0.02, 14), SCHWARZ, nil, "zug", gs, "schub")
		local gm = CFrame.new(0.35, -0.59, zP + 0.01)
		lege(G.stab(V(0, 0, 0), V(0, 0, 0.05), 0.006, 0.006, 8), METALL, "Metal", "gemisch", gm, "motor")
		lege(G.stab(V(0, 0, 0.05), V(0, 0, 0.075), 0.022, 0.018, 8), { 0.75, 0.04, 0.03 }, nil, "gemisch", gm, "motor")
		local gk = CFrame.new(0.48, -0.57, zP + 0.012)
		lege(box(0.48, -0.6, zP + 0.012, 0.012, 0.1, 0.006), SCHWARZ)
		lege(box(0, 0, 0.025, 0.05, 0.016, 0.05), HELL, nil, "klappenschalter", gk, "klappen")
		-- Trimmrad
		lege(G.drehen({ { -0.014, 0.05 }, { -0.014, 0.065 }, { 0.014, 0.065 }, { 0.014, 0.05 } }, 24, CFrame.Angles(0, pi / 2, 0)), SCHWARZ, nil, "trimm", CFrame.new(0.27, -0.72, zP + 0.06), "trimmung")
		-- Schalterreihe
		for i, n in { "motor", "licht", "park" } do
			kipp(n, CFrame.new(-0.2 + i * 0.07, -0.61, zP + 0.012))
		end
		for i, n in { "ap", "tempomat", "kurs", "hoehe", "nav", "anflug" } do
			taste(n, CFrame.new(0.555 + ((i - 1) % 3) * 0.065, -0.5 - math.floor((i - 1) / 3) * 0.035, zP), 0.055, 0.026)
		end
		drehknopf("zFahrt", CFrame.new(0.56, -0.6, zP + 0.012), 0.014)
		drehknopf("zKurs", CFrame.new(0.63, -0.6, zP + 0.012), 0.014)
		drehknopf("zHoehe", CFrame.new(0.7, -0.6, zP + 0.012), 0.014)
		lege(box(cx, -0.72, -1.02, 1.25, 0.9, 0.05), GRAU) -- Brandschott hinter den Pedalen
		-- Rahmen: Dachholme, Tueren, Boden
		for _, s in { -1, 1 } do
			local x = cx + s * 0.56
			lege(G.stab(V(x, -0.16, -0.9), V(x * 1 - s * 0.03, 0.3, -0.35), 0.025, 0.025, 8), WAND)
			lege(box(x, -0.57, -0.15, 0.05, 0.82, 1.75), WAND)
			lege(box(x, 0.02, 0.42, 0.045, 0.6, 0.07), WAND)
			lege(box(x - s * 0.03, -0.3, 0.05, 0.05, 0.04, 0.5), SCHWARZ)
		end
		lege(box(cx, 0.36, 0.25, 1.15, 0.05, 1.3), { 0.75, 0.73, 0.68 }, "Fabric")
		lege(box(cx, -0.95, -0.15, 1.2, 0.05, 2), { 0.16, 0.16, 0.17 }, "Fabric")
		lege(box(cx, -0.35, 1.45, 1.15, 1.4, 0.05), WAND, "Fabric")
		for _, x in { 0, 0.56 } do
			lege(box(x, -0.72, 0.12, 0.44, 0.12, 0.46), { 0.3, 0.2, 0.13 }, "Leather")
			lege(G.quader(CFrame.new(x, -0.38, 0.38) * CFrame.Angles(0.15, 0, 0), V(0.42, 0.6, 0.1)), { 0.3, 0.2, 0.13 }, "Leather")
			for s = -1, 1, 2 do
				lege(box(0, 0, 0, 0.09, 0.13, 0.025), METALL, "Metal", (if s < 0 then "pedalL" else "pedalR") .. (if x > 0 then "2" else ""), CFrame.new(x + s * 0.09, -0.9, -0.88))
			end
		end
		return teile, schirme
	end

	-- ==== Verkehrsflugzeug ====
	local cx = -d.form.cockpit.x
	lege(box(cx, -0.75, -1.2, 2.3, 1.02, 0.05), GRAU) -- Wand im Fussraum
	local gross = d.masse > 100000
	local kipp0 = CFrame.Angles(rad(-14), 0, 0)
	local brett = CFrame.new(cx, -0.5, -0.92) * kipp0
	lege(G.quader(brett * CFrame.new(0, 0, -0.03), V(2.16, 0.46, 0.05)), BRETT)
	-- Blendschutz mit Autopilot-Bedienteil
	lege(G.quader(CFrame.new(cx, -0.235, -0.95), V(2.2, 0.03, 0.42)), SCHWARZ, "Fabric")
	local fcu = CFrame.new(cx, -0.165, -0.8) * CFrame.Angles(rad(-8), 0, 0)
	lege(G.quader(fcu * CFrame.new(0, 0, -0.06), V(0.86, 0.13, 0.12)), GRAU)
	schirm("fcu", fcu * CFrame.new(0, 0.036, 0.001), 0.78, 0.036)
	for i, n in { "zFahrt", "zKurs", "zHoehe", "zVs" } do
		drehknopf(n, fcu * CFrame.new(-0.31 + (i - 1) * 0.205, -0.005, 0), 0.017)
	end
	for i, n in { "tempomat", "kurs", "nav", "ap", "anflug", "hoehe" } do
		taste(n, fcu * CFrame.new(-0.3 + (i - 1) * 0.12, -0.045, 0), 0.05, 0.024)
	end
	local b = 0.27
	schirm("pfd", brett * CFrame.new(-cx - 0.17, 0.03, 0), b, b)
	schirm("nd", brett * CFrame.new(-cx + 0.14, 0.03, 0), b, b)
	schirm("ecam", brett * CFrame.new(-0.02, 0.04, 0), 0.25, b)
	schirm("nd2", brett * CFrame.new(cx - 0.14, 0.03, 0), b, b)
	schirm("pfd2", brett * CFrame.new(cx + 0.17, 0.03, 0), b, b)
	-- Fahrwerkhebel
	local gf = brett * CFrame.new(0.185, 0.03, 0)
	lege(G.quader(gf * CFrame.new(0, 0, -0.002), V(0.045, 0.2, 0.008)), SCHWARZ)
	lege(G.stab(V(0, 0, 0), V(0, 0, 0.055), 0.006, 0.006, 8), METALL, "Metal", "fahrwerk", gf, "fahrwerk")
	lege(G.drehen({ { -0.013, 0.004 }, { -0.013, 0.022 }, { 0.013, 0.022 }, { 0.013, 0.004 } }, 16, CFrame.new(0, 0, 0.062) * CFrame.Angles(0, pi / 2, 0)), HELL, nil, "fahrwerk", gf, "fahrwerk")
	for i = -1, 1 do
		lege(G.quader(gf * CFrame.new(i * 0.016, 0.118, 0.002), V(0.012, 0.012, 0.006)), { 0.1, 1, 0.25 }, "Neon", "lampe_rad", CFrame.identity)
	end
	-- Mittelkonsole
	local ky = -0.7
	lege(box(cx, ky - 0.2, -0.36, 0.44, 0.4, 1.0), GRAU)
	lege(G.quader(CFrame.new(cx, -0.71, -0.86) * CFrame.Angles(rad(-38), 0, 0), V(0.44, 0.3, 0.04)), GRAU)
	schirm("ecam2", CFrame.new(cx, -0.71, -0.86) * CFrame.Angles(rad(-38), 0, 0) * CFrame.new(0, 0, 0.0215), 0.25, 0.22)
	local nM = #d.motoren
	for i = 1, nM do
		local x = cx + (i - (nM + 1) / 2) * (if nM > 2 then 0.036 else 0.055)
		local g = CFrame.new(x, ky, -0.47)
		lege(box(x, ky + 0.002, -0.47, 0.008, 0.004, 0.22), SCHWARZ)
		lege(box(0, 0.06, 0, 0.012, 0.12, 0.022), METALL, "Metal", "schub" .. i, g, "schub")
		lege(G.quader(CFrame.new(0, 0.125, 0.004), V(if nM > 2 then 0.03 else 0.044, 0.03, 0.045)), HELL, nil, "schub" .. i, g, "schub")
		lege(box(0, 0.095, -0.028, 0.018, 0.045, 0.012), GRAU, nil, "umkehr" .. i, g, "umkehr")
	end
	local gs = CFrame.new(cx - 0.15, ky, -0.47)
	lege(box(cx - 0.15, ky + 0.002, -0.47, 0.01, 0.004, 0.2), SCHWARZ)
	lege(box(0, 0.05, 0, 0.012, 0.1, 0.02), METALL, "Metal", "stoer", gs, "stoerklappen")
	lege(box(0, 0.1, 0, 0.045, 0.02, 0.028), GRAU, nil, "stoer", gs, "stoerklappen")
	local gk = CFrame.new(cx + 0.15, ky, -0.47)
	lege(box(cx + 0.15, ky + 0.002, -0.47, 0.01, 0.004, 0.2), SCHWARZ)
	lege(box(0, 0.05, 0, 0.012, 0.1, 0.02), METALL, "Metal", "klappe", gk, "klappen")
	lege(G.quader(CFrame.new(0, 0.105, 0), V(0.05, 0.022, 0.03)), HELL, nil, "klappe", gk, "klappen")
	for s = -1, 1, 2 do
		local g = CFrame.new(cx + s * 0.105, ky - 0.02, -0.5)
		lege(G.drehen({ { -0.012, 0.09 }, { -0.012, 0.115 }, { 0.012, 0.115 }, { 0.012, 0.09 } }, 26, CFrame.Angles(0, pi / 2, 0)), SCHWARZ, nil, "trimm" .. (if s > 0 then "2" else ""), g, "trimmung")
		for i = 0, 3 do
			lege(G.quader(CFrame.Angles(i * pi / 2, 0, 0) * CFrame.new(0, 0.1155, 0), V(0.02, 0.002, 0.012)), HELL, nil, "trimm" .. (if s > 0 then "2" else ""), g, "trimmung")
		end
	end
	local gp = CFrame.new(cx - 0.12, ky + 0.002, -0.2)
	lege(box(0, 0.02, 0, 0.055, 0.03, 0.02), { 0.8, 0.12, 0.05 }, nil, "park", gp, "park")
	-- Funk- und Tastenfelder auf der Konsole
	for r = 0, 3 do
		for q = 0, 5 do
			lege(box(cx - 0.05 + q * 0.03, ky + 0.004, -0.24 + r * 0.045, 0.018, 0.01, 0.026), if (r + q) % 4 == 0 then HELL else SCHWARZ)
		end
	end
	for s = -1, 1, 2 do
		-- Bordrechner
		lege(box(cx + s * 0.13, ky + 0.006, 0.02, 0.14, 0.012, 0.2), BRETT)
		for r = 0, 4 do
			for q = 0, 4 do
				lege(box(cx + s * 0.13 - 0.048 + q * 0.024, ky + 0.014, 0.0 + r * 0.021, 0.015, 0.006, 0.013), HELL)
			end
		end
	end
	-- Steuerung
	for i, x in { 0, 2 * cx } do
		local zusatz = if i == 1 then "" else "2"
		if airbus then
			local xs = x + (if i == 1 then -0.4 else 0.4)
			lege(box(xs, -0.62, -0.34, 0.2, 0.12, 0.5), BRETT)
			local g = CFrame.new(xs, -0.56, -0.42)
			lege(G.drehen({ { 0, 0.045 }, { 0.03, 0.03 }, { 0.05, 0.016 } }, 14, CFrame.Angles(-pi / 2, 0, 0)), SCHWARZ, "Rubber", "stick" .. zusatz, g)
			lege(G.stab(V(0, 0.03, 0), V(0, 0.15, -0.01), 0.018, 0.023, 12), SCHWARZ, nil, "stick" .. zusatz, g)
			lege(box(0, 0.155, -0.02, 0.012, 0.012, 0.02), { 0.85, 0.05, 0.03 }, nil, "stick" .. zusatz, g)
			lege(G.quader(CFrame.new(x, -0.63, -0.62) * CFrame.Angles(rad(-15), 0, 0), V(0.5, 0.012, 0.26)), GRAU) -- Klapptisch
		else
			local g = CFrame.new(x, -1.15, -0.55)
			lege(G.stab(V(0, 0, 0), V(0, 0.66, 0.05), 0.03, 0.024, 12), GRAU, nil, "saeule" .. zusatz, g)
			local h = CFrame.new(x, -0.47, -0.5)
			lege(box(0, 0, 0.02, 0.1, 0.07, 0.045), GRAU, nil, "horn" .. zusatz, h)
			for s = -1, 1, 2 do
				lege(G.stab(V(s * 0.04, 0, 0.02), V(s * 0.15, -0.015, 0.02), 0.014, 0.014, 8), SCHWARZ, nil, "horn" .. zusatz, h)
				lege(G.stab(V(s * 0.15, -0.03, 0.02), V(s * 0.165, 0.11, 0.025), 0.017, 0.015, 10), SCHWARZ, nil, "horn" .. zusatz, h)
			end
		end
		for s = -1, 1, 2 do
			lege(box(0, 0, 0, 0.11, 0.14, 0.03), METALL, "Metal", (if s < 0 then "pedalL" else "pedalR") .. zusatz, CFrame.new(x + s * 0.12, -1.08, -0.98))
		end
		-- Sitz
		lege(box(x, -0.78, 0.12, 0.48, 0.12, 0.48), { 0.13, 0.15, 0.2 }, "Fabric")
		lege(G.quader(CFrame.new(x, -0.38, 0.4) * CFrame.Angles(0.12, 0, 0), V(0.46, 0.72, 0.11)), { 0.13, 0.15, 0.2 }, "Fabric")
		lege(box(x, 0.02, 0.45, 0.26, 0.15, 0.09), { 0.13, 0.15, 0.2 }, "Leather")
		lege(box(x, -1.0, 0.12, 0.3, 0.34, 0.36), GRAU, "Metal")
	end
	-- Fensterholme, Seitenwaende, Dach
	local wx = if gross then 1.24 else 1.12
	lege(G.stab(V(cx, -0.22, -1.25), V(cx, 0.4, -0.62), 0.032, 0.036, 8), WAND)
	for s = -1, 1, 2 do
		lege(G.stab(V(cx + s * 0.78, -0.22, -1.08), V(cx + s * 0.6, 0.4, -0.52), 0.036, 0.04, 8), WAND)
		lege(G.stab(V(cx + s * (wx - 0.02), -0.2, -0.45), V(cx + s * 0.86, 0.4, -0.2), 0.04, 0.045, 8), WAND)
		lege(G.stab(V(cx + s * wx, -0.2, 0.1), V(cx + s * 0.88, 0.4, 0.12), 0.05, 0.05, 8), WAND)
		lege(box(cx + s * wx, -0.72, -0.1, 0.06, 1.0, 2.1), WAND)
		lege(G.quader(CFrame.new(cx + s * (wx - 0.04), -0.21, -0.4), V(0.16, 0.05, 1.5)), GRAU)
		lege(G.quader(CFrame.new(cx + s * (wx - 0.1), 0.1, 0.62) * CFrame.Angles(0, 0, s * 0.3), V(0.05, 0.75, 1.0)), WAND)
	end
	lege(box(cx, 0.44, 0.35, 1.8, 0.06, 1.5), WAND)
	lege(G.quader(CFrame.new(cx, 0.42, -0.5) * CFrame.Angles(rad(8), 0, 0), V(1.5, 0.05, 0.3)), WAND)
	lege(box(cx, -1.2, -0.1, 2.3, 0.06, 2.3), { 0.12, 0.13, 0.15 }, "Fabric")
	lege(box(cx, -0.4, 1.1, 2.4, 1.8, 0.06), WAND)
	lege(box(cx, -0.45, 1.06, 0.7, 1.5, 0.03), { 0.33, 0.35, 0.37 })
	-- Deckenbedienfeld
	local dach = CFrame.new(cx, 0.375, -0.3) * CFrame.Angles(rad(72), 0, 0)
	lege(G.quader(dach * CFrame.new(0, -0.05, -0.02), V(0.62, 0.62, 0.035)), BRETT)
	for r = 0, 5 do
		for q = 0, 6 do
			local g = dach * CFrame.new(-0.24 + q * 0.08, 0.2 - r * 0.095, 0)
			if r == 5 and (q == 1 or q == 2 or q == 4 or q == 5) then
				continue
			end
			if (r * 7 + q * 3) % 5 == 0 then
				lege(G.quader(g, V(0.034, 0.034, 0.012)), SCHWARZ)
				lege(G.quader(g * CFrame.new(0, 0.006, 0.0066), V(0.02, 0.005, 0.002)), if q % 2 == 0 then { 0.9, 0.9, 1 } else { 0.2, 0.8, 1 }, "Neon")
			elseif (r + q) % 3 == 0 then
				lege(G.drehen({ { 0.018, 0 }, { 0.018, 0.013 }, { 0, 0.015 } }, 10, g), SCHWARZ)
			else
				lege(G.stab(g.Position, (g * CFrame.new(0, 0.006, 0.026)).Position, 0.004, 0.005, 6), METALL, "Metal")
			end
		end
	end
	for i, n in { "motor", "licht", "blitz", "regen" } do
		kipp(n, dach * CFrame.new(({ -0.16, -0.08, 0.08, 0.16 })[i], 0.2 - 5 * 0.095, 0))
	end
	-- Kompass am Mittelholm
	lege(box(cx, 0.33, -0.66, 0.07, 0.06, 0.05), SCHWARZ)
	return teile, schirme
end

return M
