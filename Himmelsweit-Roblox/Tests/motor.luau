-- Kleine Nachbildung der Roblox-Engine fuer Lune: Instanzen (Eigenschaften gegen Robloxs Klassendatenbank geprueft),
-- Ereignisse, Zeitplaner mit virtueller Zeit, einfache Physik. Damit laufen Server und Client zusammen ohne Studio.
local texte = {}
local fs, luau, roblox = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox")
local E = { zeit = 0, fehler = {}, unbekannt = {}, warnungen = {}, aufrufe = {} }
local V3, CF = roblox.Vector3, roblox.CFrame

-- ===== Zeitplaner =====
local plan = {}
local function lauf(co, ...)
	local r = table.pack(coroutine.resume(co, ...))
	if not r[1] then
		local t = tostring(r[2]) .. "\n" .. debug.traceback(co)
		if not E.fehler[t] then print("LAUFZEITFEHLER: " .. t:sub(1, 700)) end
		E.fehler[t] = (E.fehler[t] or 0) + 1
	end
end
local function faden(f, ...)
	local co = if type(f) == "thread" then f else coroutine.create(f)
	lauf(co, ...)
	return co
end
local function spaeter(t, co, ...)
	table.insert(plan, { t = E.zeit + t, co = co, a = table.pack(...), n = #plan })
end
local aufgabe = {
	spawn = faden,
	defer = function(f, ...) local co = if type(f) == "thread" then f else coroutine.create(f) spaeter(0, co, ...) return co end,
	delay = function(t, f, ...) local co = coroutine.create(f) spaeter(t or 0, co, ...) return co end,
	wait = function(t) spaeter(math.max(t or 0, 1 / 240), coroutine.running(), t or 0) return coroutine.yield() end,
	cancel = function() end,
}
E.task = aufgabe

-- ===== Ereignisse =====
local function signal(name)
	local s = { h = {}, name = name }
	function s:Connect(f)
		assert(type(f) == "function", "Connect braucht eine Funktion: " .. tostring(name))
		local v = { f = f, Connected = true }
		function v:Disconnect() self.Connected = false local i = table.find(s.h, v) if i then table.remove(s.h, i) end end
		table.insert(s.h, v)
		return v
	end
	function s:Once(f) local v v = s:Connect(function(...) v:Disconnect() f(...) end) return v end
	function s:Wait() local co = coroutine.running() s:Once(function(...) lauf(co, ...) end) return coroutine.yield() end
	function s.feuer(...) for _, v in table.clone(s.h) do if v.Connected then faden(v.f, ...) end end end
	return s
end

-- ===== Instanzen =====
local roh = setmetatable({}, { __mode = "k" })
local MT = {}
local tags, tagSig = {}, {}
local ERBE = {}
local function istA(k, a)
	ERBE[k] = ERBE[k] or {}
	if ERBE[k][a] == nil then
		local ok, r = pcall(function() return roblox.Instance.new(k):IsA(a) end)
		ERBE[k][a] = ok and r or k == a
	end
	return ERBE[k][a]
end
local EREIGNIS = {} for _, n in { "Touched", "Activated", "InputBegan", "InputEnded", "InputChanged", "Triggered", "Died", "PlayerAdded", "PlayerRemoving", "CharacterAdded", "Heartbeat", "PreSimulation", "RenderStepped", "Stepped", "OnServerEvent", "OnClientEvent", "Event", "ChildAdded", "ChildRemoved", "TouchPinch", "JumpRequest", "Completed", "Destroying", "AncestryChanged" } do EREIGNIS[n] = true end
local NEUER = { -- kennt die eingebaute Klassendatenbank evtl. noch nicht; gegen die Doku geprueft
	UnreliableRemoteEvent = "RemoteEvent",
}
local METHODE = {}
local function neu(klasse)
	local echt = NEUER[klasse] or klasse
	local ok, i = pcall(roblox.Instance.new, echt)
	if not ok then error("Unbekannte Klasse " .. klasse, 3) end
	local p = setmetatable({}, MT)
	roh[p] = { i = i, k = klasse, w = {}, kinder = {}, eltern = nil, attr = {}, sig = {}, tot = false }
	if istA(klasse, "BasePart") then
		roh[p].w.AssemblyLinearVelocity, roh[p].w.AssemblyAngularVelocity = V3.zero, V3.zero
		roh[p].w.LocalTransparencyModifier = 0
		roh[p].w.CFrame = CF.identity
	end
	if istA(klasse, "GuiObject") then roh[p].w.AbsoluteSize, roh[p].w.AbsolutePosition = roblox.Vector2.new(200, 200), roblox.Vector2.zero end
	return p
end
local function sig(r, n)
	if not r.sig[n] then r.sig[n] = signal(r.k .. "." .. n) end
	return r.sig[n]
end
local function kind(r, name)
	for _, k in r.kinder do if roh[k].name == name then return k end end
	return nil
end
local function setzeEltern(p, neuE)
	local r = roh[p]
	if r.tot and neuE then error("Parent ist gesperrt (zerstoert): " .. r.name, 3) end
	if r.eltern == neuE then return end
	local alt = r.eltern
	local warDrin = alt and METHODE.IsDescendantOf(p, E.game)
	if alt then
		local a = roh[alt]
		table.remove(a.kinder, table.find(a.kinder, p))
		if a.sig.ChildRemoved then a.sig.ChildRemoved.feuer(p) end
	end
	r.eltern = neuE
	if neuE then
		local n = roh[neuE]
		assert(n, "Parent ist keine Instanz")
		table.insert(n.kinder, p)
		if n.sig.ChildAdded then n.sig.ChildAdded.feuer(p) end
	end
	local drin = neuE and METHODE.IsDescendantOf(p, E.game)
	if warDrin ~= (drin or nil) and (warDrin or drin) then
		local function rek(q)
			local x = roh[q]
			for t in x.tags or {} do
				local s = tagSig[t .. (drin and "+" or "-")]
				if s then s.feuer(q) end
			end
			for _, k in table.clone(x.kinder) do rek(k) end
		end
		rek(p)
	end
end
MT.__tostring = function(p) return roh[p].name or roh[p].k end
MT.__index = function(p, k)
	local r = roh[p]
	if k == "Parent" then return r.eltern elseif k == "Name" then return r.name or r.k elseif k == "ClassName" then return r.k end
	local m = METHODE[k]
	if m then return m end
	if EREIGNIS[k] then return sig(r, k) end
	local w = r.w[k]
	if w ~= nil then return w end
	if k == "Position" and istA(r.k, "BasePart") then return r.w.CFrame.Position end
	if k == "AssemblyMass" then return 50 end
	if k == "PrimaryPart" or k == "Occupant" or k == "Character" or k == "Adornee" or k == "CameraSubject" then return nil end
	if E.klassen[r.k] and E.klassen[r.k][k] ~= nil then return E.klassen[r.k][k] end
	local ki = kind(r, k)
	if ki then return ki end
	local ok, v = pcall(function() return r.i[k] end)
	if ok then return v end
	error(k .. " gibt es nicht in " .. r.k .. " '" .. tostring(r.name) .. "'", 2)
end
MT.__newindex = function(p, k, v)
	local r = roh[p]
	if k == "Parent" then setzeEltern(p, v) return end
	if k == "Name" then r.name = v return end
	if k == "OnServerInvoke" then r.w[k] = v return end
	if roh[v] then
		r.w[k] = v
		return
	end
	if E.klassen[r.k] then r.w[k] = v if r.sig["p:" .. k] then r.sig["p:" .. k].feuer() end return end
	if k == "Position" and istA(r.k, "BasePart") then r.w.CFrame = CF.new(v) * r.w.CFrame.Rotation return end
	if k == "WorldPosition" or k == "AssemblyLinearVelocity" or k == "AssemblyAngularVelocity" or k == "LocalTransparencyModifier" or k == "CFrame" then
		assert(k == "LocalTransparencyModifier" or v.X == v.X, "NaN in " .. k)
		r.w[k] = v
		return
	end
	if v == nil then r.w[k] = nil return end
	local ok, f = pcall(function() r.i[k] = v end)
	if not ok then
		local t = r.k .. "." .. tostring(k) .. " = " .. typeof(v) .. ": " .. tostring(f):match("[^\n]*")
		E.unbekannt[t] = (E.unbekannt[t] or 0) + 1
	end
	r.w[k] = v
	if r.sig["p:" .. k] then r.sig["p:" .. k].feuer() end
end
MT.__eq = rawequal

function METHODE.IsA(p, a) return istA(NEUER[roh[p].k] or roh[p].k, a) or a == "PostEffect" and roh[p].k:find("Effect") ~= nil end
function METHODE.GetChildren(p) return table.clone(roh[p].kinder) end
function METHODE.GetDescendants(p) local l = {} local function rek(q) for _, k in roh[q].kinder do table.insert(l, k) rek(k) end end rek(p) return l end
function METHODE.FindFirstChild(p, n) return kind(roh[p], n) end
function METHODE.FindFirstChildOfClass(p, n) for _, k in roh[p].kinder do if roh[k].k == n then return k end end return nil end
function METHODE.WaitForChild(p, n, t)
	local e = E.zeit + (t or 30)
	while not kind(roh[p], n) do
		if E.zeit > e then if not t then error("WaitForChild haengt: " .. n) end return nil end
		aufgabe.wait(1 / 60)
	end
	return kind(roh[p], n)
end
function METHODE.IsDescendantOf(p, a) local q = roh[p].eltern while q do if q == a then return true end q = roh[q].eltern end return false end
function METHODE.Destroy(p)
	local r = roh[p]
	for _, k in table.clone(r.kinder) do METHODE.Destroy(k) end
	setzeEltern(p, nil)
	r.tot = true
end
function METHODE.ClearAllChildren(p) for _, k in table.clone(roh[p].kinder) do METHODE.Destroy(k) end end
function METHODE.Clone(p)
	local r = roh[p]
	local q = neu(r.k)
	local s = roh[q]
	s.i, s.name = r.i:Clone(), r.name
	s.w, s.attr, s.tags = table.clone(r.w), table.clone(r.attr), r.tags and table.clone(r.tags)
	for _, k in r.kinder do setzeEltern(METHODE.Clone(k), q) end
	return q
end
function METHODE.GetAttribute(p, k) return roh[p].attr[k] end
local OKATTR = { string = true, number = true, boolean = true, ["nil"] = true, Vector3 = true, Vector2 = true, CFrame = true, Color3 = true }
function METHODE.SetAttribute(p, k, v)
	assert(k:match("^[%w_]+$") and #k <= 100, "Attributname ungueltig: " .. k)
	assert(OKATTR[typeof(v)], "Attributtyp " .. typeof(v))
	local r = roh[p]
	if r.attr[k] == v then return end
	r.attr[k] = v
	local s = r.sig["a:" .. k]
	if s then s.feuer() end
end
function METHODE.GetAttributeChangedSignal(p, k) return sig(roh[p], "a:" .. k) end
function METHODE.GetPropertyChangedSignal(p, k) return sig(roh[p], "p:" .. k) end
-- Figuren und Fahrzeuge
function METHODE.PivotTo(p, cf) for _, k in METHODE.GetDescendants(p) do if METHODE.IsA(k, "BasePart") then roh[k].w.CFrame = cf end end end
function METHODE.Sit(p, h) assert(roh[h].k == "Humanoid") roh[p].w.Occupant = h roh[h].w.Sit = true end
function METHODE.SetNetworkOwner(p) assert(not p.Anchored, "SetNetworkOwner auf verankertem Teil") assert(METHODE.IsDescendantOf(p, E.game), "SetNetworkOwner ausserhalb der Welt") end
function METHODE.SetStateEnabled() end
function METHODE.Emit(_, n) assert(type(n) == "number") end
function METHODE.Play(p) local s = roh[p].sig.Completed if s then aufgabe.delay(0.2, s.feuer) end end
-- Netz: Werte werden wie bei Roblox kopiert und geprueft
local function kopie(v, tief)
	local t = type(v)
	if t == "function" or t == "thread" then error("Funktion kann nicht gesendet werden") end
	if t ~= "table" or roh[v] then return v end
	if getmetatable(v) then return v end
	local n, z, s = {}, false, false
	for k, w in v do
		if type(k) == "number" then z = true else s = true end
		n[k] = kopie(w, tief)
	end
	if z and s then error("Gemischte Tabelle kann nicht gesendet werden") end
	return n
end
local function paket(...) local a = table.pack(...) for i = 1, a.n do a[i] = kopie(a[i]) end return a end
function METHODE.FireClient(p, s, ...) assert(s == E.spieler, "FireClient ohne Spieler") local a = paket(...) aufgabe.delay(0.03, function() sig(roh[p], "OnClientEvent").feuer(table.unpack(a, 1, a.n)) end) end
function METHODE.FireAllClients(p, ...) METHODE.FireClient(p, E.spieler, ...) end
function METHODE.FireServer(p, ...) local a = paket(...) aufgabe.delay(0.03, function() sig(roh[p], "OnServerEvent").feuer(E.spieler, table.unpack(a, 1, a.n)) end) end
function METHODE.InvokeServer(p, ...)
	local a = paket(...)
	aufgabe.wait(0.03)
	while not roh[p].w.OnServerInvoke do aufgabe.wait(0.1) end
	local r = paket(roh[p].w.OnServerInvoke(E.spieler, table.unpack(a, 1, a.n)))
	aufgabe.wait(0.03)
	return table.unpack(r, 1, r.n)
end
function METHODE.Fire(p, ...) sig(roh[p], "Event").feuer(...) end

-- ===== Dienste =====
local function dienst(name, m, name2)
	local d = neu("Folder")
	roh[d].k = name
	roh[d].name = name2 or name
	E.klassen[name] = m
	return d
end
E.klassen = {}
local eigeneMethoden = {}
E.game = dienst("DataModel", { JobId = "Test", GetService = function(_, n) return assert(E.dienste[n], "Dienst fehlt: " .. n) end, BindToClose = function(_, f) E.schliessen = f end })
E.dienste = {}
local function lege(name, m) local d = dienst(name, m) E.dienste[name] = d setzeEltern(d, E.game) return d end
local ws
local flug = {}
local function nichts() end
ws = lege("Workspace", {
	Gravity = 196.2,
	GetServerTimeNow = function() return 1.7e9 + E.zeit end,
	BulkMoveTo = function(_, t, c) assert(#t == #c, "BulkMoveTo: Laengen verschieden") for i, p in t do assert(c[i].X == c[i].X, "NaN") roh[p].w.CFrame = c[i] end E.aufrufe.bewegt = (E.aufrufe.bewegt or 0) + #t end,
	Raycast = function(_, o, r)
		if E.strahl then return E.strahl(o, r) end
		return nil
	end,
})
local ter = neu("Folder") roh[ter].k = "Terrain" roh[ter].name = "Terrain"
E.klassen.Terrain = {
	SetMaterialColor = nichts,
	FillBlock = function(_, cf, g, m) assert(g.X > 0 and g.Y > 0 and g.Z > 0 and typeof(m) == "EnumItem") E.aufrufe.FillBlock = (E.aufrufe.FillBlock or 0) + 1 end,
	WriteVoxels = function(_, reg, a, m, o)
		local g = reg.Size / 4
		assert(a == 4 and #m == g.X and #m[1] == g.Y and #m[1][1] == g.Z and #o == g.X and #o[1] == g.Y and #o[1][1] == g.Z, "WriteVoxels: Groesse passt nicht")
		assert(g.X * g.Y * g.Z <= 4194304, "WriteVoxels zu gross")
		E.aufrufe.WriteVoxels = (E.aufrufe.WriteVoxels or 0) + 1
	end,
}
setzeEltern(ter, ws)
roh[ws].w.Terrain = ter
local kam = neu("Camera")
E.klassen.Camera = { ViewportSize = roblox.Vector2.new(1920, 1080), CFrame = CF.new(0, 60, 0), FieldOfView = 70, ViewportPointToRay = function() return { Origin = E.zeiger and E.zeiger.o or V3.zero, Direction = E.zeiger and E.zeiger.d or V3.zAxis } end }
setzeEltern(kam, ws)
roh[ws].w.CurrentCamera = kam
E.kamera = kam
lege("ReplicatedStorage", {}) lege("ServerScriptService", {}) lege("SoundService", {}) lege("StarterGui", { SetCoreGuiEnabled = nichts })
lege("Lighting", { ClockTime = 12 })
lege("ReplicatedFirst", { RemoveDefaultLoadingScreen = nichts })
local spieler = lege("Players", { GetPlayers = function() return if E.spieler and roh[E.spieler].eltern then { E.spieler } else {} end })
local rs = lege("RunService", { IsStudio = function() return true end, BindToRenderStep = function(_, _, _, f) E.bild = f end })
E.dienste.Debris = dienst("Debris", { AddItem = function(_, i, t) assert(roh[i]) aufgabe.delay(t or 10, function() if not roh[i].tot then i:Destroy() end end) end })
lege("GuiService", { IsTenFootInterface = function() return false end })
lege("ProximityPromptService", { Enabled = true })
lege("TweenService", { Create = function(_, o, _, z) local t = neu("Folder") roh[t].k = "Tween" for k in z do local _ = o[k] end return t end })
E.klassen.Tween = {}
local tasten = {}
E.tasten = tasten
lege("UserInputService", { MouseEnabled = true, TouchEnabled = E.touch or false, KeyboardEnabled = true, MouseBehavior = 0, IsKeyDown = function(_, k) return tasten[k.Name] == true end, GetFocusedTextBox = nichts, GetGamepadState = function() return {} end, GetMouseLocation = function() return roblox.Vector2.new(900, 500) end, GetLastInputType = function() return roblox.Enum.UserInputType.Keyboard end })
lege("CollectionService", {
	AddTag = function(_, p, t) local r = roh[p] r.tags = r.tags or {} if not r.tags[t] then r.tags[t] = true tags[t] = tags[t] or setmetatable({}, {}) table.insert(tags[t], p) if METHODE.IsDescendantOf(p, E.game) and tagSig[t .. "+"] then tagSig[t .. "+"].feuer(p) end end end,
	GetTagged = function(_, t) local l = {} for _, p in tags[t] or {} do if METHODE.IsDescendantOf(p, E.game) then table.insert(l, p) end end return l end,
	GetInstanceAddedSignal = function(_, t) tagSig[t .. "+"] = tagSig[t .. "+"] or signal(t) return tagSig[t .. "+"] end,
	GetInstanceRemovedSignal = function(_, t) tagSig[t .. "-"] = tagSig[t .. "-"] or signal(t) return tagSig[t .. "-"] end,
})
E.speicher = {}
lege("DataStoreService", { GetDataStore = function(_, n) return { UpdateAsync = function(_, k, f)
	aufgabe.wait(0.05)
	if E.speicherKaputt then error("DataStore 502") end
	local alt = E.speicher[n .. k]
	local neuW = f(kopie(alt), {})
	if neuW ~= nil then E.speicher[n .. k] = kopie(neuW) end
	return neuW
end } end })
-- Netze und Bilder
lege("EncodingService", require("./lader").encoding)
E.dreiecke, E.netze = 0, 0
local function inhalt(o) return { objekt = o } end
lege("AssetService", {
	CreateEditableMesh = function()
		if E.keineNetze then error("Mesh APIs nicht erlaubt") end
		local n = { v = 0, n = 0, uv = 0, c = 0, f = 0 }
		function n:BatchAdd(art, d)
			local nm = art.Name or tostring(art)
			local l = {}
			local s = n
			if nm:find("Face") then assert(#d <= 20000, "zu viele Dreiecke") for i, x in d do assert(#x == 3 and x[1] and x[2] and x[3], "Dreieck") l[i] = i end n.f = #d
			else assert(#d <= 60000, "zu viele Ecken") for i, x in d do assert(x.X == x.X and x.Y == x.Y, "NaN im Netz") if nm:find("Vertex") then n.lo = n.lo and n.lo:Min(x) or x n.hi = n.hi and n.hi:Max(x) or x end l[i] = i end end
			return l
		end
		function n:AddColor(c, a) assert(typeof(c) == "Color3" and a) n.c += 1 return n.c end
		function n:BatchSetFaceAttributes(f, a) assert(#f == #a, "Attribute") for _, x in a do assert(x[1] and x[2] and x[3]) end end
		function n:Destroy() end
		return n
	end,
	CreateDataModelContentAsync = function(_, c) aufgabe.wait(1 / 240) return roblox.Enum.CreateContentResult and roblox.Enum.CreateContentResult.Success or E.Enum.CreateContentResult.Success, c end,
	CreateMeshPartAsync = function(_, c)
		aufgabe.wait(1 / 240)
		local n = c.objekt
		local g = n.hi - n.lo
		assert(g.X <= 2048.01 and g.Y <= 2048 and g.Z <= 2048.01, "MeshPart groesser als 2048 Studs: " .. tostring(g))
		local m = neu("MeshPart")
		roh[m].w.Size = g
		E.netze += 1 E.dreiecke += n.f
		return m
	end,
	CreateEditableImage = function(_, o) assert(typeof(o.Size) == "Vector2") if E.keineNetze then error("Image APIs nicht erlaubt") end return { Size = o.Size, WritePixelsBuffer = function(_, p, g, b) assert(buffer.len(b) == g.X * g.Y * 4) end, DrawRectangle = nichts, DrawCircle = nichts, Destroy = nichts } end,
	CreateSurfaceAppearanceAsync = function(_, t) for k, v in t do assert(v.objekt, k) end E.aufrufe.haut = (E.aufrufe.haut or 0) + 1 local s = neu("SurfaceAppearance") return s end,
})
E.klassen.SurfaceAppearance = nil

-- Enum mit Ersatz fuer sehr neue Werte (Existenz prueft luau-lsp)
local ersatz = {}
E.Enum = setmetatable({}, { __index = function(_, k)
	local ok, e = pcall(function() return roblox.Enum[k] end)
	if not ersatz[k] then ersatz[k] = setmetatable({}, { __index = function(t, n)
		if ok then local o2, w = pcall(function() return e[n] end) if o2 then rawset(t, n, w) return w end end
		local w = { Name = n, Value = 0, neu = true } rawset(t, n, w) E.unbekannt["Enum." .. k .. "." .. n] = 1 return w
	end }) end
	return ersatz[k]
end })

-- ===== Physik: jedes Flugzeug ist ein starrer Koerper =====
function E.physik(dt)
	for _, m in METHODE.GetChildren(kind(roh[ws], "Flugzeuge") or ws) do
		local w = kind(roh[m], "Wurzel")
		if w and not w.Anchored then
			local r = roh[w].w
			local k = kind(roh[w], "Kraft")
			local a = k.Force / 50 - V3.new(0, 196.2, 0)
			assert(a.X == a.X and a.Magnitude < 1e6, "Kraft ungueltig: " .. tostring(k.Force))
			r.AssemblyLinearVelocity += a * dt
			local v, om = r.AssemblyLinearVelocity, r.AssemblyAngularVelocity
			local cf = r.CFrame
			local rot = cf.Rotation
			if om.Magnitude > 1e-6 then rot = CF.fromAxisAngle(om.Unit, om.Magnitude * dt) * rot end
			r.CFrame = CF.new(cf.Position + v * dt) * rot:Orthonormalize()
		end
	end
end

-- ===== Skripte laden =====
function E.umgebung(werte)
	local u = { game = E.game, workspace = ws, task = aufgabe, warn = function(...) local t = table.concat({ ... }, " ") if not E.warnungen[t] then print("warn: " .. t) end E.warnungen[t] = (E.warnungen[t] or 0) + 1 end, Enum = E.Enum,
		wait = aufgabe.wait, Content = { fromObject = inhalt },
		os = setmetatable({ clock = function() return E.zeit end, time = function() return math.floor(1.7e9 + E.zeit) end }, { __index = os }),
		typeof = function(x) if roh[x] then return "Instance" end return typeof(x) end,
		RaycastParams = { new = function() return {} end }, TweenInfo = { new = function() return {} end }, PhysicalProperties = roblox.PhysicalProperties, Region3 = { new = function(a, b) return { Size = b - a } end },
		Random = E.Random, Instance = { new = function(k, e) local i = neu(k) i.Name = k if e then i.Parent = e end return i end } }
	for _, n in { "Vector3", "CFrame", "Vector2", "Color3", "UDim2", "UDim", "NumberSequence", "NumberSequenceKeypoint", "NumberRange", "ColorSequence", "ColorSequenceKeypoint" } do u[n] = roblox[n] end
	local geladen = {}
	u.require = function(m)
		local p = roh[m].quelle
		assert(p, "require: kein Modul " .. tostring(m))
		if geladen[p] == nil then geladen[p] = false local ok, r = pcall(E.lade, p, m, u) if not ok then print("LADEFEHLER " .. p .. ": " .. tostring(r):sub(1, 400)) geladen[p] = nil error(r, 0) end geladen[p] = r elseif geladen[p] == false then error("Kreis: " .. p) end
		return geladen[p]
	end
	return u
end
function E.lade(pfad, skript, u)
	local e = table.clone(u)
	e.script = skript
	return luau.load(texte[pfad], { debugName = pfad:match("[^/]+$"), environment = e, injectGlobals = true, codegenEnabled = true })()
end
function E.ordner(pfad, eltern)
	local o = neu("Folder") o.Name = "Himmelsweit"
	for _, n in fs.readDir(pfad) do
		if fs.isDir(pfad .. "/" .. n) then
			local u = E.ordner(pfad .. "/" .. n, o) u.Name = n
			if fs.isFile(pfad .. "/" .. n .. "/init.luau") then roh[u].quelle = pfad .. "/" .. n .. "/init.luau" end
			continue
		end
		texte[pfad .. "/" .. n] = fs.readFile(pfad .. "/" .. n)
		local m = neu(if n:find("%.server") then "Script" elseif n:find("%.client") then "LocalScript" else "ModuleScript")
		m.Name = n:match("^[^.]+") roh[m].quelle = pfad .. "/" .. n m.Parent = o
	end
	o.Parent = eltern
	return o
end
local ZufallMT = {} ZufallMT.__index = ZufallMT
function ZufallMT:NextNumber(a, b) self.s = (self.s * 48271) % 2147483647 local x = self.s / 2147483647 return if a then a + (b - a) * x else x end
function ZufallMT:NextInteger(a, b) return math.min(math.floor(self:NextNumber(a, b + 1)), b) end
E.Random = { new = function(s) return setmetatable({ s = (math.floor(math.abs(s or 12345)) % 2147483646) + 1 }, ZufallMT) end }

function E.beitritt()
	local s = neu("Folder") roh[s].k = "Player" s.Name = "Test"
	E.klassen.Player = { UserId = 1, DisplayName = "Test", LoadCharacterAsync = function(p)
		local c = neu("Model") c.Name = "Test"
		local h = neu("Humanoid") roh[h].w.Health = 100 h.Parent = c
		local w = neu("Part") w.Name = "HumanoidRootPart" w.Parent = c c.PrimaryPart = w
		c.Parent = ws roh[p].w.Character = c
		sig(roh[p], "CharacterAdded").feuer(c)
	end }
	local g = neu("Folder") g.Name = "PlayerGui" g.Parent = s
	E.spieler = s
	setzeEltern(s, spieler)
	roh[spieler].w.LocalPlayer = s
	sig(roh[spieler], "PlayerAdded").feuer(s)
	return s
end

local kosten = {}
E.kosten = kosten
function E.schritt(dt)
	E.zeit += dt
	local n = 0
	repeat
		local jetzt = {}
		for i = #plan, 1, -1 do if plan[i].t <= E.zeit + 1e-9 then table.insert(jetzt, table.remove(plan, i)) end end
		table.sort(jetzt, function(a, b) return if a.t == b.t then a.n < b.n else a.t < b.t end)
		for _, p in jetzt do if coroutine.status(p.co) == "suspended" then lauf(p.co, table.unpack(p.a, 1, p.a.n)) end end
		n += 1
	until #jetzt == 0 or n > 20
	local r = roh[rs]
	local function mal(name, f) local t = os.clock() f() kosten[name] = (kosten[name] or 0) + os.clock() - t end
	if E.bild then mal("Bild", function() faden(E.bild, dt) end) end
	if r.sig.RenderStepped then r.sig.RenderStepped.feuer(dt) end
	if r.sig.PreSimulation then mal("Flug", function() r.sig.PreSimulation.feuer(dt) end) end
	E.physik(dt)
	if r.sig.Heartbeat then mal("Server/Heartbeat", function() r.sig.Heartbeat.feuer(dt) end) end
end
E.roh, E.sig = roh, sig
return E
