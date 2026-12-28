--!strict
-- Eingaben von Tastatur, Maus, Gamepad und Touch. Liefert glatte Achsen und Tastendruecke.
local UserInputService = game:GetService("UserInputService")
local M = {}
local K = Enum.KeyCode

M.nick, M.roll, M.gier, M.schubRate, M.bremse, M.trimmRate = 0, 0, 0, 0, 0, 0
M.blick = Vector2.zero -- Blickbewegung seit dem letzten Bild
M.zoom = 0
M.aktiv = false -- nur im Flug
M.empfindlich = 1
M.umkehrNick = false
M.taste = nil :: ((string) -> ())?
M.klick = nil :: ((Vector2, number) -> boolean)? -- Cockpitschalter; true = verbraucht
M.ziehen = nil :: ((Vector2) -> ())?
M.touch = { x = 0, y = 0, schub = nil :: number?, bremse = false }

local TASTEN = {
	[K.F] = "klappen+", [K.V] = "klappen-", [K.G] = "fahrwerk", [K.X] = "stoerklappen", [K.R] = "umkehr", [K.P] = "park", [K.I] = "motor", [K.L] = "licht",
	[K.Z] = "ap", [K.T] = "tempomat", [K.N] = "nav", [K.K] = "anflug", [K.C] = "kamera", [K.M] = "menue", [K.H] = "hud",
	[K.Up] = "zHoehe+", [K.Down] = "zHoehe-", [K.Right] = "zKurs+", [K.Left] = "zKurs-", [K.PageUp] = "zFahrt+", [K.PageDown] = "zFahrt-",
	[K.ButtonB] = "fahrwerk", [K.ButtonX] = "klappenRund", [K.ButtonY] = "kamera", [K.DPadUp] = "stoerklappen", [K.DPadDown] = "ap", [K.DPadLeft] = "park", [K.DPadRight] = "umkehr", [K.ButtonSelect] = "menue", [K.ButtonL3] = "nav", [K.ButtonR3] = "anflug",
} :: { [Enum.KeyCode]: string }

local function runter(k: Enum.KeyCode): boolean
	return UserInputService:IsKeyDown(k)
end

local pad: { [Enum.KeyCode]: Vector3 } = {}
local ziehtBlick, ziehtHebel = false, false
local finger: { [InputObject]: Vector3 } = {}

local function kurve(x: number): number -- feinfuehlig in der Mitte
	local a = math.max(math.abs(x) - 0.12, 0) / 0.88
	return math.sign(x) * a ^ 1.6
end

function M.schritt(dt: number)
	if not M.aktiv then
		M.nick, M.roll, M.gier, M.schubRate, M.bremse, M.trimmRate = 0, 0, 0, 0, 0, 0
		return
	end
	local frei = UserInputService:GetFocusedTextBox() == nil
	local function achse(plus: Enum.KeyCode, minus: Enum.KeyCode): number
		if not frei then
			return 0
		end
		return (if runter(plus) then 1 else 0) - (if runter(minus) then 1 else 0)
	end
	local n, r, g = achse(K.S, K.W), achse(K.D, K.A), achse(K.E, K.Q)
	local schub = achse(K.LeftShift, K.LeftControl)
	local bremse = if frei and runter(K.B) then 1 else 0
	local trimm = achse(K.Period, K.Comma)
	-- Gamepad
	local ls, rs = pad[K.Thumbstick1] or Vector3.zero, pad[K.Thumbstick2] or Vector3.zero
	n -= kurve(ls.Y)
	r += kurve(ls.X)
	local lt, rt = (pad[K.ButtonL2] or Vector3.zero).Z, (pad[K.ButtonR2] or Vector3.zero).Z
	schub += rt - lt
	for _, k in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if k.UserInputState ~= Enum.UserInputState.End and k.Position.Z > 0.5 then
			if k.KeyCode == K.ButtonR1 then
				g += 1
			elseif k.KeyCode == K.ButtonL1 then
				g -= 1
			elseif k.KeyCode == K.ButtonA then
				bremse = 1
			end
		end
	end
	M.blick += Vector2.new(kurve(rs.X), -kurve(rs.Y)) * dt * 900
	-- Touch
	n += M.touch.y
	r += M.touch.x
	if M.touch.bremse then
		bremse = 1
	end
	if M.umkehrNick then
		n = -n
	end
	local tempo = 3.4 * dt * M.empfindlich
	local function glatt(a: number, z: number): number
		z = math.clamp(z, -1, 1)
		local s = if math.abs(z) < math.abs(a) then tempo * 1.7 else tempo
		return a + math.clamp(z - a, -s, s)
	end
	M.nick, M.roll, M.gier = glatt(M.nick, n), glatt(M.roll, r), glatt(M.gier, g)
	M.schubRate, M.bremse, M.trimmRate = math.clamp(schub, -1, 1), bremse, trimm
end

function M.start()
	UserInputService.InputBegan:Connect(function(e, verbraucht)
		if e.UserInputType == Enum.UserInputType.Touch then
			if not verbraucht and M.aktiv then
				local o = Vector2.new(e.Position.X, e.Position.Y)
				if not (M.klick and M.klick(o, 1)) then
					finger[e] = e.Position
				end
			end
			return
		end
		if verbraucht then
			return
		end
		if e.UserInputType == Enum.UserInputType.MouseButton1 or e.UserInputType == Enum.UserInputType.MouseButton2 then
			if M.aktiv then
				local links = e.UserInputType == Enum.UserInputType.MouseButton1
				local treffer = M.klick and M.klick(UserInputService:GetMouseLocation(), if links then 1 else -1)
				if treffer and links then
					ziehtHebel = true
				elseif not treffer then
					ziehtBlick = true
					UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
				end
			end
			return
		end
		local t = TASTEN[e.KeyCode]
		if t and M.taste then
			M.taste(t)
		end
	end)
	UserInputService.InputEnded:Connect(function(e)
		if e.UserInputType == Enum.UserInputType.MouseButton1 or e.UserInputType == Enum.UserInputType.MouseButton2 then
			ziehtBlick, ziehtHebel = false, false
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
		finger[e] = nil
		pad[e.KeyCode] = nil
	end)
	UserInputService.InputChanged:Connect(function(e, verbraucht)
		if e.UserInputType == Enum.UserInputType.MouseMovement then
			local d = Vector2.new(e.Delta.X, e.Delta.Y)
			if ziehtBlick then
				M.blick += d
			elseif ziehtHebel and M.ziehen then
				M.ziehen(d)
			end
		elseif e.UserInputType == Enum.UserInputType.MouseWheel then
			if not verbraucht and M.aktiv then
				if not (M.klick and M.klick(UserInputService:GetMouseLocation(), if e.Position.Z > 0 then 2 else -2)) then
					M.zoom -= e.Position.Z
				end
			end
		elseif e.UserInputType == Enum.UserInputType.Touch then
			if finger[e] then
				local d = e.Position - finger[e]
				finger[e] = e.Position
				M.blick += Vector2.new(d.X, d.Y) * 1.4
			end
		elseif e.UserInputType == Enum.UserInputType.Gamepad1 then
			pad[e.KeyCode] = e.Position
		end
	end)
	UserInputService.TouchPinch:Connect(function(_, _, tempo, zustand)
		if M.aktiv and zustand == Enum.UserInputState.Change then
			M.zoom -= tempo * 0.12
		end
	end)
end

return M
