--!strict
-- Auftraege: Passagiere, Fracht, Rettung
local Konfig = require(script.Parent.Konfig)
local Welt = require(script.Parent.Welt)
local Flugzeuge = require(script.Parent.Flugzeuge)
local M = {}

export type Mission = {
	id: number, art: string, titel: string, text: string, von: string, nach: string,
	zuladung: number, lohn: number, ep: number, zeit: number,
	ziel: { x: number, z: number, r: number, h: number }?, -- Einsatzort bei Rettungen (Studs)
}

local ORTE = {
	{ name = "Leuchtturminsel", i = 4 }, { name = "Robbenfels", i = 5 }, { name = "Palmeninsel", i = 6 }, { name = "Vulkaninsel", i = 7 },
}
local WAREN = { "Frische Fische", "Ersatzteile", "Medikamente", "Obst und Gemüse", "Post und Pakete", "Maschinen" }
local NOTFAELLE = { "Segelboot gekentert", "Wanderer vermisst", "Forscher eingeschlossen", "Fischer in Seenot" }

function M.angebote(d: Flugzeuge.Daten, vonId: string, level: number, zufall: Random): { Mission }
	local von = Welt.FlughafenNach[vonId]
	local liste: { Mission } = {}
	local andere = {}
	for _, f in Welt.Flughaefen do
		if f.id ~= vonId then
			table.insert(andere, f)
		end
	end
	local wert = d.masse ^ 0.55
	local function lohn(weg: number, faktor: number): number
		return math.floor((90 + weg / 60 + weg / 1000 * wert * 0.05) * faktor * (1 + level * 0.02) / 10) * 10
	end
	for i, f in andere do
		local weg = math.sqrt((f.x - von.x) ^ 2 + (f.z - von.z) ^ 2)
		if not d.fracht then
			local n = zufall:NextInteger(1, if d.sitze <= 3 then d.sitze else d.sitze * 14)
			table.insert(liste, {
				id = #liste + 1, art = "Passagiere", titel = "Passagierflug nach " .. f.name, text = n .. (if n == 1 then " Fluggast" else " Fluggäste") .. ". Sanft fliegen und weich landen bringt Trinkgeld.",
				von = vonId, nach = f.id, zuladung = math.min(n * 85, d.zuladung), lohn = lohn(weg, 1), ep = math.floor(weg / 160), zeit = 900,
			})
		end
		local t = math.floor(d.zuladung * zufall:NextNumber(0.4, 1) / 10) * 10
		table.insert(liste, {
			id = #liste + 1, art = "Fracht", titel = "Fracht nach " .. f.name, text = WAREN[zufall:NextInteger(1, #WAREN)] .. ", " .. (if t >= 1000 then string.format("%.1f t", t / 1000):gsub("%.", ",") else t .. " kg") .. ". Schaden mindert den Lohn.",
			von = vonId, nach = f.id, zuladung = t, lohn = lohn(weg, if d.fracht then 1.35 else 0.95), ep = math.floor(weg / 170), zeit = 900,
		})
		if i == 1 then
			local o = ORTE[zufall:NextInteger(1, #ORTE)]
			local insel = Welt.Inseln[o.i]
			local w = math.sqrt((insel.x - von.x) ^ 2 + (insel.z - von.z) ^ 2) * 2
			table.insert(liste, {
				id = #liste + 1, art = "Rettung", titel = "Rettung: " .. NOTFAELLE[zufall:NextInteger(1, #NOTFAELLE)],
				text = "Flieg zur " .. o.name .. ", wirf im Tiefflug (unter 250 m über Grund) Hilfsgüter ab und kehre zurück.",
				von = vonId, nach = vonId, zuladung = math.min(120, d.zuladung), lohn = lohn(w, 1.3), ep = math.floor(w / 130), zeit = 720,
				ziel = { x = insel.x, z = insel.z, r = insel.r * 0.8 + 350, h = 250 * Konfig.STUD },
			})
		end
	end
	return liste
end

return M
