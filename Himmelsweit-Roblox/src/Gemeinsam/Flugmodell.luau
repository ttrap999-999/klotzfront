--!strict
--!native
-- Flugphysik in SI-Einheiten: Auftrieb und Widerstand je Fluegel und Leitwerk, Stroemungsabriss, Schub, Gewicht, Wind, Fahrwerk.
-- Rechnet ohne Roblox-Dienste und laesst sich deshalb automatisch testen.
local Konfig = require(script.Parent.Konfig)
local Flugzeuge = require(script.Parent.Flugzeuge)

export type Eingabe = {
	nick: number, roll: number, gier: number, -- -1..1 (nick + = Nase hoch, roll + = rechts, gier + = rechts)
	schub: number, klappen: number, fahrwerk: boolean, bremse: number, stoerklappen: number, umkehr: boolean, trimmung: number, an: boolean,
}
export type Zustand = {
	pos: Vector3, rot: CFrame, v: Vector3, w: Vector3, -- Meter, m/s, rad/s im Weltsystem
	n1: { number }, klappen: number, fahrwerk: number, stoer: number, zuladung: number,
	schaden: { [string]: number }, -- 100 = heil, 0 = abgebrochen
	info: any,
}
type Boden = (x: number, z: number, y: number) -> (number, Vector3)

local M = {}
local rad, sin, cos, abs, min, max, clamp, atan2, sqrt, pi = math.rad, math.sin, math.cos, math.abs, math.min, math.max, math.clamp, math.atan2, math.sqrt, math.pi

function M.neu(d: Flugzeuge.Daten, pos: Vector3, rot: CFrame): Zustand
	local n1, schaden = {}, {}
	for i = 1, #d.motoren do
		n1[i] = 0
	end
	for _, t in Flugzeuge.teile(d) do
		schaden[t] = 100
	end
	return {
		pos = pos, rot = rot, v = Vector3.zero, w = Vector3.zero, n1 = n1, klappen = 0, fahrwerk = 1, stoer = 0, zuladung = 0, schaden = schaden,
		info = { ias = 0, alpha = 0, beta = 0, g = 1, boden = false, abriss = false, hoeheGrund = 0, vs = 0, sinken = 0 },
	}
end

function M.eingabe(): Eingabe
	return { nick = 0, roll = 0, gier = 0, schub = 0, klappen = 0, fahrwerk = true, bremse = 0, stoerklappen = 0, umkehr = false, trimmung = 0, an = true }
end

-- Auftriebs- und Widerstandsbeiwert eines Profils bei Anstellwinkel a (rad)
function M.beiwerte(a: number, anstieg: number, cl0: number, abriss: number): (number, number)
	local cl = cl0 + anstieg * a
	local ueber = clamp((abs(a) - abriss) / 0.09, 0, 1)
	local platte = 1.05 * sin(2 * a)
	return cl * (1 - ueber) + platte * ueber, ueber * 1.6 * sin(a) ^ 2
end

local function traegheit(d: Flugzeuge.Daten, m: number): Vector3
	local b, l = d.spannweite, d.laenge
	return Vector3.new(m * (l * 0.19) ^ 2, m * ((b + l) * 0.115) ^ 2, m * (b * 0.13) ^ 2) -- Nicken, Gieren, Rollen
end
M.traegheit = traegheit

-- Fahrwerksbeine: Bug, links, rechts (Meter vom Schwerpunkt, y = ausgefedert)
function M.beine(d: Flugzeuge.Daten): { Vector3 }
	local f = d.form
	local y = -Flugzeuge.standhoehe(d) - 0.12
	return { Vector3.new(0, y, f.bugrad.z), Vector3.new(-f.hauptrad.x, y, f.hauptrad.z), Vector3.new(f.hauptrad.x, y, f.hauptrad.z) }
end

