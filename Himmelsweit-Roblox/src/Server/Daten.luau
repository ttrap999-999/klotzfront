--!strict
-- Spielstaende: laden, speichern, Sperre gegen gleichzeitiges Bearbeiten auf zwei Servern
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Gemeinsam = game:GetService("ReplicatedStorage"):WaitForChild("Himmelsweit")
local Konfig = require(Gemeinsam.Konfig)
local Flugzeuge = require(Gemeinsam.Flugzeuge)

export type Profil = {
	version: number, muenzen: number, ep: number,
	flugzeuge: { [string]: { schaden: { [string]: number }, tank: number } },
	statistik: { fluege: number, landungen: number, beste: number, rettungen: number },
	einstellungen: { [string]: any },
}

local M = {}
M.geaendert = Instance.new("BindableEvent")
local profile: { [Player]: Profil } = {}
local gesperrt: { [Player]: boolean } = {} -- nicht speichern, weil das Laden scheiterte
local speicher: DataStore? = nil
do
	local ok, s = pcall(function()
		return DataStoreService:GetDataStore(Konfig.DATENBANK)
	end)
	if ok then
		speicher = s :: DataStore
	else
		warn("Himmelsweit: Speichern ist aus. In Studio unter Spieleinstellungen > Sicherheit den API-Zugriff erlauben.")
	end
end

local function neu(): Profil
	return {
		version = 1, muenzen = Konfig.START_MUENZEN, ep = 0,
		flugzeuge = { [Konfig.START_FLUGZEUG] = { schaden = {}, tank = 100 } },
		statistik = { fluege = 0, landungen = 0, beste = 0, rettungen = 0 },
		einstellungen = {},
	}
end

local function zahl(w: any, sonst: number): number
	return if type(w) == "number" and w == w and math.abs(w) < 1e12 then w else sonst
end

-- Alte oder beschaedigte Daten in eine gueltige Form bringen
function M.pruefen(d: any): Profil
	local p = neu()
	if type(d) ~= "table" then
		return p
	end
	p.muenzen, p.ep = math.max(math.floor(zahl(d.muenzen, p.muenzen)), 0), math.max(math.floor(zahl(d.ep, 0)), 0)
	if type(d.flugzeuge) == "table" then
		for id, f in d.flugzeuge do
			local muster = Flugzeuge.Nach[id]
			if muster and type(f) == "table" then
				local schaden = {}
				for _, t in Flugzeuge.teile(muster) do
					local w = type(f.schaden) == "table" and f.schaden[t]
					if w then
						schaden[t] = math.clamp(zahl(w, 100), 0, 100)
					end
				end
				p.flugzeuge[id] = { schaden = schaden, tank = math.clamp(zahl(f.tank, 100), 0, 100) }
			end
		end
	end
	if type(d.statistik) == "table" then
		for k in p.statistik :: any do
			(p.statistik :: any)[k] = math.max(zahl(d.statistik[k], 0), 0)
		end
	end
	p.einstellungen = M.einstellungen(d.einstellungen)
	return p
end

function M.einstellungen(e: any): { [string]: any }
	local r = {}
	if type(e) == "table" then
		if Konfig.GRAFIK[e.grafik] and type(e.grafik) == "string" and e.grafik ~= "Reihenfolge" then
			r.grafik = e.grafik
		end
		for _, k in { "hilfe", "umkehrNick", "ton", "bewegung" } do
			if type(e[k]) == "boolean" then
				r[k] = e[k]
			end
		end
		if type(e.empfindlich) == "number" and e.empfindlich == e.empfindlich then
			r.empfindlich = math.clamp(e.empfindlich, 0.4, 2)
		end
	end
	return r
end

local function versuch(f: () -> any): (boolean, any)
	local ok: boolean, erg: any = false, nil
	for i = 1, 4 do
		ok, erg = pcall(f)
		if ok then
			return true, erg
		end
		task.wait(i * 1.5)
	end
	return ok, erg
end

function M.laden(spieler: Player): Profil
	local p: Profil
	if speicher then
		local s = speicher :: DataStore
		local ok, d
		for v = 1, 5 do
			local belegt: any = false
			ok, d = versuch(function()
				return s:UpdateAsync("S_" .. spieler.UserId, function(alt: any)
					alt = alt or {}
					belegt = alt.sperre and alt.sperre.server ~= game.JobId and os.time() - (alt.sperre.zeit or 0) < 300
					if belegt and v < 5 then
						return nil
					end
					belegt = false
					alt.sperre = { server = game.JobId, zeit = os.time() }
					return alt
				end)
			end)
			if not (ok and belegt) then
				break
			end
			task.wait(4)
			if not spieler.Parent then
				break
			end
		end
		if not ok then
			warn("Himmelsweit: Laden fehlgeschlagen: " .. tostring(d))
			gesperrt[spieler] = true
		end
		p = M.pruefen(if ok then d and d.daten else nil)
	else
		p = neu()
		gesperrt[spieler] = true
	end
	profile[spieler] = p
	return p
end

function M.kannSpeichern(spieler: Player): boolean
	return not gesperrt[spieler]
end

function M.hole(spieler: Player): Profil?
	return profile[spieler]
end

function M.speichern(spieler: Player, ende: boolean?)
	local p = profile[spieler]
	if not p or gesperrt[spieler] or not speicher then
		return
	end
	local s = speicher :: DataStore
	local ok, warum = versuch(function()
		return s:UpdateAsync("S_" .. spieler.UserId, function(alt: any)
			if alt and alt.sperre and alt.sperre.server ~= game.JobId then
				return nil -- ein anderer Server hat uebernommen
			end
			return { daten = p, sperre = if ende then nil else { server = game.JobId, zeit = os.time() } }
		end)
	end)
	if not ok then
		warn("Himmelsweit: Speichern fehlgeschlagen: " .. tostring(warum))
	end
end

function M.weg(spieler: Player)
	M.speichern(spieler, true)
	profile[spieler] = nil
	gesperrt[spieler] = nil
end

function M.meldeAenderung(spieler: Player)
	M.geaendert:Fire(spieler)
end

function M.gutschrift(spieler: Player, muenzen: number, ep: number)
	local p = profile[spieler]
	if p then
		p.muenzen = math.max(p.muenzen + math.floor(muenzen), 0)
		p.ep += math.floor(ep)
		M.meldeAenderung(spieler)
	end
end

function M.bezahlen(spieler: Player, preis: number): boolean
	local p = profile[spieler]
	if p and preis >= 0 and p.muenzen >= preis then
		p.muenzen -= math.ceil(preis)
		M.meldeAenderung(spieler)
		return true
	end
	return false
end

function M.start()
	task.spawn(function()
		while true do
			task.wait(Konfig.SPEICHERN_SEKUNDEN)
			for _, s in Players:GetPlayers() do
				task.spawn(M.speichern, s, false)
				task.wait(0.5)
			end
		end
	end)
	game:BindToClose(function()
		if RunService:IsStudio() then
			task.wait(1)
		end
		local offen = 0
		for s in profile do
			offen += 1
			task.spawn(function()
				M.speichern(s, true)
				offen -= 1
			end)
		end
		local t = os.clock()
		while offen > 0 and os.clock() - t < 25 do
			task.wait(0.2)
		end
	end)
end

return M
