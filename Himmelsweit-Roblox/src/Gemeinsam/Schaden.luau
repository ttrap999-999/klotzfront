--!strict
-- Schadensregeln. Rechnet nur; angewendet werden sie ausschliesslich auf dem Server.
local S = {}

S.WIDERSTAND = { Rumpf = 1, Fluegel = 1.25, Motor = 1.4, Leitwerk = 1.3, Fahrwerk = 0.9 }

local function art(teil: string): string
	if teil:sub(1, 5) == "Motor" then
		return "Motor"
	elseif teil:sub(1, 7) == "Fluegel" then
		return "Fluegel"
	end
	return teil
end
S.art = art

-- vn = Geschwindigkeit senkrecht zur getroffenen Flaeche, vt = entlang der Flaeche (m/s), masse in kg, hart = 1 Beton, 0.6 Erde, 0.75 Wasser
function S.aufprall(teil: string, vn: number, vt: number, masse: number, hart: number): number
	local ueber = math.max(vn - 1.3, 0)
	local m = math.clamp((masse / 1000) ^ 0.08, 1, 1.6) -- schwere Flugzeuge verformen sich staerker
	local stoss = 0.9 * ueber ^ 1.75
	local schleifen = math.max(vt - 4, 0) * 0.12 * math.min(vn + 0.3, 1.5)
	return (stoss + schleifen) * m * hart * (S.WIDERSTAND :: { [string]: number })[art(teil)]
end

-- Aufprallwinkel in Grad (90 = frontal)
function S.winkel(vn: number, v: number): number
	return math.deg(math.asin(math.clamp(vn / math.max(v, 0.01), 0, 1)))
end

-- Hartes Aufsetzen belastet das Fahrwerk
function S.aufsetzen(sinken: number, masse: number): number
	return math.max(sinken - 2.6, 0) ^ 1.5 * 9 * math.clamp((masse / 1000) ^ 0.06, 1, 1.4)
end

-- 0 heil, 1 Kratzer, 2 verbeult, 3 abgebrochen
function S.stufe(wert: number): number
	return if wert <= 0 then 3 elseif wert < 50 then 2 elseif wert < 85 then 1 else 0
end

function S.gesamt(werte: { [string]: number }): number
	local s, n = 0, 0
	for t, w in werte do
		local g = if t == "Rumpf" then 3 elseif art(t) == "Fluegel" then 2 else 1
		s += w * g
		n += g
	end
	return if n > 0 then s / n else 100
end

function S.reparaturpreis(preis: number, werte: { [string]: number }, faktor: number): number
	local g = S.gesamt(werte)
	if g >= 99.5 then
		return 0
	end
	return math.max(math.ceil((1 - g / 100) * math.max(preis, 2500) * faktor), 15)
end

-- Landebewertung 0-100 aus Sinkrate (m/s), Querablage (m), Entfernung hinter der Schwelle (m), Bank (Grad), Fahrt ueber Vref (kt)
function S.landung(sinken: number, quer: number, hinter: number, bank: number, zuSchnell: number): (number, string)
	local p = 100
	p -= math.max(sinken - 0.9, 0) * 19
	p -= math.max(math.abs(quer) - 2.5, 0) * 1.6
	p -= math.max(math.abs(hinter - 300) - 150, 0) * 0.05
	p -= math.max(math.abs(bank) - 2, 0) * 2.5
	p -= math.max(math.abs(zuSchnell) - 12, 0) * 0.8
	p = math.floor(math.clamp(p, 0, 100) + 0.5)
	local text = if p >= 92 then "Butterweich!" elseif p >= 78 then "Sehr gute Landung" elseif p >= 60 then "Gute Landung" elseif p >= 35 then "Harte Landung" else "Bruchlandung"
	return p, text
end

return S
