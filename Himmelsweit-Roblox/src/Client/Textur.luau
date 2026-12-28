--!strict
--!native
-- Berechnete PBR-Texturen (Farbe, Normalen, Rauheit, Metall) fuer lackiertes Flugzeugblech mit Stoessen und Nieten.
local AssetService = game:GetService("AssetService")
local Gemeinsam = game:GetService("ReplicatedStorage"):WaitForChild("Himmelsweit")
local FlugzeugModell = require(Gemeinsam.FlugzeugModell)
local M = {}
local N = 512
local vorlage: SurfaceAppearance? | false = nil
local gefaerbt: { [string]: SurfaceAppearance } = {}

-- Hoehenbild: 0 = Blech, negativ = Fuge, positiv = Niet
local function hoehe(x: number, y: number): number
	local h = 0
	-- Blechstoesse: ein Raster aus unterschiedlich grossen Tafeln
	local reihe = math.floor(y / 128)
	local vx = (x + reihe * 170) % 256
	local vy = y % 128
	local dx, dy = math.min(vx, 256 - vx), math.min(vy, 128 - vy)
	if dx < 1.2 or dy < 1.2 then
		h -= 1
	end
	-- Nietreihen neben den Stoessen
	if (math.abs(dx - 6) < 1.6 and (y % 10) < 3.2) or (math.abs(dy - 6) < 1.6 and (x % 10) < 3.2) then
		h += 0.45
	end
	return h
end

