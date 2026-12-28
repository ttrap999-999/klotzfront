--!strict
-- Steuerhilfe (Fly-by-Wire) und Autopilot: Fahrt ("Tempomat"), Hoehe, Kurs, Route, Anflug mit automatischer Landung.
local Konfig = require(script.Parent.Konfig)
local Flugzeuge = require(script.Parent.Flugzeuge)
local Flugmodell = require(script.Parent.Flugmodell)

local M = {}
local clamp, abs, deg, rad = math.clamp, math.abs, math.deg, math.rad

export type Bahn = { x: number, z: number, h: number, kurs: number, laenge: number } -- Schwelle in Metern, Kurs in Grad
export type Pilot = {
	an: boolean, fahrt: boolean, hoehe: boolean, kurs: boolean, nav: boolean, anflug: boolean,
	zFahrt: number, zHoehe: number, zKurs: number, zVs: number?,
	ziel: Bahn?, phase: string,
	nickSoll: number, bankSoll: number, iNick: number, iRoll: number, iSchub: number,
}

function M.neu(): Pilot
	return {
		an = false, fahrt = false, hoehe = false, kurs = false, nav = false, anflug = false,
		zFahrt = 100, zHoehe = 1500, zKurs = 0, zVs = nil, ziel = nil, phase = "",
		nickSoll = 0, bankSoll = 0, iNick = 0, iRoll = 0, iSchub = 0,
	}
end

function M.winkel(a: number): number -- auf -180..180
	return (a + 180) % 360 - 180
end

function M.lage(rot: CFrame): (number, number, number) -- Nick, Bank, Kurs in Grad
	local l, r = rot.LookVector, rot.RightVector
	local nick = deg(math.asin(clamp(l.Y, -1, 1)))
	local kurs = deg(math.atan2(l.X, -l.Z)) % 360
	local waagr = Vector3.new(-l.Z, 0, l.X)
	waagr = if waagr.Magnitude > 1e-4 then waagr.Unit else Vector3.xAxis
	local bank = deg(math.atan2(-r.Y, r:Dot(waagr)))
	return nick, bank, kurs
end

-- Richtung (x, z) eines Kurses
function M.richtung(kurs: number): (number, number)
	return math.sin(rad(kurs)), -math.cos(rad(kurs))
end

-- Bringt das Flugzeug auf Soll-Nick und Soll-Bank. Liefert Ruder -1..1.
function M.halten(d: Flugzeuge.Daten, z: Flugmodell.Zustand, p: Pilot, nickSoll: number, bankSoll: number, dt: number): (number, number, number)
	local nick, bank = M.lage(z.rot)
	local wl = z.rot:VectorToObjectSpace(z.w)
	local tas = math.max(z.info.ias * Konfig.KT, 12)
	local q = 0.5 * Konfig.RHO * tas * tas
	local kraft = Flugmodell.ruderkraft(d, d.masse + z.zuladung) * q
	-- grosse Flugzeuge antworten langsamer
	local traege = clamp(12 / d.spannweite, 0.3, 1)
	local kN, kR = 1.1 + 1.3 * traege, 1.2 + 1.2 * traege
	local bankF = M.winkel(bankSoll - bank)
	-- in der Kurve muss die Nase mitgezogen werden
	local kurve = Konfig.G * math.tan(rad(clamp(bank, -60, 60))) / tas
	local rateN = clamp(rad(nickSoll - nick) * 1.5, -0.14, 0.14) + kurve * math.sin(rad(bank))
	local rateR = clamp(rad(bankF) * 1.3, -0.14 - 0.45 * traege, 0.14 + 0.45 * traege)
	local fN, fR = rateN - wl.X, rateR + wl.Z
	if abs(p.iNick) < 1 or p.iNick * fN < 0 then
		p.iNick = clamp(p.iNick + fN * 3 * dt / math.max(kraft.X, 0.4), -1, 1)
	end
	p.iRoll = clamp(p.iRoll + fR * 1.2 * dt / math.max(kraft.Z, 0.4), -0.6, 0.6)
	local e = clamp(fN * kN * 1.6 / math.max(kraft.X, 0.4) + p.iNick, -1, 1)
	local a = clamp(fR * kR / math.max(kraft.Z, 0.4) + p.iRoll, -1, 1)
	-- Seitenruder: Schieben ausgleichen und Gieren daempfen
	local rGier = clamp((rad(z.info.beta) * 1.6 + (kurve * math.cos(rad(bank)) + wl.Y) * 1.2) / math.max(kraft.Y, 0.4) * 1.2, -0.8, 0.8)
	return e, a, rGier
end

