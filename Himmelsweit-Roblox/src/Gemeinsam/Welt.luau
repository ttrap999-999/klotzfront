--!strict
--!native
-- Die Spielwelt als Formel: Hoehe an jedem Punkt, Flughaefen, Stadt. Server und Clients rechnen damit das Gleiche.
local Konfig = require(script.Parent.Konfig)
local W = {}
local noise, abs, min, max, clamp, sqrt, rad, sin, cos = math.noise, math.abs, math.min, math.max, math.clamp, math.sqrt, math.rad, math.sin, math.cos

export type Flughafen = { id: string, name: string, x: number, z: number, hoehe: number, kurs: number, frequenz: string }

W.BAHN_LAENGE = 5100
W.BAHN_BREITE = 150
W.BELAG = 0.4 -- Oberkante des Belags ueber dem Gelaende
W.MEERESGRUND = -40

W.Inseln = {
	{ name = "Himmelsinsel", x = 0, z = 0, r = 5300, berg = 420, saat = 3.7 },
	{ name = "Sonneninsel", x = 20000, z = 9000, r = 4300, berg = 160, saat = 11.3 },
	{ name = "Nordkap", x = -9000, z = -22000, r = 5000, berg = 1050, saat = 27.9 },
	{ name = "Leuchtturminsel", x = 9800, z = 1800, r = 620, berg = 60, saat = 41.2 },
	{ name = "Robbenfels", x = -6200, z = -9800, r = 760, berg = 190, saat = 55.5 },
	{ name = "Palmeninsel", x = 13500, z = 12500, r = 900, berg = 40, saat = 63.1 },
	{ name = "Vulkaninsel", x = 8200, z = -14500, r = 1700, berg = 640, saat = 71.8 },
}

W.Flughaefen = {
	{ id = "HIM", name = "Himmelsweit Zentral", x = 600, z = 0, hoehe = 24, kurs = 10, frequenz = "118.300" },
	{ id = "SON", name = "Sonneninsel", x = 20000, z = 9000, hoehe = 16, kurs = 60, frequenz = "119.700" },
	{ id = "NOR", name = "Nordkap", x = -8600, z = -21400, hoehe = 40, kurs = 150, frequenz = "121.100" },
} :: { Flughafen }

W.FlughafenNach = {} :: { [string]: Flughafen }
for _, f in W.Flughaefen do
	W.FlughafenNach[f.id] = f
end

W.Stadt = { x = -2350, z = 200, breite = 2300, laenge = 3000, hoehe = 20, raster = 230 }

local function glatt(a: number, b: number, x: number): number
	local t = clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
W.glatt = glatt

-- Weltpunkt im System des Flughafens: x quer (Terminal bei +x), z laengs der Bahn
function W.lokal(f: Flughafen, x: number, z: number): (number, number)
	local a = rad(f.kurs)
	local dx, dz = x - f.x, z - f.z
	return dx * cos(a) + dz * sin(a), -dx * sin(a) + dz * cos(a)
end

function W.rahmen(f: Flughafen): CFrame
	return CFrame.new(f.x, f.hoehe, f.z) * CFrame.Angles(0, -rad(f.kurs), 0)
end

-- 1 auf dem Flughafengelaende, 0 weit daneben
local function flach(f: Flughafen, x: number, z: number): number
	local lx, lz = W.lokal(f, x, z)
	local dx = max(-330 - lx, lx - 1330, 0)
	local dz = max(abs(lz) - 2950, 0)
	return 1 - glatt(0, 420, sqrt(dx * dx + dz * dz))
end

function W.flughafenBei(x: number, z: number, rand: number?): Flughafen?
	for _, f in W.Flughaefen do
		local lx, lz = W.lokal(f, x, z)
		local r = rand or 0
		if lx > -330 - r and lx < 1330 + r and abs(lz) < 2950 + r then
			return f
		end
	end
	return nil
end

function W.inStadt(x: number, z: number, rand: number): boolean
	local s = W.Stadt
	return abs(x - s.x) < s.breite / 2 + rand and abs(z - s.z) < s.laenge / 2 + rand
end