-- Wirksamkeit der Ruder in rad/s^2 je Vollausschlag bei Staudruck 1 (fuer die Steuerhilfe)
function M.ruderkraft(d: Flugzeuge.Daten, m: number): Vector3
	local f, J = d.form, traegheit(d, m)
	local sh, sv = f.hlwSpann * f.hlwTiefe, f.slwHoehe * f.slwTiefe * 0.75
	local arm = d.laenge * 0.46
	return Vector3.new(sh * 4 * 0.24 * arm / J.X, sv * 3 * 0.24 * arm / J.Y, d.flaeche * 0.5 * 0.42 * d.spannweite * 0.36 * 2 / J.Z * 0.5)
end

local HOCH = Vector3.yAxis

-- Ein Zeitschritt. Aendert z.v, z.w und z.info; Lage und Ort fuehrt der Aufrufer (Roblox oder der Test).
function M.schritt(d: Flugzeuge.Daten, z: Zustand, e: Eingabe, wind: Vector3, boden: Boden, dt: number)
	local f, s = d.form, z.schaden
	local m = d.masse + z.zuladung
	local J = traegheit(d, m)
	local nMotor = #d.motoren

	-- langsame Teile: Klappen, Fahrwerk, Stoerklappen, Triebwerke
	z.klappen += clamp(e.klappen - z.klappen, -dt / 5, dt / 5)
	z.fahrwerk = if f.fest then 1 else clamp(z.fahrwerk + (if e.fahrwerk then dt else -dt) / 6, 0, 1)
	z.stoer += clamp(e.stoerklappen - z.stoer, -dt / 0.8, dt / 0.8)
	for i = 1, nMotor do
		local heil = s["Motor" .. i]
		local traeger = Flugzeuge.motorTraeger(d, i)
		if traeger and s[traeger] <= 0 then
			heil = 0
		end
		local soll = if e.an and heil > 0 then 0.2 + 0.8 * e.schub * (0.35 + 0.65 * min(heil / 70, 1)) else 0
		local rate = if d.propeller then 0.6 else 0.12 + 0.35 * z.n1[i]
		z.n1[i] += clamp(soll - z.n1[i], -rate * dt, rate * dt)
	end

	-- Boden unter jedem Bein einmal je Bild abtasten
	local beine = M.beine(d)
	local bh, bn = {}, {}
	for i, p in beine do
		local w = z.pos + z.rot:VectorToWorldSpace(p)
		bh[i], bn[i] = boden(w.X, w.Z, z.pos.Y)
	end
	local grund = bh[2] * 0.5 + bh[3] * 0.5

	local v, w, rot, pos = z.v, z.w, z.rot, z.pos
	local n = max(1, math.ceil(dt * 120))
	local h = dt / n
	local rho = Konfig.RHO * math.exp(-max(pos.Y, 0) / 9500)
	local sweep = cos(rad(d.pfeilung))
	local ar = d.spannweite ^ 2 / d.flaeche
	local anstieg = 2 * pi * ar / (2 + sqrt(4 + ar * ar / (sweep * sweep)))
	local abriss = rad(15.5) - rad(3) * z.klappen
	local cl0 = 0.24 + 1.0 * z.klappen
	local halb = d.spannweite * 0.22
	local tiefe = d.flaeche / d.spannweite
	local arm = d.laenge * 0.46
	local sh, sv = f.hlwSpann * f.hlwTiefe, f.slwHoehe * f.slwTiefe * 0.75
	local lw = if s.Leitwerk <= 0 then 0 else 0.35 + 0.0065 * s.Leitwerk
	local fluegel = {
		{ x = -halb, g = if s.FluegelL <= 0 then 0 else 0.55 + 0.0045 * s.FluegelL, vz = 1 },
		{ x = halb, g = if s.FluegelR <= 0 then 0 else 0.55 + 0.0045 * s.FluegelR, vz = -1 },
	}
	local info = z.info
	local amBoden, gSumme, abrissAnteil, sinkstoss = false, 0, 0, 0

	for _ = 1, n do
		local vl = rot:VectorToObjectSpace(v - wind)
		local wl = rot:VectorToObjectSpace(w)
		local kraft, mom = Vector3.zero, Vector3.zero -- im Flugzeugsystem

		local function luft(p: Vector3, flaeche: number, a0: number, cla: number, c0: number, st: number, cd: number, k: number, seitlich: boolean): number
			local u = vl + wl:Cross(p)
			local vor, quer = -u.Z, if seitlich then u.X else -u.Y
			local q2 = vor * vor + quer * quer
			if q2 < 0.01 then
				return 0
			end
			local a = atan2(quer, max(vor, 0.01)) * (if vor < 0 then 0.3 else 1) + a0
			local cl, cdA = M.beiwerte(a, cla, c0, st)
			local q = 0.5 * rho * q2 * flaeche
			local betrag = sqrt(q2)
			local L, D = q * cl, q * (cd + cdA + k * cl * cl)
			-- Widerstand entgegen der Anstroemung, Auftrieb senkrecht dazu
			local F: Vector3
			if seitlich then
				F = Vector3.new((-L * vor - D * quer) / betrag, 0, (-L * quer + D * vor) / betrag)
			else
				F = Vector3.new(0, (L * vor + D * quer) / betrag, (-L * quer + D * vor) / betrag)
			end
			kraft += F
			mom += p:Cross(F)
			return a
		end

		-- Bodeneffekt: weniger induzierter Widerstand dicht ueber dem Grund
		local hoeheFluegel = max(pos.Y - grund, 0.5) / d.spannweite
		local k = (16 * hoeheFluegel) ^ 2 / (1 + (16 * hoeheFluegel) ^ 2) / (pi * ar * 0.82)
		local cdBasis = d.cd0 + 0.055 * z.klappen ^ 1.5 + (if f.fest then 0 else 0.018 * z.fahrwerk) + 0.07 * z.stoer + 0.0004 * (100 - s.Rumpf)
		for _, fl in fluegel do
			if fl.g > 0 then
				local a = luft(
					Vector3.new(fl.x, 0.02 * abs(fl.x), tiefe * 0.09), d.flaeche * 0.5 * fl.g,
					rad(1.5) + fl.vz * e.roll * 0.42 / anstieg, anstieg, cl0 - 0.55 * z.stoer * cl0, abriss, cdBasis, k, false
				)
				if a > abriss then
					abrissAnteil += 0.5 / n
				end
			else
				-- Bruchstelle bremst
				luft(Vector3.new(fl.x * 0.3, 0, 0), d.flaeche * 0.04, 0, 0.5, 0, 1, 0.8, 0, false)
			end
		end
		-- Abwind des Fluegels verringert den Anstellwinkel am Hoehenleitwerk
		if lw > 0 then
			local aw = atan2(-vl.Y, max(-vl.Z, 0.01))
			luft(Vector3.new(0, 0, arm), sh * lw, -0.38 * aw * (if abs(aw) < 0.4 then 1 else 0) - rad(1.4) - (e.nick + e.trimmung * 0.5) * 0.24 * lw - 0.045 * z.klappen, 4, 0, 0.42, 0.008, 0.06, false)
			luft(Vector3.new(0, f.slwHoehe * 0.35, arm), sv * lw, e.gier * 0.24 * lw, 3, 0, 0.45, 0.008, 0.08, true)
		end
		-- Rumpf: Seitenkraft und Querwiderstand
		luft(Vector3.new(0, 0, -d.laenge * 0.03), d.laenge * f.hoehe * 1.6, 0, 0.35, 0, 1, 0.004, 0, true)

		-- Schub je Triebwerk
		local vor = max(-vl.Z, 0)
		for i, mo in d.motoren do
			local n1 = max((z.n1[i] - 0.2) / 0.8, 0)
			local T: number
			if d.propeller then
				local stand = (d.leistung * 0.78) ^ (2 / 3) * (2 * Konfig.RHO * pi * (mo.d / 2) ^ 2) ^ (1 / 3) * 0.82
				T = n1 * min(stand, d.leistung * 0.8 / max(vor, 1)) * rho / Konfig.RHO + 0.03 * stand * (if z.n1[i] > 0.15 then 1 else 0)
				if z.n1[i] < 0.1 then
					T = -0.02 * rho * vor * vor * mo.d
				end
			else
				T = d.schub * (n1 ^ 1.4 * max(1 - vor / 420, 0.4) + 0.03 * (if z.n1[i] > 0.15 then 1 else 0)) * (rho / Konfig.RHO) ^ 0.7
			end
			if e.umkehr then
				T *= -0.42
			end
			local F = Vector3.new(0, 0, -T)
			kraft += F
			mom += Vector3.new(mo.x, mo.y * 0.3, mo.z):Cross(F)
		end

		local kw = rot:VectorToWorldSpace(kraft)
		local mw = mom

		-- Fahrwerk: Feder, Daempfer, Seitenfuehrung, Bremse
		local radHeil = s.Fahrwerk > 0 and z.fahrwerk > 0.95
		if radHeil then
			for i, p in beine do
				local arm3 = rot:VectorToWorldSpace(p)
				local ort = pos + arm3
				local tief = bh[i] - ort.Y
				if tief > 0 then
					amBoden = true
					local vp = v + w:Cross(arm3)
					local lastM = m * (if i == 1 then 0.16 else 0.42)
					local vn = vp:Dot(bn[i])
					sinkstoss = max(sinkstoss, -vn)
					local N = clamp(lastM * (tief * 82 - vn * 11), 0, lastM * 45)
					local kurs = (rot.LookVector - bn[i] * rot.LookVector:Dot(bn[i]))
					kurs = if kurs.Magnitude > 0.01 then kurs.Unit else Vector3.zAxis
					if i == 1 then
						local winkel = -e.gier * rad(62) / (1 + (max(-vl.Z, 0) / 9) ^ 1.6)
						kurs = CFrame.fromAxisAngle(bn[i], winkel):VectorToWorldSpace(kurs)
					end
					local quer = kurs:Cross(bn[i])
					local vq, vv = vp:Dot(quer), vp:Dot(kurs)
					local Fq = -clamp(vq * lastM * 9, -0.6 * N, 0.6 * N)
					local br = 0.018 + (if i == 1 then 0 else e.bremse * 0.42) + 0.002 * (100 - s.Fahrwerk) * 0.5
					local Fv = -clamp(vv * lastM * 9, -br * N, br * N)
					local F = bn[i] * N + quer * Fq + kurs * Fv
					kw += F
					-- Seitenkraefte greifen hoeher an: gutmuetig gegen Umkippen
					mw += rot:VectorToObjectSpace(arm3:Cross(bn[i] * N + kurs * Fv) + (arm3 - rot.UpVector * p.Y * 0.7):Cross(quer * Fq))
				end
			end
		end

		gSumme += rot.UpVector:Dot(kw) / m / Konfig.G / n
		v += (kw / m - HOCH * Konfig.G) * h
		local wl2 = wl + Vector3.new(mw.X / J.X, mw.Y / J.Y, mw.Z / J.Z) * h
		w = rot:VectorToWorldSpace(wl2)
		local wm = w.Magnitude
		if wm > 6 then
			w *= 6 / wm
		end
		pos += v * h
		if wm > 1e-6 then
			rot = CFrame.fromAxisAngle(w.Unit, w.Magnitude * h) * rot
		end
	end

	z.v, z.w = v, w
	local vl = rot:VectorToObjectSpace(v - wind)
	local tas = vl.Magnitude
	info.ias = tas * sqrt(rho / Konfig.RHO) / Konfig.KT
	info.alpha = if tas > 5 then math.deg(atan2(-vl.Y, max(-vl.Z, 0.01))) else 0
	info.beta = if tas > 5 then math.deg(math.asin(clamp(vl.X / tas, -1, 1))) else 0
	info.g = info.g + (gSumme - info.g) * min(dt * 6, 1)
	info.boden = amBoden
	info.abriss = abrissAnteil > 0.25 and not amBoden
	info.hoeheGrund = pos.Y - grund - Flugzeuge.standhoehe(d)
	info.vs = v.Y
	info.sinken = sinkstoss
	return pos, rot
end

return M