-- Handsteuerung mit Hilfe: Der Knueppel verstellt Nick und Bank, losgelassen bleibt die Lage stehen.
function M.steuerhilfe(d: Flugzeuge.Daten, z: Flugmodell.Zustand, p: Pilot, nick: number, roll: number, gier: number, dt: number): (number, number, number)
	local istNick = M.lage(z.rot)
	if z.info.boden and z.info.ias < d.vr * 0.6 then
		p.nickSoll, p.bankSoll, p.iNick, p.iRoll = istNick, 0, 0, 0
		return nick, roll, gier
	end
	local maxBank = if d.masse > 5000 then 45 else 55
	if z.info.boden then
		p.nickSoll = math.max(nick, -0.2) * 13
		p.bankSoll = 0
	else
		p.nickSoll = clamp(p.nickSoll + nick * (if d.masse > 5000 then 9 else 16) * dt, istNick - 7, istNick + 7)
		p.nickSoll = clamp(p.nickSoll, -20, 25)
		if abs(roll) > 0.05 then
			p.bankSoll = clamp(p.bankSoll + roll * (if d.masse > 5000 then 26 else 45) * dt, -maxBank, maxBank)
		elseif abs(p.bankSoll) < 4 then
			p.bankSoll *= 1 - math.min(dt * 2, 1)
		end
		-- Schutz vor dem Stroemungsabriss
		if z.info.alpha > 11 then
			p.nickSoll = math.min(p.nickSoll, istNick - (z.info.alpha - 11) * 1.5)
		end
	end
	local e, a, r = M.halten(d, z, p, p.nickSoll, p.bankSoll, dt)
	if z.info.boden then
		r = gier
	end
	return e, a, clamp(r + gier, -1, 1)
end

-- Ablage zur Landebahn: Meter bis zur Schwelle, Querablage (rechts +), Hoehe ueber Schwelle, Gleitpfad-Ablage in Grad
function M.anflugdaten(pos: Vector3, b: Bahn): (number, number, number, number)
	local rx, rz = M.richtung(b.kurs)
	local dx, dz = pos.X - b.x, pos.Z - b.z
	local vor = -(dx * rx + dz * rz)
	local quer = dx * -rz + dz * rx
	local h = pos.Y - b.h
	return vor, quer, h, deg(math.atan2(h, math.max(vor + M.AUFSETZ, 1))) - M.GLEITPFAD
end
M.GLEITPFAD = 3.6
M.AUFSETZ = 240 -- Zielpunkt hinter der Schwelle (m)

