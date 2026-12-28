--!strict
-- Zentrale Einstellungen von Himmelsweit
local Konfig = {
	STUD = 3, -- 3 Studs = 1 Meter (Spielfiguren passen so ins Cockpit)
	G = 9.81,
	KT = 0.514444,
	FT = 0.3048,
	RHO = 1.225,

	START_MUENZEN = 2500,
	START_FLUGZEUG = "C172",
	REPARATUR_FAKTOR = 0.12, -- Anteil des Flugzeugpreises bei Totalschaden
	SPRIT_PREIS = 0.6, -- Muenzen je Prozent und Tonne Leergewicht^0.5
	HANGAR_UMKREIS = 420, -- Studs
	TRUEMMER_SEKUNDEN = 30,
	SPEICHERN_SEKUNDEN = 120,
	DATENBANK = "Himmelsweit_v1",
	TAGESLAENGE = 24 * 60, -- Sekunden fuer einen ganzen Tag

	BILD_KOPFUEBER = false, -- auf true stellen, falls die Lackierung der Flugzeuge auf dem Kopf steht

	-- Eigene Tonaufnahmen: Nummer als "rbxassetid://..." eintragen. Voreingestellt sind Dateien, die Roblox mitliefert.
	TOENE = {
		Triebwerk = "rbxasset://sounds/action_falling.mp3",
		Wind = "rbxasset://sounds/action_falling.mp3",
		Aufprall = "rbxasset://sounds/impact_explosion_03.mp3",
		Wasser = "rbxasset://sounds/impact_water.mp3",
		Schalter = "rbxasset://sounds/clickfast.wav",
		Warnung = "rbxasset://sounds/electronicpingshort.wav",
		Donner = "rbxasset://sounds/HalloweenThunder.wav",
		Reifen = "rbxasset://sounds/collide.wav",
		Regen = "rbxasset://sounds/action_falling.mp3",
	},

	GRAFIK = {
		Reihenfolge = { "Niedrig", "Mittel", "Hoch", "Ultra" },
		Niedrig = { pbr = false, baeume = 110, baumKreis = 900, regen = 120, schatten = false, bloom = false, strahlen = false, unschaerfe = false, wolken = false, fernland = 900, feinheit = 0.6, anzeigeHz = 12, lichter = 0 },
		Mittel = { pbr = false, baeume = 260, baumKreis = 1500, regen = 260, schatten = true, bloom = true, strahlen = false, unschaerfe = false, wolken = true, fernland = 600, feinheit = 0.8, anzeigeHz = 20, lichter = 6 },
		Hoch = { pbr = true, baeume = 600, baumKreis = 2300, regen = 500, schatten = true, bloom = true, strahlen = true, unschaerfe = true, wolken = true, fernland = 420, feinheit = 1, anzeigeHz = 30, lichter = 14 },
		Ultra = { pbr = true, baeume = 1200, baumKreis = 3200, regen = 900, schatten = true, bloom = true, strahlen = true, unschaerfe = true, wolken = true, fernland = 300, feinheit = 1.3, anzeigeHz = 60, lichter = 28 },
	} :: { [string]: any },
}

-- Noetige Erfahrungspunkte fuer ein Level
function Konfig.levelAus(ep: number): number
	return math.floor(math.sqrt(math.max(ep, 0) / 120)) + 1
end

function Konfig.epFuer(level: number): number
	return (level - 1) ^ 2 * 120
end

return Konfig
