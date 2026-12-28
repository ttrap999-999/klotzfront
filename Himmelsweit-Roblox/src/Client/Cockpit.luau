--!strict
-- Eigenes Cockpit: bewegliche Hebel, Knoepfe, Steuerhoerner, Pedale und Bildschirme. Anklicken bedient sie.
local UserInputService = game:GetService("UserInputService")
local Gemeinsam = game:GetService("ReplicatedStorage"):WaitForChild("Himmelsweit")
local Konfig = require(Gemeinsam.Konfig)
local Flugzeuge = require(Gemeinsam.Flugzeuge)
local CockpitForm = require(Gemeinsam.CockpitForm)
local Netze = require(script.Parent.Netze)
local Anzeigen = require(script.Parent.Anzeigen)

local S = Konfig.STUD
local M = {}
M.stufe = Konfig.GRAFIK.Mittel
M.schalten = nil :: ((string, number) -> ())? -- (Name, 1 | -1)
M.hinweis = ""

local STOFF = { Metal = Enum.Material.Metal, Glass = Enum.Material.Glass, Neon = Enum.Material.Neon, Fabric = Enum.Material.Fabric, Leather = Enum.Material.Leather, Rubber = Enum.Material.Rubber } :: { [string]: Enum.Material }
local ordner: Folder? = nil
local stuecke: { any } = {}
local teile: { BasePart }, lagen: { CFrame } = {}, {}
local schirme: { { zeichne: (any) -> (), teil: BasePart } } = {}
local klick: { [BasePart]: string } = {}
local gang = 0
local trimmWinkel, letzteTrimmung = 0, 0
local seit, reihum = 0, 0

M.NAMEN = {
	schub = "Schub", klappen = "Klappen", stoerklappen = "Bremsklappen", fahrwerk = "Fahrwerk", park = "Parkbremse", umkehr = "Schubumkehr", trimmung = "Trimmung",
	motor = "Triebwerke an/aus", licht = "Lichter", blitz = "Blitzlichter", regen = "Scheibenwischer", ap = "Autopilot", tempomat = "Tempomat", kurs = "Kurs halten", hoehe = "Höhe halten",
	nav = "Route zum Ziel", anflug = "Automatische Landung", zFahrt = "Geschwindigkeit wählen", zKurs = "Kurs wählen", zHoehe = "Höhe wählen", zVs = "Höhe wählen (fein)",
} :: { [string]: string }

function M.weg()
	gang += 1
	if ordner then
		ordner:Destroy()
	end
	ordner = nil
	table.clear(stuecke)
	table.clear(teile)
	table.clear(lagen)
	table.clear(schirme)
	table.clear(klick)
end

function M.bauen(d: Flugzeuge.Daten)
	M.weg()
	local meins = gang
	local o = Instance.new("Folder")
	o.Name = "Cockpit"
	ordner = o
	local form, sch = CockpitForm.baue(d)
	for _, s in sch do
		local p = Instance.new("Part")
		p.Name = "Schirm"
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Size = Vector3.new(s.groesse.X * S, s.groesse.Y * S, 0.02)
		p.Color, p.Material = Color3.fromRGB(5, 6, 8), Enum.Material.SmoothPlastic
		p.Parent = o
		table.insert(teile, p)
		table.insert(stuecke, { gelenk = CFrame.new(s.lage.Position * S) * s.lage.Rotation, mitte = CFrame.identity, art = nil })
		table.insert(schirme, { zeichne = Anzeigen.schirm(s.name, p, d), teil = p })
	end
	o.Parent = workspace
	for i, t in form do
		local v, mitte = Netze.vorlage("cockpit/" .. d.id .. "/" .. i, function()
			return t.netz
		end, S)
		if gang ~= meins then
			return
		end
		if not v and Netze.moeglich then
			continue
		end
		local p: BasePart
		if v then
			p = v:Clone()
		else
			break
		end
		p.Color, p.Material = Color3.new(t.farbe[1], t.farbe[2], t.farbe[3]), STOFF[t.stoff] or Enum.Material.SmoothPlastic
		p.CastShadow = false
		p.Reflectance = t.glanz * 0.4
		p.CanQuery = true -- fuer Mausklicks; die Flugphysik blendet diesen Ordner aus
		p.Parent = o
		if t.klick then
			klick[p] = t.klick
		end
		table.insert(teile, p)
		table.insert(stuecke, { gelenk = CFrame.new(t.gelenk.Position * S) * t.gelenk.Rotation, mitte = CFrame.new(mitte), art = t.art, teil = p })
	end
	if not Netze.moeglich then
		-- schlichtes Brett, wenn Netze gesperrt sind
		for _, w in { { Vector3.new(2.2, 0.5, 0.05), CFrame.new(-d.form.cockpit.x, -0.5, -0.98) }, { Vector3.new(2.2, 0.04, 0.4), CFrame.new(-d.form.cockpit.x, -0.24, -0.95) } } do
			local p = Instance.new("Part")
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
			p.Size, p.Color = (w[1] :: Vector3) * S, Color3.fromRGB(45, 48, 52)
			p.Parent = o
			table.insert(teile, p)
			table.insert(stuecke, { gelenk = CFrame.new((w[2] :: CFrame).Position * S), mitte = CFrame.identity })
		end
	end
end

-- Was liegt unter dem Zeiger?
function M.unter(x: number, y: number): string?
	local k = workspace.CurrentCamera
	if not ordner or not k then
		return nil
	end
	local strahl = k:ViewportPointToRay(x, y)
	local par = RaycastParams.new()
	par.FilterType = Enum.RaycastFilterType.Include
	par.FilterDescendantsInstances = { ordner :: Instance }
	local r = workspace:Raycast(strahl.Origin, strahl.Direction * 12, par)
	return r and klick[r.Instance :: BasePart]
