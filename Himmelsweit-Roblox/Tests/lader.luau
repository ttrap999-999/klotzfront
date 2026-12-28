-- Laedt die Spielmodule ausserhalb von Roblox (Lune)
local fs, luau, roblox = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox")
local M = {}
local umg = {}
for _, n in { "Vector3", "CFrame", "Vector2", "Color3", "UDim2", "UDim", "NumberSequence", "NumberRange", "ColorSequence", "Instance", "Enum" } do
	umg[n] = roblox[n]
end
local geladen = {}
function M.lade(name)
	if geladen[name] then return geladen[name] end
	local eltern = setmetatable({}, { __index = function(_, k) return k end })
	local e = table.clone(umg)
	e.script = { Parent = eltern }
	e.require = M.lade
	local f = luau.load(fs.readFile("src/Gemeinsam/" .. name .. ".luau"), { debugName = name, environment = e, injectGlobals = true })
	geladen[name] = f()
	return geladen[name]
end
M.umg = umg
return M
