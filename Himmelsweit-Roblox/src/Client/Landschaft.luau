--!strict
--!native
-- Fernsicht (grobe Inselnetze), Baeume (Kopien eines Netzes = GPU-Instancing), Fenster der Hochhaeuser
local CollectionService = game:GetService("CollectionService")
local Gemeinsam = game:GetService("ReplicatedStorage"):WaitForChild("Himmelsweit")
local Konfig = require(Gemeinsam.Konfig)
local Geometrie = require(Gemeinsam.Geometrie)
local Welt = require(Gemeinsam.Welt)
local Netze = require(script.Parent.Netze)
local M = {}
M.stufe = Konfig.GRAFIK.Mittel
local V, C = Vector3.new, Color3.fromRGB

local ordner = Instance.new("Folder")
ordner.Name = "Landschaft"
ordner.Parent = workspace

local uhr = os.clock()
local function pause() -- hoechstens 3 ms Rechenzeit je Bild
	if os.clock() - uhr > 0.003 then
		task.wait()
		uhr = os.clock()
	end
end

-- ===== Fernsicht =====
local T = 2000
local function farbe(h: number, steil: number): Color3
	if h < 3 then
		return C(196, 182, 140)
	elseif steil > 1.05 then
		return if h > 560 then C(92, 92, 98) else C(112, 107, 100)
	elseif h > 600 then
		return C(236, 240, 246)
	elseif h > 380 then
		return C(112, 107, 100)
	elseif steil > 0.6 then
		return C(110, 98, 72)
	end
	return if h > 90 then C(90, 108, 56) else C(84, 112, 50)
end

local fernGang = 0
function M.fernsicht()
	fernGang += 1
	local meins = fernGang
	local n = math.clamp(math.floor(T / (M.stufe.fernland / 3) + 0.5), 6, 20)
	local alt = ordner:FindFirstChild("Fern")
	local o = Instance.new("Folder")
	o.Name = "Fern"
	for _, insel in Welt.Inseln do
		local R = insel.r * 1.2
		for kx = math.floor((insel.x - R) / T), math.floor((insel.x + R) / T) do
			for kz = math.floor((insel.z - R) / T), math.floor((insel.z + R) / T) do
				local s = T / n
				local hoch = false
				local bunt: { Color3 } = {}
				local p, versatz = Netze.vorlage("fern/" .. n .. "/" .. kx .. "/" .. kz, function(): Geometrie.Netz?
					-- Tiefster Wert der Umgebung, damit das grobe Netz unter dem echten Gelaende bleibt
					local h: { { number } } = {}
					for i = 0, 2 * n + 2 do
						h[i] = {}
						for j = 0, 2 * n + 2 do
							h[i][j] = Welt.hoehe(kx * T + (i - 1) * s / 2, kz * T + (j - 1) * s / 2)
						end
						pause()
					end
					local m = Geometrie.neu()
					for i = 0, n do
						for j = 0, n do
							local a, b = 2 * i + 1, 2 * j + 1
							local tief = math.min(h[a][b], h[a - 1][b], h[a + 1][b], h[a][b - 1], h[a][b + 1])
							if tief > -3 then
								hoch = true
							end
							local gx, gz = (h[a + 1][b] - h[a - 1][b]) / s, (h[a][b + 1] - h[a][b - 1]) / s
							table.insert(m.v, V(i * s, tief - 9, j * s))
							table.insert(m.n, V(-gx, 1, -gz).Unit)
							table.insert(m.uv, Vector2.new(i / n, j / n))
							table.insert(bunt, farbe(h[a][b], math.sqrt(gx * gx + gz * gz)))
						end
					end
					if not hoch then
						return nil -- nur Meer
					end
					for i = 0, n - 1 do
						for j = 0, n - 1 do
							local a = i * (n + 1) + j + 1
							local b, c, d = a + 1, a + n + 1, a + n + 2
							table.insert(m.t, { a, b, c } :: any)
							table.insert(m.t, { b, d, c } :: any)
						end
					end
					return m
				end, 1, 1, function()
					return bunt
				end)
				if meins ~= fernGang then
					o:Destroy()
					return
				end
				if p then
					local q = p:Clone() :: MeshPart
					q.CFrame = CFrame.new(kx * T, 0, kz * T) * CFrame.new(versatz)
					q.Material, q.Color = Enum.Material.Grass, C(255, 255, 255)
					q.CastShadow = false
					q.Parent = o
				end
				pause()
			end
		end
	end
	o.Parent = ordner
	if alt then
		alt:Destroy()
	end
end

-- ===== Baeume =====
local function kegel(m: Geometrie.Netz, y0: number, y1: number, r: number, n: number)
	Geometrie.dazu(m, Geometrie.stab(V(0, y0, 0), V(0, y1, 0), r, 0.02, n, true))