-- Gelaendehoehe in Studs (Meeresspiegel = 0)
function W.hoehe(x: number, z: number): number
	local h = W.MEERESGRUND
	for _, i in W.Inseln do
		local dx, dz = x - i.x, z - i.z
		local r = i.r
		local dd = dx * dx + dz * dz
		if dd < (r * 1.35) ^ 2 then
			local s = i.saat
			local gross = r > 3000
			local f = if gross then 1 / 2600 else 1 / (r * 0.7)
			local rand = noise(x * f, z * f, s) * 0.24 + noise(x * f * 3.1, z * f * 3.1, s + 9) * 0.08
			local k = 1 - sqrt(dd) / r + rand * (if gross then 1.15 else 1)
			if k > -0.14 then
				local e: number
				if k < 0.03 then
					e = W.MEERESGRUND + (k + 0.14) / 0.17 * (5 - W.MEERESGRUND)
				else
					local innen = glatt(0.03, 0.3, k)
					e = 5 + innen * 16 + innen * (noise(x / 620, z / 620, s) * 22 + noise(x / 170, z / 170, s) * 5)
					-- Bergkaemme
					local g = 1 / (if gross then 2100 else r * 0.9)
					local kamm = (1 - abs(noise(x * g + 5, z * g, s + 3)) * 2.3) * 0.72 + (1 - abs(noise(x * g * 2.7, z * g * 2.7, s + 5)) * 2) * 0.22 + noise(x * g * 7, z * g * 7, s + 7) * 0.12
					local hoch = max(kamm - 0.25, 0) ^ 1.35 * glatt(0.12, 0.5, k) * i.berg * 1.55
					if i.name == "Vulkaninsel" then
						local d = sqrt(dd) / r
						hoch = i.berg * max(1 - d * 1.35, 0) ^ 1.25 * (1 + noise(x / 240, z / 240, s) * 0.25)
						if d < 0.13 then
							hoch = min(hoch, i.berg * (0.52 + d * 2.2))
						end
					end
					-- An- und Abflugschneise frei halten
					for _, a in W.Flughaefen do
						local lx, lz = W.lokal(a, x, z)
						if abs(lz) < 9000 and abs(lx) < 3600 then
							hoch *= glatt(900, 2500, abs(lx - 350))
						end
					end
					e += hoch
				end
				h = max(h, e)
			end
		end
	end
	if h > W.MEERESGRUND then
		for _, a in W.Flughaefen do
			local t = flach(a, x, z)
			if t > 0 then
				h += (a.hoehe - h) * t
			end
		end
		local s = W.Stadt
		local dx, dz = max(abs(x - s.x) - s.breite / 2, 0), max(abs(z - s.z) - s.laenge / 2, 0)
		local t = 1 - glatt(0, 350, sqrt(dx * dx + dz * dz))
		if t > 0 then
			h += (s.hoehe - h) * t
		end
	end
	return h
end

-- Boden fuer die Flugphysik: Belag, Gelaende oder Wasser
function W.boden(x: number, z: number): number
	local f = W.flughafenBei(x, z)
	if f then
		return f.hoehe + W.BELAG
	end
	return max(W.hoehe(x, z), 0)
end

-- Landeschwelle in Metern; ende 1 = Landung in Richtung kurs, 2 = Gegenrichtung
function W.bahn(f: Flughafen, ende: number): any
	local kurs = if ende == 1 then f.kurs else (f.kurs + 180) % 360
	local S = Konfig.STUD
	local rx, rz = sin(rad(kurs)), -cos(rad(kurs))
	local h = W.BAHN_LAENGE / 2
	return { x = (f.x - rx * h) / S, z = (f.z - rz * h) / S, h = (f.hoehe + W.BELAG) / S, kurs = kurs, laenge = W.BAHN_LAENGE / S }
end

-- Bahnende mit Gegenwind
function W.besteBahn(f: Flughafen, wind: Vector3): number
	local rx, rz = sin(rad(f.kurs)), -cos(rad(f.kurs))
	return if wind.X * rx + wind.Z * rz <= 0 then 1 else 2
end

function W.bahnName(f: Flughafen, ende: number): string
	local k = if ende == 1 then f.kurs else (f.kurs + 180) % 360
	local n = math.floor(k / 10 + 0.5)
	return string.format("%02d", if n == 0 then 36 else n)
end

W.PARKPLAETZE = 8
-- Startlage (Lage am Boden) auf der Bahn oder einem Parkplatz
function W.startlage(f: Flughafen, platz: number, ende: number): CFrame
	local r = W.rahmen(f) * CFrame.new(0, W.BELAG, 0)
	if platz == 0 then
		return r * CFrame.Angles(0, if ende == 1 then 0 else math.pi, 0) * CFrame.new(0, 0, W.BAHN_LAENGE / 2 - 130)
	end
	return r * CFrame.new(760, 0, (platz - (W.PARKPLAETZE + 1) / 2) * 265) * CFrame.Angles(0, math.pi / 2, 0)
end

function W.hangar(f: Flughafen): Vector3
	return (W.rahmen(f) * CFrame.new(980, 0, 1750)).Position
end

-- Gebaeude der Stadt (Welt-Mittelpunkt, Grundflaeche, Hoehe, Bauart); immer gleich
function W.gebaeude(): { { x: number, z: number, b: number, t: number, h: number, art: number } }
	local s = W.Stadt
	local liste = {}
	local nx, nz = math.floor(s.breite / s.raster), math.floor(s.laenge / s.raster)
	for i = 1, nx do
		for j = 1, nz do
			local x = s.x + (i - (nx + 1) / 2) * s.raster
			local z = s.z + (j - (nz + 1) / 2) * s.raster
			local n = noise(i * 0.37 + 0.5, j * 0.41 + 0.2, 8.8)
			local mitte = 1 - min(sqrt(((x - s.x) / s.breite * 2) ^ 2 + ((z - s.z) / s.laenge * 2) ^ 2), 1)
			local park = (i * 7 + j * 13) % 17 == 0
			if not park then
				local art = 1 + (i * 5 + j * 3) % 4
				local stufe = clamp(math.floor((mitte * 1.1 + n * 0.8) * 6) + 1, 1, 6)
				table.insert(liste, { x = x, z = z, b = 120, t = 120, h = ({ 45, 75, 120, 190, 290, 420 })[stufe], art = art })
			end
		end
	end
	return liste
end

return W