-- Autopilot. Aendert die Eingabe e; liefert true, solange er steuert.
function M.schritt(d: Flugzeuge.Daten, z: Flugmodell.Zustand, p: Pilot, e: Flugmodell.Eingabe, dt: number): boolean
	local info = z.info
	local nick, _, kurs = M.lage(z.rot)
	local gross = d.masse > 5000
	local stand = Flugzeuge.standhoehe(d)
	local ausrollen = false
	local zielFahrt = p.zFahrt

	if p.an and (p.nav or p.anflug) and p.ziel then
		local b = p.ziel
		local vor, quer, h = M.anflugdaten(z.pos, b)
		h -= stand
		local versatz = M.winkel(b.kurs - kurs)
		if p.nav and not p.anflug then
			-- zuerst zu einem Punkt vor der Bahn, dann einschwenken
			local weit = if gross then 7600 else 3600
			local rx, rz = M.richtung(b.kurs)
			local seite = if quer >= 0 then 1 else -1
			local px, pz = b.x - rx * weit, b.z - rz * weit
			-- liegt der Punkt hinter uns, erst in den Queranflug ausholen
			local kreis = if gross then 1700 else 550
			if vor < weit * 0.8 then
				px += -rz * seite * kreis * 1.6
				pz += rx * seite * kreis * 1.6
			end
			local dx, dz = px - z.pos.X, pz - z.pos.Z
			p.phase = "ROUTE"
			p.zKurs = deg(math.atan2(dx, -dz)) % 360
			if vor > weit * 0.75 and vor < weit * 2.2 and abs(quer) < kreis * 1.9 then
				p.anflug = true
			end
			p.zHoehe = math.max((b.h + (if gross then 480 else 230)) / Konfig.FT, 0)
			zielFahrt = if vor < weit * 1.7 and math.sqrt(dx * dx + dz * dz) < weit * 0.9 then math.max(d.vref * 1.35, 0) else p.zFahrt
		end
		if p.anflug then
			local pfad = math.max((vor + M.AUFSETZ) * math.tan(rad(M.GLEITPFAD)), 0)
			local grundfahrt = z.v.Magnitude
			-- Landekurs: Querablage in Anschneidewinkel umsetzen
			local anschnitt = clamp(quer * (if gross then 0.06 else 0.11), -35, 35)
			local drift = if grundfahrt > 25 then M.winkel(deg(math.atan2(z.v.X, -z.v.Z)) - kurs) else 0
			p.zKurs = (b.kurs - anschnitt - drift) % 360
			p.phase = "ANFLUG"
			zielFahrt = if vor < (if gross then 5200 else 2600) then d.vref + 4 else d.vref * 1.35
			if vor < (if gross then 6500 else 3300) then
				e.klappen = math.max(e.klappen, 0.5)
			end
			if vor < (if gross then 4800 else 2400) then
				e.fahrwerk = true
				e.klappen = 1
			end
			local fang = if d.masse > 100000 then 22 elseif gross then 17 else 6
			if h < fang + 2 and vor < 900 then
				p.phase = "AUSSCHWEBEN"
			end
			if info.boden and h < 6 then
				p.phase = "AUSROLLEN"
				ausrollen = true
				e.schub, e.stoerklappen, e.umkehr = 0, 1, not d.propeller and info.ias > 60
				e.bremse = if grundfahrt > 8 then 0.65 else 1
				e.nick = if info.ias > 50 then 0.05 else 0
				e.roll = 0
				e.gier = clamp((-quer * 0.05 + versatz * 0.09) , -1, 1)
				if grundfahrt < 1 then
					p.phase = "GELANDET"
					p.an, p.nav, p.anflug, p.fahrt, p.hoehe, p.kurs = false, false, false, false, false, false
					e.umkehr, e.stoerklappen = false, 0
				end
				return true
			end
			-- Sinkrate aus Gleitpfad
			local soll: number
			if p.phase == "AUSSCHWEBEN" then
				soll = (if d.masse > 100000 then -1 else -0.5) - math.max(h, 0) / fang * (grundfahrt * 0.063 - 0.9)
				if h < (if d.masse > 100000 then 2 else fang * 0.45) then
					e.schub = math.max(e.schub - dt * 0.35, 0)
					p.iSchub = e.schub
					zielFahrt = -1
				end
			elseif h > pfad - 25 then
				soll = -grundfahrt * math.tan(rad(M.GLEITPFAD)) + clamp((pfad - h) * 0.12, -4, 2.5)
			else
				soll = clamp((p.zHoehe * Konfig.FT - z.pos.Y) * 0.15, -4, 4)
			end
			p.zVs = soll
		else
			p.zVs = nil
		end
	else
		p.zVs = nil
		p.phase = ""
	end

	if p.an then
		-- senkrecht: Hoehe halten oder vorgegebene Sinkrate
		local vsSoll = 0
		if p.zVs then
			vsSoll = p.zVs :: number
		elseif p.hoehe or p.nav then
			local steig = if gross then 11 else 3.6
			vsSoll = clamp((p.zHoehe * Konfig.FT - z.pos.Y) * 0.16, -steig * 0.8, steig)
			if info.ias < d.vref * 0.98 then
				vsSoll = math.min(vsSoll, 0) - 0.5 -- erst Fahrt, dann Hoehe
			end
		end
		if p.zVs or p.hoehe or p.nav then
			local tas = math.max(info.ias * Konfig.KT, 20)
			local f = vsSoll - z.v.Y
			local rate = clamp(deg(f / tas), -4, 4) * (if p.phase == "AUSSCHWEBEN" then 1.1 else 0.8)
			if p.phase == "AUSSCHWEBEN" then
				rate = math.max(rate, -0.35) -- beim Abfangen die Nase nicht mehr fallen lassen
			end
			p.nickSoll = clamp(p.nickSoll + rate * dt, nick - 5, nick + 5)
			p.nickSoll = clamp(p.nickSoll, -10, 14)
		end
		if info.alpha > 11 then
			p.nickSoll = math.min(p.nickSoll, nick - (info.alpha - 11))
		end
		local bankSoll = 0
		if p.kurs or p.nav or p.anflug then
			local grenze = if p.phase == "AUSSCHWEBEN" then 5 else 27
			bankSoll = clamp(M.winkel(p.zKurs - kurs) * 1.3, -grenze, grenze)
		end
		p.bankSoll += clamp(bankSoll - p.bankSoll, -12 * dt, 12 * dt)
		local en, a, r = M.halten(d, z, p, p.nickSoll + clamp(deg((vsSoll - z.v.Y) / math.max(z.v.Magnitude, 20)) * 0.5, -3, 3) * (if p.zVs or p.hoehe or p.nav then 1 else 0), p.bankSoll, dt)
		e.nick, e.roll, e.gier = en, a, r
	end

	-- Tempomat
	if (p.fahrt or (p.an and (p.nav or p.anflug))) and zielFahrt > 0 and not ausrollen then
		local f = zielFahrt - info.ias
		local besch = z.v.Magnitude > 1 and (z.v - (z.info.vAlt or z.v)):Dot(z.v.Unit) / dt / Konfig.KT or 0
		info.besch = (info.besch or 0) + (besch - (info.besch or 0)) * math.min(dt * 2, 1)
		p.iSchub = clamp(p.iSchub + (f * 0.012 - info.besch * 0.05) * dt, 0, 1)
		e.schub = clamp(p.iSchub + f * 0.025 - info.besch * 0.05, 0, 1)
	else
		p.iSchub = e.schub
	end
	info.vAlt = z.v
	return p.an
end

return M
