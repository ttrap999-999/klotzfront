--!strict
-- Flugzeugdaten. Laengen in Metern, Massen in Kilogramm, Schub in Newton, Leistung in Watt, Fahrten in Knoten.
-- Die Masse entspricht einem leichten Kurzstreckenflug. form = Angaben fuer die prozedurale Modellierung.
-- Koordinaten: x = rechts, y = oben, z = hinten, Ursprung = Schwerpunkt.
export type Motor = { x: number, y: number, z: number, d: number, l: number }
export type Daten = {
	id: string, name: string, art: string, preis: number, level: number,
	masse: number, zuladung: number, spannweite: number, laenge: number, flaeche: number, pfeilung: number,
	schub: number, leistung: number, propeller: boolean, cd0: number,
	vs: number, vr: number, vref: number, reise: number, vne: number,
	motoren: { Motor }, sitze: number, fracht: boolean, glas: boolean, sidestick: boolean,
	form: any,
}

local L: { Daten } = {
	{
		id = "C172", name = "Cessna 172 Skyhawk", art = "Propellerflugzeug", preis = 0, level = 1,
		masse = 1000, zuladung = 180, spannweite = 11, laenge = 8.28, flaeche = 16.2, pfeilung = 0,
		schub = 0, leistung = 134000, propeller = true, cd0 = 0.031,
		vs = 46, vr = 55, vref = 65, reise = 110, vne = 163,
		motoren = { { x = 0, y = 0.1, z = -1.9, d = 1.9, l = 0.9 } }, sitze = 3, fracht = false, glas = false, sidestick = false,
		form = {
			radius = 0.62, hoehe = 1.05, bug = -2.24, bugLang = 1.1, heckLang = 4.2, rumpfTyp = "klein",
			fluegelY = 0.7, fluegelZ = -0.35, tiefeInnen = 1.65, tiefeAussen = 1.12, vForm = 1.7, spitze = "keine",
			leitwerkTyp = "normal", hlwSpann = 3.4, hlwTiefe = 0.95, slwHoehe = 1.45, slwTiefe = 1.2,
			rad = 0.18, bugrad = { z = -1.22 }, hauptrad = { x = 1.11, z = 0.43, paare = 1, hinter = 1 }, beinLaenge = 0.15, fest = true,
			fenster = 0, farbe = { 0.93, 0.93, 0.92 }, zier = { 0.72, 0.07, 0.09 }, cockpit = { y = 0.32, z = -0.42, x = -0.28 },
		},
	},
	{
		id = "ATR72", name = "ATR 72-500", art = "Propellerflugzeug", preis = 18000, level = 4,
		masse = 17500, zuladung = 5000, spannweite = 27.05, laenge = 27.17, flaeche = 61, pfeilung = 2,
		schub = 0, leistung = 1846000, propeller = true, cd0 = 0.026,
		vs = 80, vr = 100, vref = 108, reise = 210, vne = 250,
		motoren = { { x = -3.86, y = 1.14, z = -1.0, d = 3.93, l = 4 }, { x = 3.86, y = 1.14, z = -1.0, d = 3.93, l = 4 } }, sitze = 8, fracht = false, glas = true, sidestick = false,
		form = {
			radius = 1.43, hoehe = 1.43, bug = -11.85, bugLang = 3.6, heckLang = 7.6, rumpfTyp = "linie",
			fluegelY = 1.5, fluegelZ = 0.1, tiefeInnen = 2.6, tiefeAussen = 1.55, vForm = 1.5, spitze = "keine",
			leitwerkTyp = "T", hlwSpann = 7.3, hlwTiefe = 1.7, slwHoehe = 4.5, slwTiefe = 3.4,
			rad = 0.34, bugrad = { z = -10.08 }, hauptrad = { x = 1.92, z = 0.87, paare = 2, hinter = 1 }, beinLaenge = 0.7, fest = false,
			fenster = 24, farbe = { 0.95, 0.96, 0.97 }, zier = { 0.02, 0.35, 0.33 }, cockpit = { y = 0.62, z = -10.0, x = -0.5 },
		},
	},
	{
		id = "B738", name = "Boeing 737-800", art = "Jet", preis = 60000, level = 8,
		masse = 55000, zuladung = 14000, spannweite = 35.8, laenge = 39.5, flaeche = 124.6, pfeilung = 25,
		schub = 121000, leistung = 0, propeller = false, cd0 = 0.022,
		vs = 105, vr = 128, vref = 135, reise = 270, vne = 340,
		motoren = { { x = -5.15, y = -1.8, z = -2.9, d = 1.75, l = 4.2 }, { x = 5.15, y = -1.8, z = -2.9, d = 1.75, l = 4.2 } }, sitze = 12, fracht = false, glas = true, sidestick = false,
		form = {
			radius = 1.88, hoehe = 2.0, bug = -18.5, bugLang = 5.0, heckLang = 12.0, rumpfTyp = "linie",
			fluegelY = -0.95, fluegelZ = -0.4, tiefeInnen = 6.2, tiefeAussen = 1.6, vForm = 6, spitze = "hoch",
			leitwerkTyp = "normal", hlwSpann = 14.35, hlwTiefe = 3.3, slwHoehe = 6.6, slwTiefe = 5.2,
			rad = 0.57, bugrad = { z = -14.4 }, hauptrad = { x = 2.86, z = 1.1, paare = 2, hinter = 1 }, beinLaenge = 1.55, fest = false,
			fenster = 46, farbe = { 0.95, 0.96, 0.98 }, zier = { 0.03, 0.12, 0.42 }, cockpit = { y = 0.95, z = -15.65, x = -0.53 },
		},
	},
	{
		id = "A20N", name = "Airbus A320neo", art = "Jet", preis = 65000, level = 8,
		masse = 56000, zuladung = 14500, spannweite = 35.8, laenge = 37.57, flaeche = 122.6, pfeilung = 25,
		schub = 120600, leistung = 0, propeller = false, cd0 = 0.021,
		vs = 103, vr = 126, vref = 132, reise = 270, vne = 350,
		motoren = { { x = -5.63, y = -2.33, z = -3.0, d = 2.15, l = 4.3 }, { x = 5.63, y = -2.33, z = -3.0, d = 2.15, l = 4.3 } }, sitze = 12, fracht = false, glas = true, sidestick = true,
		form = {
			radius = 1.98, hoehe = 2.07, bug = -16.55, bugLang = 4.6, heckLang = 11.6, rumpfTyp = "linie",
			fluegelY = -1.05, fluegelZ = -0.2, tiefeInnen = 6.1, tiefeAussen = 1.6, vForm = 5.1, spitze = "hoch",
			leitwerkTyp = "normal", hlwSpann = 12.45, hlwTiefe = 3.2, slwHoehe = 6.0, slwTiefe = 5.0,
			rad = 0.55, bugrad = { z = -11.4 }, hauptrad = { x = 3.86, z = 1.12, paare = 2, hinter = 1 }, beinLaenge = 2.3, fest = false,
			fenster = 40, farbe = { 0.96, 0.97, 0.98 }, zier = { 0.0, 0.24, 0.52 }, cockpit = { y = 0.95, z = -13.9, x = -0.55 },
		},
	},
	{
		id = "A359", name = "Airbus A350-900", art = "Jet", preis = 190000, level = 15,
		masse = 165000, zuladung = 40000, spannweite = 64.75, laenge = 66.8, flaeche = 443, pfeilung = 31.9,
		schub = 374500, leistung = 0, propeller = false, cd0 = 0.017,
		vs = 100, vr = 126, vref = 132, reise = 280, vne = 340,
		motoren = { { x = -10.35, y = -2.97, z = -6.0, d = 3.3, l = 6 }, { x = 10.35, y = -2.97, z = -6.0, d = 3.3, l = 6 } }, sitze = 16, fracht = false, glas = true, sidestick = true,
		form = {
			radius = 2.98, hoehe = 3.05, bug = -31.4, bugLang = 7.2, heckLang = 21, rumpfTyp = "linie",
			fluegelY = -1.45, fluegelZ = -0.6, tiefeInnen = 11.6, tiefeAussen = 2.2, vForm = 6.5, spitze = "bogen",
			leitwerkTyp = "normal", hlwSpann = 18.6, hlwTiefe = 5.4, slwHoehe = 9.4, slwTiefe = 8.2,
			rad = 0.7, bugrad = { z = -26.4 }, hauptrad = { x = 5.3, z = 2.0, paare = 2, hinter = 2 }, beinLaenge = 2.5, fest = false,
			fenster = 66, farbe = { 0.96, 0.97, 0.98 }, zier = { 0.02, 0.09, 0.27 }, cockpit = { y = 1.35, z = -27.7, x = -0.6 },
		},
	},
	{
		id = "B748F", name = "Boeing 747-8F Frachter", art = "Frachtflugzeug", preis = 260000, level = 20,
		masse = 235000, zuladung = 90000, spannweite = 68.4, laenge = 76.3, flaeche = 554, pfeilung = 37.5,
		schub = 296000, leistung = 0, propeller = false, cd0 = 0.019,
		vs = 108, vr = 135, vref = 142, reise = 285, vne = 350,
		motoren = {
			{ x = -21.05, y = -1.65, z = 4.2, d = 2.8, l = 5.6 }, { x = -11.95, y = -2.85, z = -4.6, d = 2.8, l = 5.6 },
			{ x = 11.95, y = -2.85, z = -4.6, d = 2.8, l = 5.6 }, { x = 21.05, y = -1.65, z = 4.2, d = 2.8, l = 5.6 },
		}, sitze = 4, fracht = true, glas = true, sidestick = false,
		form = {
			radius = 3.25, hoehe = 3.45, bug = -34.6, bugLang = 8.0, heckLang = 23, rumpfTyp = "buckel",
			fluegelY = -1.75, fluegelZ = -0.6, tiefeInnen = 14.2, tiefeAussen = 3.2, vForm = 6.5, spitze = "pfeil",
			leitwerkTyp = "normal", hlwSpann = 22.2, hlwTiefe = 6.8, slwHoehe = 10.6, slwTiefe = 10,
			rad = 0.67, bugrad = { z = -27.0 }, hauptrad = { x = 5.5, z = 1.9, paare = 2, hinter = 2 }, beinLaenge = 2.4, fest = false,
			fenster = 0, farbe = { 0.95, 0.96, 0.97 }, zier = { 0.75, 0.16, 0.04 }, cockpit = { y = 3.75, z = -28.4, x = -0.6 },
		},
	},
}

local Nach: { [string]: Daten } = {}
for _, d in L do
	Nach[d.id] = d
end

-- Hoehe des Schwerpunkts ueber dem Boden, wenn das Flugzeug steht (Meter)
local function standhoehe(d: Daten): number
	return d.form.hoehe + d.form.beinLaenge
end

-- Alle Bauteile mit eigenem Schadenswert
local function teile(d: Daten): { string }
	local t = { "Rumpf", "FluegelL", "FluegelR", "Leitwerk", "Fahrwerk" }
	for i = 1, #d.motoren do
		table.insert(t, "Motor" .. i)
	end
	return t
end

-- Der Fluegel, an dem ein Motor haengt (oder nil am Bug)
local function motorTraeger(d: Daten, i: number): string?
	local x = d.motoren[i].x
	return if x < -0.5 then "FluegelL" elseif x > 0.5 then "FluegelR" else nil
end

return { Liste = L, Nach = Nach, standhoehe = standhoehe, teile = teile, motorTraeger = motorTraeger }