local function bild(f: (number, number) -> (number, number, number)): EditableImage?
	local e = AssetService:CreateEditableImage({ Size = Vector2.new(N, N) })
	if not e then
		return nil
	end
	local b = buffer.create(N * N * 4)
	local o = 0
	for y = 0, N - 1 do
		for x = 0, N - 1 do
			local r, g, bl = f(x, y)
			buffer.writeu32(b, o, bit32.bor(math.clamp(r, 0, 255) // 1, bit32.lshift(math.clamp(g, 0, 255) // 1, 8), bit32.lshift(math.clamp(bl, 0, 255) // 1, 16), 0xFF000000))
			o += 4
		end
		if y % 64 == 63 then
			task.wait()
		end
	end
	e:WritePixelsBuffer(Vector2.zero, Vector2.new(N, N), b)
	return e
end

local function baue(): SurfaceAppearance?
	local function schmutz(x: number, y: number): number
		-- Rauschen, das an den Raendern zusammenpasst
		local u, v = x / N * 2 * math.pi, y / N * 2 * math.pi
		return math.noise(math.cos(u) * 1.6 + 3, math.sin(u) * 1.6 + math.cos(v) * 1.6, math.sin(v) * 1.6) + 0.5 * math.noise(math.cos(u) * 5, math.sin(u) * 5 + math.cos(v) * 5, math.sin(v) * 5 + 7)
	end
	local farbe = bild(function(x, y)
		local h = hoehe(x, y)
		local w = 246 + schmutz(x, y) * 14 - (if h < 0 then 95 else 0) - (if h > 0 then 10 else 0)
		return w, w, w - 1
	end)
	local normal = bild(function(x, y)
		local gx = hoehe((x + 1) % N, y) - hoehe((x - 1) % N, y)
		local gy = hoehe(x, (y + 1) % N) - hoehe(x, (y - 1) % N)
		local n = Vector3.new(-gx * 0.7, gy * 0.7, 1).Unit
		return 127.5 + n.X * 127, 127.5 + n.Y * 127, 127.5 + n.Z * 127
	end)
	local rau = bild(function(x, y)
		local w = 82 + schmutz(x, y) * 46 + (if hoehe(x, y) < 0 then 90 else 0)
		return w, w, w
	end)
	local metall = AssetService:CreateEditableImage({ Size = Vector2.new(4, 4) })
	if not farbe or not normal or not rau or not metall then
		return nil
	end
	metall:DrawRectangle(Vector2.zero, metall.Size, Color3.new(0.16, 0.16, 0.16), 0, Enum.ImageCombineType.Overwrite)
	return AssetService:CreateSurfaceAppearanceAsync({
		ColorMap = Content.fromObject(farbe), NormalMap = Content.fromObject(normal), RoughnessMap = Content.fromObject(rau), MetalnessMap = Content.fromObject(metall),
	})
end

M.KACHEL = 1 / 5 -- eine Texturkachel je 5 Meter

-- Blech in der gewuenschten Farbe; nil, wenn das Geraet keine Texturen berechnen darf
function M.blech(farbe: Color3): SurfaceAppearance?
	if vorlage == nil then
		vorlage = false
		local ok, s = pcall(baue)
		if ok and s then
			vorlage = s
		end
	end
	if not vorlage then
		return nil
	end
	local k = farbe:ToHex()
	if not gefaerbt[k] then
		local s = (vorlage :: SurfaceAppearance):Clone()
		s.Color = farbe
		gefaerbt[k] = s
	end
	return gefaerbt[k]:Clone()
end

-- ===== Bildseiten der echten Flugzeugmodelle =====
type Seite = { inhalt: Content?, haut: SurfaceAppearance? }
local seiten: { [string]: Seite | false } = {}
local arbeit: { [string]: boolean } = {}
local halten = {} -- Bilder, die im Speicher bleiben muessen

local function pause()
	task.wait()
end

local function alsBild(b: buffer, g: number): Content
	local e = assert(AssetService:CreateEditableImage({ Size = Vector2.new(g, g) }), "Bild nicht erlaubt")
	e:WritePixelsBuffer(Vector2.zero, Vector2.new(g, g), b)
	-- unveraenderliche Fassung braucht weniger Speicher
	local ok, erg, fest = pcall(function()
		return AssetService:CreateDataModelContentAsync(Content.fromObject(e))
	end)
	if ok and erg == Enum.CreateContentResult.Success and fest then
		e:Destroy()
		return fest
	end
	table.insert(halten, e)
	return Content.fromObject(e)
end

-- Normalen und Rauheit aus der Zeichnung ableiten: dunkle Fugen liegen tiefer und sind stumpfer
local function relief(b: buffer): (buffer, buffer)
	local G = FlugzeugModell.SEITE
	local H = G // 2
	local function hell(x: number, y: number): number
		return buffer.readu8(b, ((y % H) * 2 * G + (x % H) * 2) * 4 + 1)
	end
	local nb, rb = buffer.create(H * H * 4), buffer.create(H * H * 4)
	local o = 0
	for y = 0, H - 1 do
		for x = 0, H - 1 do
			local h = hell(x, y)
			local gx = math.clamp((hell(x + 1, y) - hell(x - 1, y)) / 255, -0.22, 0.22)
			local gy = math.clamp((hell(x, y + 1) - hell(x, y - 1)) / 255, -0.22, 0.22)
			local l = 1 / math.sqrt(gx * gx + gy * gy + 1)
			buffer.writeu32(nb, o, bit32.bor((127.5 - gx * l * 127) // 1, bit32.lshift((127.5 + gy * l * 127) // 1, 8), bit32.lshift((127.5 + l * 127) // 1, 16), 0xFF000000))
			-- Lack glaenzt, Gummi und Fugen sind stumpf
			local r = (if h < 45 then 165 else 72) + math.min((math.abs(gx) + math.abs(gy)) * 260, 80) // 1
			buffer.writeu32(rb, o, bit32.bor(r, bit32.lshift(r, 8), bit32.lshift(r, 16), 0xFF000000))
			o += 4
		end
		if y % 64 == 63 then
			pause()
		end
	end
	return nb, rb
end

-- Liefert Farbbild und (auf hoher Stufe) die PBR-Oberflaeche; nil, wenn das Geraet keine Bilder berechnen darf. Kann warten.
function M.seite(id: string, nr: number, pbr: boolean): Seite?
	local k = id .. nr .. tostring(pbr)
	while arbeit[k] do
		task.wait()
	end
	if seiten[k] == nil then
		arbeit[k] = true
		local ok, s = pcall(function(): Seite
			local b = FlugzeugModell.bild(id, nr, pause)
			local farbe = alsBild(b, FlugzeugModell.SEITE)
			if not pbr then
				return { inhalt = farbe }
			end
			local nb, rb = relief(b)
			local H = FlugzeugModell.SEITE // 2
			local mb = buffer.create(4 * 4 * 4)
			for i = 0, 15 do
				buffer.writeu32(mb, i * 4, 0xFF1C1C1C)
			end
			return { inhalt = farbe, haut = AssetService:CreateSurfaceAppearanceAsync({
				ColorMap = farbe, NormalMap = alsBild(nb, H), RoughnessMap = alsBild(rb, H), MetalnessMap = alsBild(mb, 4),
			}) }
		end)
		if not ok then
			warn("Himmelsweit: Bildseite " .. k .. " nicht moeglich, einfache Farben werden benutzt (" .. tostring(s) .. ")")
		end
		seiten[k] = if ok then s else false
		arbeit[k] = nil
	end
	return seiten[k] or nil
end

return M
