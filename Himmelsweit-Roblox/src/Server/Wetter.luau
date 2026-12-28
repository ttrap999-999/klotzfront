--!strict
-- Wetter und Uhrzeit fuer alle Spieler gleich
local Lighting = game:GetService("Lighting")
local Gemeinsam = game:GetService("ReplicatedStorage"):WaitForChild("Himmelsweit")
local Konfig = require(Gemeinsam.Konfig)
local M = {}

M.LAGEN = {
	{ name = "Heiter", wolken = 0.42, regen = 0, nebel = 0, gewitter = 0, wind = 3, gewicht = 4 },
	{ name = "Bewölkt", wolken = 0.68, regen = 0, nebel = 0.1, gewitter = 0, wind = 5, gewicht = 3 },
	{ name = "Regen", wolken = 0.86, regen = 0.7, nebel = 0.3, gewitter = 0, wind = 7, gewicht = 2 },
	{ name = "Nebel", wolken = 0.6, regen = 0, nebel = 0.85, gewitter = 0, wind = 1.5, gewicht = 1 },
	{ name = "Gewitter", wolken = 0.95, regen = 1, nebel = 0.4, gewitter = 1, wind = 10, gewicht = 1 },
}

function M.start(zustand: Configuration, ereignis: RemoteEvent)
	local zufall = Random.new()
	local function setze(l: any)
		local richtung = zufall:NextNumber(0, 2 * math.pi)
		local w = l.wind * zufall:NextNumber(0.6, 1.2)
		zustand:SetAttribute("Lage", l.name)
		zustand:SetAttribute("Wolken", l.wolken)
		zustand:SetAttribute("Regen", l.regen)
		zustand:SetAttribute("Nebel", l.nebel)
		zustand:SetAttribute("Gewitter", l.gewitter)
		zustand:SetAttribute("Wind", Vector3.new(math.sin(richtung) * w, 0, math.cos(richtung) * w)) -- m/s, Richtung wohin
		zustand:SetAttribute("Boeen", l.wind * 0.12)
	end
	-- Uhrzeit = Anfangszeit + vergangene Serverzeit; jeder Client rechnet sie fluessig selbst
	zustand:SetAttribute("ZeitBasis", workspace:GetServerTimeNow() - 9.5 / 24 * Konfig.TAGESLAENGE)
	setze(M.LAGEN[1])
	task.spawn(function()
		while true do
			task.wait(zufall:NextInteger(240, 420))
			local summe = 0
			for _, l in M.LAGEN do
				summe += l.gewicht
			end
			local x = zufall:NextNumber(0, summe)
			for _, l in M.LAGEN do
				x -= l.gewicht
				if x <= 0 then
					setze(l)
					break
				end
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(zufall:NextNumber(5, 16))
			if (zustand:GetAttribute("Gewitter") :: number) > 0 then
				ereignis:FireAllClients("blitz", zufall:NextNumber(0, 2 * math.pi), zufall:NextNumber(1500, 7000), zufall:NextInteger(1, 1e6))
			end
			Lighting.ClockTime = ((workspace:GetServerTimeNow() - (zustand:GetAttribute("ZeitBasis") :: number)) / Konfig.TAGESLAENGE * 24) % 24
		end
	end)
end

return M
