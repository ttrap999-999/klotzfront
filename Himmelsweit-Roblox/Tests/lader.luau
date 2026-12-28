-- Laedt die Spielmodule ausserhalb von Roblox (Lune)
local fs, luau, roblox, serde = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox"), require("@lune/serde")
local M = {}
-- Alle Dateien vorab lesen: innerhalb geladener Module darf Lune nicht warten
local text = {}
local function lies(o)
	for _, n in fs.readDir(o) do
		if fs.isDir(o .. "/" .. n) then lies(o .. "/" .. n) else text[o .. "/" .. n] = fs.readFile(o .. "/" .. n) end
	end
end
lies("src/Gemeinsam")
local umg = {}
for _, n in { "Vector3", "CFrame", "Vector2", "Color3", "UDim2", "UDim", "NumberSequence", "NumberRange", "ColorSequence", "Instance" } do
	umg[n] = roblox[n]
end
-- Neue Werte (Zstd) kennt die eingebaute Datenbank evtl. noch nicht
umg.Enum = setmetatable({}, { __index = function(_, k) return if k == "CompressionAlgorithm" then { Zstd = "Zstd" } else roblox.Enum[k] end })
-- EncodingService wie in Roblox: Base64 und Zstd auf Puffern
local TAFEL = {} for i = 1, 64 do TAFEL[("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"):byte(i)] = i - 1 end
M.encoding = {
	Base64Decode = function(_, b)
		local n = buffer.len(b)
		assert(n % 4 == 0, "Base64-Laenge")
		local leer = (if buffer.readu8(b, n - 1) == 61 then 1 else 0) + (if buffer.readu8(b, n - 2) == 61 then 1 else 0)
		local z, o = buffer.create(n // 4 * 3), 0
		for i = 0, n - 4, 4 do
			local w = TAFEL[buffer.readu8(b, i)] * 262144 + TAFEL[buffer.readu8(b, i + 1)] * 4096 + (TAFEL[buffer.readu8(b, i + 2)] or 0) * 64 + (TAFEL[buffer.readu8(b, i + 3)] or 0)
			buffer.writeu8(z, o, w // 65536) buffer.writeu8(z, o + 1, w // 256 % 256) buffer.writeu8(z, o + 2, w % 256)
			o += 3
		end
		local r = buffer.create(o - leer) buffer.copy(r, 0, z, 0, o - leer)
		return r
	end,
	DecompressBuffer = function(_, b, art)
		assert(art and (art == "Zstd" or art.Name == "Zstd"))
		return buffer.fromstring(assert(M.entpackt[buffer.tostring(b)], "unbekanntes Zstd-Paket"))
	end,
}
-- Lune entpackt nur im Hintergrund (mit Warten), Roblox sofort: deshalb alle Pakete vorab entpacken
M.entpackt = {}
for _, id in fs.readDir("src/Gemeinsam/Modelle") do
	local o = "src/Gemeinsam/Modelle/" .. id .. "/"
	for _, n in { "N", "S0", "S1", "S2" } do
		local t, i = "", 1
		while text[o .. n .. "_" .. i .. ".luau"] do
			t ..= text[o .. n .. "_" .. i .. ".luau"]:match('"(.*)"')
			i += 1
		end
		if t ~= "" then
			local roh = buffer.tostring(M.encoding:Base64Decode(buffer.fromstring(t)))
			local e = serde.decompress("zstd", roh)
			M.entpackt[roh] = if type(e) == "buffer" then buffer.tostring(e) else e
		end
	end
end
umg.game = { GetService = function(_, n) assert(n == "EncodingService", n) return M.encoding end }
-- Ordner mit Modulen (Modelle): Kinder sind Pfade
local function ordner(pfad)
	return setmetatable({ pfad = pfad, FindFirstChild = function(_, k)
		return if text[pfad .. "/" .. k .. "/init.luau"] then ordner(pfad .. "/" .. k) elseif text[pfad .. "/" .. k .. ".luau"] then { datei = pfad .. "/" .. k .. ".luau" } else nil
	end }, { __index = function(t, k) return assert(rawget(t, "FindFirstChild")(t, k), "fehlt: " .. k) end })
end
local geladen = {}
function M.lade(name)
	if type(name) == "table" then return luau.load(text[(rawget(name, "datei") or rawget(name, "pfad") .. "/init.luau")])() end
	if geladen[name] then return geladen[name] end
	local eltern = setmetatable({}, { __index = function(_, k) return if k == "Modelle" then ordner("src/Gemeinsam/Modelle") else k end })
	local e = table.clone(umg)
	e.script = { Parent = eltern }
	e.require = M.lade
	local f = luau.load(text["src/Gemeinsam/" .. name .. ".luau"], { debugName = name, environment = e, injectGlobals = true, codegenEnabled = true })
	geladen[name] = f()
	return geladen[name]
end
M.umg = umg
return M