end
local ARTEN = {
	{ -- Fichte
		{ C(74, 54, 38), Enum.Material.Wood, function(): Geometrie.Netz
			return Geometrie.stab(V(0, 0, 0), V(0, 1.6, 0), 0.28, 0.2, 5, false)
		end },
		{ C(42, 70, 38), Enum.Material.LeafyGrass, function(): Geometrie.Netz
			local m = Geometrie.neu()
			kegel(m, 1.2, 5, 2.1, 7)
			kegel(m, 3.4, 7.2, 1.6, 7)
			kegel(m, 5.6, 9.4, 1.05, 7)
			return m
		end },
	},
	{ -- Laubbaum
		{ C(88, 68, 50), Enum.Material.Wood, function(): Geometrie.Netz
			return Geometrie.stab(V(0, 0, 0), V(0, 3.4, 0), 0.34, 0.2, 5, false)
		end },
		{ C(78, 106, 44), Enum.Material.LeafyGrass, function(): Geometrie.Netz
			local m = Geometrie.neu()
			for _, k in { { 0, 5, 0, 2.5 }, { 1.4, 4.2, 0.6, 1.7 }, { -1.2, 4.4, -0.9, 1.8 }, { 0.2, 6.6, 0.3, 1.6 } } do
				local prof = {}
				for i = 0, 5 do
					local a = i / 5 * math.pi
					table.insert(prof, { k[4] * -math.cos(a), math.max(k[4] * math.sin(a), 0.01) })
				end
				Geometrie.dazu(m, Geometrie.drehen(prof, 7, CFrame.new(k[1], k[2], k[3])))
			end
			return m
		end },
	},
}

local K = 320 -- Kantenlaenge einer Baumkachel
local kacheln: { [string]: { { teil: BasePart, art: number, st: number } } } = {}
local baumGang = 0
local zahl = 0
local frei: { [string]: { BasePart } } = {}
local WEG = CFrame.new(0, -5000, 0)

local function weg(s: string)
	for _, b in kacheln[s] do
		b.teil.CFrame = WEG
		local k = b.art .. "/" .. b.st
		frei[k] = frei[k] or {}
		table.insert(frei[k], b.teil)
		zahl -= 1
	end
	kacheln[s] = nil
end

local baumOrdner = Instance.new("Folder")
baumOrdner.Name = "Baeume"
baumOrdner.Parent = ordner