end

local rad = math.rad
local AN: { [string]: (any) -> boolean } = {
	ap = function(s) return s.pilot.an end,
	tempomat = function(s) return s.pilot.fahrt end,
	kurs = function(s) return s.pilot.kurs end,
	hoehe = function(s) return s.pilot.hoehe end,
	nav = function(s) return s.pilot.nav end,
	anflug = function(s) return s.pilot.anflug end,
}

function M.schritt(dt: number, auge: CFrame, s: any, sichtbar: boolean)
	local o = ordner
	if not o then
		return
	end
	local soll = if sichtbar then workspace else nil
	if o.Parent ~= soll then
		o.Parent = soll
	end
	if not sichtbar then
		return
	end
	local glas = s.d.glas
	trimmWinkel += (s.trimmung - letzteTrimmung) * 14
	letzteTrimmung = s.trimmung
	local n = #teile
	for i = 1, n do
		local q = stuecke[i]
		local g: CFrame = q.gelenk
		local a: string? = q.art
		if a then
			local e = a:sub(-1)
			local art = if e == "2" and a ~= "schub2" and a ~= "umkehr2" then a:sub(1, -2) else a
			if art:sub(1, 5) == "schub" then
				g *= CFrame.Angles(rad(28 - s.schub * 62), 0, 0)
			elseif art:sub(1, 6) == "umkehr" then
				g *= CFrame.Angles(rad(28 - s.schub * 62), 0, 0) * CFrame.Angles(if s.umkehr then rad(35) else 0, 0, 0)
			elseif art == "klappe" then
				g *= CFrame.Angles(rad(-28 + s.klappen * 60), 0, 0)
			elseif art == "stoer" then
				g *= CFrame.Angles(rad(-28 + s.stoer * 60), 0, 0)
			elseif art == "trimm" then
				g *= CFrame.Angles(trimmWinkel, 0, 0)
			elseif art == "park" then
				g *= CFrame.new(0, if s.parkbremse then 0.06 else 0, 0)
			elseif art == "fahrwerk" then
				g *= CFrame.new(0, (if s.fahrwerkHebel then -0.07 else 0.07) * S, 0)
			elseif art == "saeule" then
				g *= CFrame.Angles(-s.nick * rad(-9), 0, 0)
			elseif art == "horn" then
				if glas then
					g = CFrame.new(0, 0, s.nick * 0.1 * S) * g * CFrame.Angles(0, 0, -s.roll * rad(65))
				else
					g *= CFrame.new(0, 0, s.nick * 0.09 * S) * CFrame.Angles(0, 0, -s.roll * rad(75))
				end
			elseif art == "stick" then
				g *= CFrame.Angles(s.nick * rad(16), 0, -s.roll * rad(18))
			elseif art == "pedalL" then
				g *= CFrame.new(0, 0, s.gier * 0.08 * S)
			elseif art == "pedalR" then
				g *= CFrame.new(0, 0, -s.gier * 0.08 * S)
			elseif art == "zug" then
				g *= CFrame.new(0, 0, -s.schub * 0.085 * S)
			elseif art == "gemisch" then
				g *= CFrame.new(0, 0, if s.an then 0 else 0.05 * S)
			elseif art == "klappenschalter" then
				g *= CFrame.new(0, -s.klappen * 0.075 * S, 0)
			elseif art:sub(1, 6) == "knopf_" then
				local p = s.pilot
				local w = if art == "knopf_zFahrt" then p.zFahrt / 10 elseif art == "knopf_zKurs" then p.zKurs / 20 elseif art == "knopf_zHoehe" then p.zHoehe / 300 else p.zHoehe / 60
				g *= CFrame.Angles(0, 0, -w)
			elseif art:sub(1, 5) == "kipp_" then
				local name = art:sub(6)
				local an = if name == "motor" then s.an elseif name == "licht" then s.licht elseif name == "park" then s.parkbremse elseif name == "blitz" then s.blitz else s.wischer
				g *= CFrame.Angles(if an then rad(-24) else rad(24), 0, 0)
			elseif art:sub(1, 6) == "lampe_" then
				local name = art:sub(7)
				local an: boolean
				if name == "rad" then
					an = s.fahrwerk > 0.95 and (s.schaden.Fahrwerk or 100) > 0
				else
					an = AN[name] ~= nil and AN[name](s)
				end
				local m = if an then Enum.Material.Neon else Enum.Material.SmoothPlastic
				if q.teil.Material ~= m then
					q.teil.Material = m
					q.teil.Color = if an then Color3.fromRGB(70, 255, 100) else Color3.fromRGB(26, 40, 28)
				end
			end
		end
		lagen[i] = auge * g * q.mitte
	end
	if n > 0 then
		workspace:BulkMoveTo(teile, lagen, Enum.BulkMoveMode.FireCFrameChanged)
	end
	-- Bildschirme reihum zeichnen, damit kein Bild lange dauert
	seit += dt
	if seit > 1 / (M.stufe.anzeigeHz * math.max(#schirme, 1)) and #schirme > 0 then
		seit = 0
		local mal = math.max(1, math.floor(M.stufe.anzeigeHz * #schirme * dt + 0.5))
		for _ = 1, math.min(mal, #schirme) do
			reihum = reihum % #schirme + 1
			schirme[reihum].zeichne(s)
		end
	end
	if UserInputService.MouseEnabled then
		local m = UserInputService:GetMouseLocation()
		local u = M.unter(m.X, m.Y)
		M.hinweis = if u then (M.NAMEN[u] or u) else ""
	end
end

return M