local function pflanze(kx: number, kz: number, meins: number)
	local s = kx .. "," .. kz
	local liste = {}
	kacheln[s] = liste
	local z = Random.new(kx * 7919 + kz * 104729)
	-- Dichte so, dass die Gesamtzahl der Stufe in den Kreis passt
	local dichte = M.stufe.baeume * K * K / (math.pi * M.stufe.baumKreis ^ 2) * 1.6
	local wald = math.noise(kx * 0.31, kz * 0.31, 4.4) + 0.75
	local teile, lagen = {}, {}
	for _ = 1, math.floor(dichte * wald + z:NextNumber()) do
		local x, y = (kx + z:NextNumber()) * K, (kz + z:NextNumber()) * K
		local g = z:NextNumber(2.6, 4.4)
		local dreh = z:NextNumber(0, 6.28)
		local h = Welt.hoehe(x, y)
		if h > 9 and h < 520 and not Welt.flughafenBei(x, y, 130) and not Welt.inStadt(x, y, 60) and math.abs(Welt.hoehe(x + 8, y) - h) < 8 then
			local art = if h > 130 or z:NextNumber() < 0.35 then 1 else 2
			for st = 1, 2 do
				local k = art .. "/" .. st
				local p = frei[k] and table.remove(frei[k])
				local a = ARTEN[art][st] :: any
				local v, versatz = Netze.vorlage("baum/" .. k, a[3], 1)
				if not v then
					versatz = V(0, if st == 1 then 1.5 else 5, 0)
				end
				if not p then
					local q: BasePart
					if v then
						q = v:Clone()
					else
						local r = Instance.new("Part")
						r.Shape = if st == 1 then Enum.PartType.Block else Enum.PartType.Ball
						r.Anchored, r.CanCollide, r.CanTouch, r.CanQuery = true, false, false, false
						r.Size = if st == 1 then V(0.6, 3, 0.6) else V(5, 5, 5)
						q = r
					end
					q:SetAttribute("Mass", q.Size)
					q.Color, q.Material, q.CastShadow = a[1], a[2], st == 2 and M.stufe.schatten
					q.Parent = baumOrdner
					p = q
				end
				local q = p :: BasePart
				q.Size = (q:GetAttribute("Mass") :: Vector3) * g
				table.insert(teile, q)
				table.insert(lagen, CFrame.new(x, h - 0.6, y) * CFrame.Angles(0, dreh, 0) * CFrame.new(versatz * g))
				table.insert(liste, { teil = q, art = art, st = st })
				zahl += 1
			end
		end
		pause()
		if meins ~= baumGang then
			return
		end
	end
	if #teile > 0 then
		workspace:BulkMoveTo(teile, lagen, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function baumLauf(meins: number)
	while meins == baumGang do
		local k = workspace.CurrentCamera.CFrame.Position
		local kreis = M.stufe.baumKreis
		local hoch = k.Y - math.max(Welt.boden(k.X, k.Z), 0)
		local soll: { { number } } = {}
		if hoch < kreis * 1.2 then
			local r = math.ceil(kreis / K)
			local mx, mz = math.floor(k.X / K), math.floor(k.Z / K)
			for i = -r, r do
				for j = -r, r do
					local w = i * i + j * j
					if w <= r * r then
						table.insert(soll, { mx + i, mz + j, w })
					end
				end
			end
			table.sort(soll, function(a: { number }, b: { number })
				return a[3] < b[3]
			end)
		end
		local halten = {}
		for _, e in soll do
			halten[e[1] .. "," .. e[2]] = true
		end
		for s in table.clone(kacheln) :: any do
			if not halten[s] then
				weg(s)
			end
		end
		for _, e in soll do
			if not kacheln[e[1] .. "," .. e[2]] then
				pflanze(e[1], e[2], meins)
				if meins ~= baumGang then
					return
				end
			end
		end
		task.wait(1)
	end
end

function M.baeume()
	baumGang += 1
	for s in table.clone(kacheln) :: any do
		weg(s)
	end
	for _, l in frei do
		for _, p in l do
			p:Destroy()
		end
	end
	table.clear(frei)
	baumOrdner:ClearAllChildren()
	task.spawn(baumLauf, baumGang)
end

-- ===== Fenster an den Hochhaeusern =====
local fenster: { MeshPart } = {}
local fertig: { [Instance]: boolean } = {}
local function fensterNetz(g: Vector3, saat: number, leuchtend: boolean): Geometrie.Netz
	local m = Geometrie.neu()
	local z = Random.new(saat)
	local stock = if M.stufe.pbr then 14 else 22
	local spalten = if M.stufe.pbr then 6 else 4
	for seite = 0, 3 do
		local b, t = (if seite % 2 == 0 then g.X else g.Z), (if seite % 2 == 0 then g.Z else g.X) / 2 + 0.25
		local cf = CFrame.Angles(0, seite * math.pi / 2, 0)
		local schritt = (b - 8) / spalten
		for y = 10, g.Y - 10, stock do
			for s = 0, spalten - 1 do
				if (z:NextNumber() < 0.38) == leuchtend then
					local x0, x1 = -b / 2 + 4 + s * schritt + 1.2, -b / 2 + 4 + (s + 1) * schritt - 1.2
					local y0, y1 = y - g.Y / 2, y - g.Y / 2 + stock * 0.55
					local a = #m.v
					for _, p in { V(x0, y0, t), V(x1, y0, t), V(x1, y1, t), V(x0, y1, t) } do
						table.insert(m.v, cf * p)
						table.insert(m.n, cf * V(0, 0, 1))
						table.insert(m.uv, Vector2.zero)
					end
					table.insert(m.t, { a + 1, a + 2, a + 3 } :: any)
					table.insert(m.t, { a + 1, a + 3, a + 4 } :: any)
				end
			end
		end
	end
	return m
end

local hell: boolean? = nil
function M.fensterLicht(nacht: boolean)
	if nacht == hell then
		return
	end
	hell = nacht
	for _, p in fenster do
		p.Material = if nacht then Enum.Material.Neon else Enum.Material.Glass
		p.Color = if nacht then C(255, 214, 140) else C(58, 76, 92)
	end
end

local function haus(i: Instance)
	local p = i :: BasePart
	if fertig[p] then
		return
	end
	fertig[p] = true
	for nr = 1, 2 do
		local v, versatz = Netze.vorlage(string.format("haus/%d/%d/%d/%s", p.Size.Y, (p.Position.X // 10) % 3, nr, tostring(M.stufe.pbr)), function()
			return fensterNetz(p.Size, p.Size.Y * 10 + (p.Position.X // 10) % 3, nr == 2)
		end, 1)
		if v then
			local q = v:Clone() :: MeshPart
			q.CFrame = p.CFrame * CFrame.new(versatz)
			q.CastShadow = false
			q.Material, q.Color, q.Reflectance = Enum.Material.Glass, C(58, 76, 92), 0.12
			q.Parent = ordner
			if nr == 2 then
				table.insert(fenster, q)
				hell = nil
			end
		end
	end
end

function M.start()
	task.spawn(function()
		M.fernsicht()
	end)
	M.baeume()
	task.spawn(function()
		for _, h in CollectionService:GetTagged("Gebaeude") do
			haus(h)
			task.wait()
		end
		CollectionService:GetInstanceAddedSignal("Gebaeude"):Connect(haus)
	end)
end

return M
