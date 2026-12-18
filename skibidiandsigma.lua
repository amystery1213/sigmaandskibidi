local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local TweenService = game:GetService("TweenService")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:FindFirstChild("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 10)
local Mouse = LocalPlayer:GetMouse()

local PingStat: any = nil
local NetworkPingStat: any = nil
pcall(function()
	local statsService: any = Stats
	PingStat = statsService.PerformanceStats.Ping
end)
pcall(function()
	local statsService: any = Stats
	NetworkPingStat = statsService.Network.ServerStatsItem["Data Ping"]
end)

do
	local previousUnload = getgenv().sigmaandskibidi_unload
	if type(previousUnload) == "function" then
		pcall(previousUnload)
	end
	local previousAuto = getgenv().M1AutoBlock
	if type(previousAuto) == "table" and type(previousAuto.stop) == "function" then
		pcall(previousAuto.stop)
	end
	local previousSession = getgenv().M1AutoBlockSession
	if type(previousSession) == "table" and type(previousSession.stop) == "function" then
		pcall(previousSession.stop)
	end
	getgenv().sigmaandskibidi_unload = nil
end

if PlayerGui then
	for _, guiName in ipairs({"SigmaAndSkibidiGui", "SigmaAndShibiGui", "SkibidiAndSigmaGui"}) do
		local stale = PlayerGui:FindFirstChild(guiName)
		if stale then
			stale:Destroy()
		end
	end
end

local NETWORK_FLAGS: any = {
	{name = "S2PhysicsSenderRate", value = "2147483647"},
	{name = "DataSenderRate", value = "240"},
	{name = "PhysicsSenderMaxBandwidthBps", value = "2147483647"},
}

for _, flag in ipairs(NETWORK_FLAGS) do
	local readOk, current = pcall(function()
		return getfflag(flag.name)
	end)
	flag.default = readOk and current ~= nil and tostring(current) or nil
end

local flagsApplied = false

local function applyNetworkFlags()
	if flagsApplied then
		return
	end
	flagsApplied = true
	for _, flag in ipairs(NETWORK_FLAGS) do
		pcall(function()
			setfflag(flag.name, flag.value)
		end)
	end
end

local function restoreNetworkFlags()
	if not flagsApplied then
		return
	end
	flagsApplied = false
	for _, flag in ipairs(NETWORK_FLAGS) do
		if flag.default then
			pcall(function()
				setfflag(flag.name, flag.default)
			end)
		end
	end
end

applyNetworkFlags()

local lastPing = 0

local function readPingStat(stat: any): any
	if not stat then
		return nil
	end
	local ok, value = pcall(function()
		return stat:GetValue()
	end)
	if ok and type(value) == "number" and value == value then
		return value
	end
	return nil
end

local function pingMilliseconds()
	local value = readPingStat(PingStat)
	if value == nil or value <= 0 then
		local fallback = readPingStat(NetworkPingStat)
		if fallback ~= nil and (value == nil or fallback > 0) then
			value = fallback
		end
	end
	if value ~= nil then
		lastPing = value
	end
	return lastPing
end

pingMilliseconds()

local CONFIG = {
	Mode = "Silent",
	FacingCheck = true,
	MaxDistance = 30,
	MinForwardDot = 0.15,
	CounterM1Delay = 0.24,
	CounterM1Jitter = 0.06,
	M1HoldTime = 0.09,
	CounterM1MinInterval = 0.2,
	CounterReactDebounce = 0.05,
	CounterM1Flight = 0.16,
	GuyStunDuration = 1.15,
	AutoBlock = {
		Range = 16,
		NoticeRange = 26,
		Vertical = 9,
		MaxTurnRate = 7.2,
		TurnResponse = 10,
		TurnAccel = 16,
		UrgentBoost = 1.22,
		LeadMin = 0.05,
		LeadMax = 0.16,
		Hold = 0.16,
	},
	Reach = {
		forward = 6.0,
		side = 2.25,
		back = 1.25,
		closeSnapExtra = 4.0,
		closeSnapAngle = 148,
		lag = 0.1,
		holdPadding = 0.1,
		openPadding = 0.08,
		margin = 0.4,
	},
}

if getgenv().sigmaandskibidi_mode == "Camera" then
	CONFIG.Mode = "Camera"
end

getgenv().sigmaandskibidi_config = CONFIG

local REACH = CONFIG.Reach

local function isShiftKey(key: any)
	return key == Enum.KeyCode.LeftShift or key == Enum.KeyCode.RightShift
end

local function isAcceptableKey(key: any)
	if typeof(key) ~= "EnumItem" then
		return false
	end
	if key == Enum.KeyCode.F or isShiftKey(key) then
		return false
	end
	return true
end

local function isAutoBlockKey(key: any)
	if typeof(key) ~= "EnumItem" then
		return false
	end
	if key.EnumType == Enum.KeyCode then
		return key ~= Enum.KeyCode.F and key ~= Enum.KeyCode.Escape and key ~= Enum.KeyCode.Unknown and not isShiftKey(key)
	end
	if key.EnumType == Enum.UserInputType then
		return key == Enum.UserInputType.MouseButton2 or key == Enum.UserInputType.MouseButton3
	end
	return false
end

local savedKey = getgenv().sigmaandskibidi_keybind
if typeof(savedKey) ~= "EnumItem" or savedKey.EnumType ~= Enum.KeyCode or not isAcceptableKey(savedKey) then
	savedKey = Enum.KeyCode.E
	getgenv().sigmaandskibidi_keybind = savedKey
end

local ToggleKey = savedKey
local keybindChanging = false

local savedGuiKey = getgenv().sigmaandskibidi_gui_keybind
if typeof(savedGuiKey) ~= "EnumItem" or savedGuiKey.EnumType ~= Enum.KeyCode then
	savedGuiKey = Enum.KeyCode.RightControl
	getgenv().sigmaandskibidi_gui_keybind = savedGuiKey
end
local GuiToggleKey = savedGuiKey
local savedAutoKey = getgenv().sigmaandskibidi_autoblock_keybind
if not isAutoBlockKey(savedAutoKey) then
	savedAutoKey = Enum.KeyCode.B
	getgenv().sigmaandskibidi_autoblock_keybind = savedAutoKey
end
local AutoBlockKey = savedAutoKey
local autoBlockEnabled = false
local keybindTarget: any = nil

local function keyLabel(key: any)
	if not key then
		return "E"
	end
	local name = tostring(key.Name or key)
	if name == "MouseButton1" then
		return "LMB"
	elseif name == "MouseButton2" then
		return "RMB"
	elseif name == "MouseButton3" then
		return "MMB"
	elseif name == "RightControl" then
		return "R-CTRL"
	elseif name == "LeftControl" then
		return "L-CTRL"
	elseif name == "RightAlt" then
		return "R-ALT"
	elseif name == "LeftAlt" then
		return "L-ALT"
	elseif name == "Backquote" then
		return "`"
	elseif name == "Minus" then
		return "-"
	elseif name == "Equals" then
		return "="
	elseif name == "Period" then
		return "."
	elseif name == "Comma" then
		return ","
	elseif name == "Backspace" then
		return "BKSP"
	elseif name == "CapsLock" then
		return "CAPS"
	elseif name == "PageUp" then
		return "PGUP"
	elseif name == "PageDown" then
		return "PGDN"
	elseif name == "Insert" then
		return "INS"
	elseif name == "Delete" then
		return "DEL"
	elseif name == "Home" then
		return "HOME"
	elseif name == "End" then
		return "END"
	elseif name == "Semicolon" then
		return ";"
	elseif name == "Quote" then
		return "'"
	elseif name == "Slash" then
		return "/"
	elseif name == "BackSlash" then
		return "\\"
	elseif name == "LeftBracket" then
		return "["
	elseif name == "RightBracket" then
		return "]"
	end
	return string.upper(name)
end

local function flat(vector: any)
	return Vector3.new(vector.X, 0, vector.Z)
end

local function rootOf(character: any): any
	if not character then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart")
end

local function humanoidOf(character: any): any
	if not character then
		return nil
	end
	return character:FindFirstChildOfClass("Humanoid")
end

local function isAlive(character: any)
	if not character or not character.Parent then
		return false
	end
	local humanoid = humanoidOf(character)
	return humanoid ~= nil and humanoid.Health > 0
end

local function collectCharacters(): any
	local list: any = {}
	local seen: any = {}
	local function addCharacter(character: any)
		if not character or seen[character] then
			return
		end
		if character == LocalPlayer.Character then
			return
		end
		if not character.Parent or not character:IsA("Model") then
			return
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			return
		end
		if not character:FindFirstChild("HumanoidRootPart") then
			return
		end
		seen[character] = true
		table.insert(list, character)
	end
	for _, player in ipairs(Players:GetPlayers()) do
		addCharacter(player.Character)
	end
	for _, child in ipairs(workspace:GetChildren()) do
		if child:IsA("Model") then
			addCharacter(child)
		elseif child:IsA("Folder") then
			for _, nested in ipairs(child:GetChildren()) do
				if nested:IsA("Model") then
					addCharacter(nested)
				end
			end
		end
	end
	return list
end

local function pressMouse()
	if type(mouse1press) == "function" then
		local nativeOk = pcall(mouse1press)
		if nativeOk then
			return true
		end
	end
	local ok = pcall(function()
		VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
	end)
	return ok
end

local function releaseMouse()
	if type(mouse1release) == "function" then
		local nativeOk = pcall(mouse1release)
		if nativeOk then
			return true
		end
	end
	local ok = pcall(function()
		VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0)
	end)
	return ok
end

local MOTION_WINDOW = 0.12
local MOTION_KEEP = 0.4
local MIN_SPAN = 0.03
local MAX_TURN_RATE = 8
local MAX_TURN = 1.5

local motion: any = {}
local dashAt: any = {}
local decisions: any = {}
local watchedCharacters: any = {}

local function frameYaw(frame: any)
	local look = frame.LookVector
	return math.atan2(-look.X, -look.Z)
end

local function wrapAngle(angle: any)
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

local function trackMotion()
	local now = os.clock()
	for model in pairs(watchedCharacters) do
		local root = rootOf(model)
		if root and isAlive(model) then
			local history = motion[model]
			if not history then
				history = {}
				motion[model] = history
			end
			table.insert(history, {t = now, position = root.Position, yaw = frameYaw(root.CFrame)})
			while history[1] and now - history[1].t > MOTION_KEEP do
				table.remove(history, 1)
			end
		end
	end
end

local function estimateMotion(model: any, now: any)
	local history = motion[model]
	local newest: any = history and history[#history]
	if not newest then
		return Vector3.zero, 0
	end
	local oldest: any = nil
	for _, sample in ipairs(history) do
		if now - sample.t <= MOTION_WINDOW then
			oldest = sample
			break
		end
	end
	local span = oldest and newest.t - oldest.t or 0
	if span < MIN_SPAN then
		return Vector3.zero, 0
	end
	local velocity = flat(newest.position - oldest.position) / span
	local turn = wrapAngle(newest.yaw - oldest.yaw) / span
	return velocity, math.clamp(turn, -MAX_TURN_RATE, MAX_TURN_RATE)
end

local function fasterOf(measured: any, reported: any)
	if reported.Magnitude > measured.Magnitude then
		return reported
	end
	return measured
end

local function predictFrame(root: any, velocity: any, turn: any, horizon: any)
	local angle = math.clamp(turn * horizon, -MAX_TURN, MAX_TURN)
	return CFrame.new(root.Position + velocity * horizon) * CFrame.Angles(0, angle, 0) * root.CFrame.Rotation
end

local function hitId(value: any)
	if value == nil then
		return ""
	end
	return string.sub(tostring(value), 1, 13)
end

local STUN_ATTRIBUTES = {"Stunned", "Ragdolled", "IsStunned", "Downed", "Knocked", "InStun"}
local STUN_CHILDREN = {"Ragdoll", "RagdollSim", "Stunned"}
local STUN_STATES = {
	[Enum.HumanoidStateType.Ragdoll] = true,
	[Enum.HumanoidStateType.PlatformStanding] = true,
	[Enum.HumanoidStateType.FallingDown] = true,
	[Enum.HumanoidStateType.GettingUp] = true,
}

local function isCharacterStunned(character: any)
	if not character then
		return false
	end
	for _, name in ipairs(STUN_ATTRIBUTES) do
		local ok, value = pcall(function()
			return character:GetAttribute(name)
		end)
		if ok and (value == true or value == 1) then
			return true
		end
	end
	for _, name in ipairs(STUN_CHILDREN) do
		if character:FindFirstChild(name) then
			return true
		end
	end
	local humanoid = humanoidOf(character)
	if humanoid then
		if humanoid.PlatformStand then
			return true
		end
		local ok, state = pcall(function()
			return humanoid:GetState()
		end)
		if ok and STUN_STATES[state] then
			return true
		end
	end
	return false
end

local moveData: any = {
	windupJitter = 0.017,
	uppercut = {animation = "rbxassetid://10503381238", length = 1.000, windup = 0.350},
	dashAssist = {window = 0.6, close = 28},
	closeSnap = {extra = 6, angle = 135},
	boxes = {
		forward = 7.5,
		side = 4.42,
		characters = {
			Bald = {back = 1.48},
			Hunter = {back = 1.46},
			Cyborg = {back = 1.18, forwardByNumber = {[4] = 15.0}},
			Ninja = {back = 2.01},
			Batter = {back = 2.5},
			Esper = {back = 1.5},
			Blade = {back = 1.46},
			Purple = {back = 1.79},
			Zombie = {
				Axe = {back = 1.48},
				Deagles = {back = 1.75, forwardByNumber = {[4] = 11.84}},
			},
			KJ = {back = 1.5},
			Tech = {back = 1.54},
		},
	},
	sameMovesAs = {Monster = "Hunter"},
	characters = {
		Bald = {
			{animation = "rbxassetid://10469493270", length = 0.433, windup = 0.183},
			{animation = "rbxassetid://10469630950", length = 0.413, windup = 0.150},
			{animation = "rbxassetid://10469639222", length = 0.493, windup = 0.233},
			{animation = "rbxassetid://10469643643", length = 0.433, windup = 0.183},
		},
		Hunter = {
			{animation = "rbxassetid://13532562418", length = 0.533, windup = 0.182},
			{animation = "rbxassetid://13532600125", length = 0.456, windup = 0.166},
			{animation = "rbxassetid://13532604085", length = 0.678, windup = 0.216},
			{animation = "rbxassetid://13294471966", length = 0.911, windup = 0.280},
		},
		Cyborg = {
			{animation = "rbxassetid://13491635433", length = 0.456, windup = 0.184},
			{animation = "rbxassetid://13296577783", length = 0.556, windup = 0.250},
			{animation = "rbxassetid://13295919399", length = 0.678, windup = 0.267},
			{animation = "rbxassetid://13295936866", length = 0.944, windup = 0.297},
		},
		Ninja = {
			{animation = "rbxassetid://13370310513", length = 0.475, windup = 0.234},
			{animation = "rbxassetid://13390230973", length = 0.570, windup = 0.184},
			{animation = "rbxassetid://13378751717", length = 0.545, windup = 0.233},
			{animation = "rbxassetid://13378708199", length = 0.377, windup = 0.200},
		},
		Batter = {
			{animation = "rbxassetid://14004222985", length = 0.400, windup = 0.217},
			{animation = "rbxassetid://13997092940", length = 0.520, windup = 0.300},
			{animation = "rbxassetid://14001963401", length = 0.853, windup = 0.317},
			{animation = "rbxassetid://14136436157", length = 0.640, windup = 0.367},
		},
		Esper = {
			{animation = "rbxassetid://16515503507", length = 0.500, windup = 0.150},
			{animation = "rbxassetid://16515520431", length = 0.500, windup = 0.150},
			{animation = "rbxassetid://16515448089", length = 0.567, windup = 0.233},
			{animation = "rbxassetid://16552234590", length = 0.567, windup = 0.183},
		},
		Blade = {
			{animation = "rbxassetid://15259161390", length = 0.573, windup = 0.234},
			{animation = "rbxassetid://15240216931", length = 0.590, windup = 0.183},
			{animation = "rbxassetid://15240176873", length = 0.627, windup = 0.283},
			{animation = "rbxassetid://15162694192", length = 0.680, windup = 0.233},
		},
		Purple = {
			{animation = "rbxassetid://17889458563", length = 0.467, windup = 0.183},
			{animation = "rbxassetid://17889461810", length = 0.433, windup = 0.150},
			{animation = "rbxassetid://17889471098", length = 0.667, windup = 0.217},
			{animation = "rbxassetid://17889290569", length = 0.417, windup = 0.183},
		},
		Zombie = {
			{weapon = "Axe", animation = "rbxassetid://125361499827663", length = 0.483, windup = 0.200},
			{weapon = "Axe", animation = "rbxassetid://105701432344953", length = 0.517, windup = 0.200},
			{weapon = "Axe", animation = "rbxassetid://104293439261333", length = 0.567, windup = 0.233},
			{weapon = "Axe", animation = "rbxassetid://114460992057353", length = 0.883, windup = 0.283},
			{weapon = "Deagles", animation = "rbxassetid://111644455066361", length = 0.667, windup = 0.216},
			{weapon = "Deagles", animation = "rbxassetid://112778933066374", length = 0.533, windup = 0.200},
			{weapon = "Deagles", animation = "rbxassetid://80488470577181", length = 0.633, windup = 0.250},
			{weapon = "Deagles", animation = "rbxassetid://117726521294150", length = 0.900, windup = 0.283},
		},
		KJ = {
			{animation = "rbxassetid://17325510002", length = 0.433, windup = 0.133},
			{animation = "rbxassetid://17325513870", length = 0.467, windup = 0.133},
			{animation = "rbxassetid://17325522388", length = 0.444, windup = 0.099},
			{animation = "rbxassetid://17325537719", length = 0.689, windup = 0.167},
		},
		Tech = {
			{animation = "rbxassetid://123005629431309", length = 0.433, windup = 0.183},
			{animation = "rbxassetid://100059874351664", length = 0.417, windup = 0.150},
			{animation = "rbxassetid://104895379416342", length = 0.500, windup = 0.217},
			{animation = "rbxassetid://134775406437626", length = 0.500, windup = 0.233},
		},
	},
}

local moves: any = {}
local byAnimation: any = {}

local function addMove(move: any)
	byAnimation[move.animation] = move
	table.insert(moves, move)
end

local function extendBox(baseForward: any, baseBack: any, baseSide: any): any
	return {
		forward = baseForward + REACH.forward,
		back = (baseBack or 0) + REACH.back,
		side = baseSide + REACH.side,
	}
end

local function boxFor(character: any, weapon: any, number: any): any
	local entry: any = moveData.boxes.characters[character]
	if weapon and entry[weapon] then
		entry = entry[weapon]
	end
	local forward = moveData.boxes.forward
	if entry.forwardByNumber and entry.forwardByNumber[number] then
		forward = entry.forwardByNumber[number]
	end
	return extendBox(forward, entry.back, moveData.boxes.side)
end

for character, entries in pairs(moveData.characters) do
	local counts: any = {}
	for _, entry in ipairs(entries) do
		local weapon = entry.weapon or ""
		counts[weapon] = (counts[weapon] or 0) + 1
		addMove({
			kind = "m1",
			character = character,
			weapon = entry.weapon,
			number = counts[weapon],
			animation = entry.animation,
			windup = entry.windup,
			box = boxFor(character, entry.weapon, counts[weapon]),
		})
	end
end

local function widestBack(): any
	local widest: any = 0
	for _, entry in pairs(moveData.boxes.characters) do
		local directBack: any = entry.back
		if type(directBack) == "number" then
			widest = math.max(widest, directBack)
		else
			for _, weaponEntry in pairs(entry) do
				if type(weaponEntry) == "table" then
					local weaponBack: any = weaponEntry.back
					if type(weaponBack) == "number" then
						widest = math.max(widest, weaponBack)
					end
				end
			end
		end
	end
	return widest
end

addMove({
	kind = "m1",
	character = "any",
	number = 4,
	animation = moveData.uppercut.animation,
	windup = moveData.uppercut.windup,
	box = extendBox(moveData.boxes.forward, widestBack(), moveData.boxes.side),
})

local function findMove(animation: any): any
	return byAnimation[animation]
end

local HITBOX_PREFIX = "Hitbox_"
local FORWARD_DASH_ATTRIBUTE = "JustForwardDashed"
local threats: any = {}
local threatConnections: any = {}
local pendingThreats: any = {}
local threatHandlers: any = nil

local function connectThreat(signal: any, callback: any)
	if not threatHandlers then
		return
	end
	local connection: any = signal:Connect(callback)
	table.insert(threatConnections, connection)
end

local function isDashAttribute(name: any)
	if name == FORWARD_DASH_ATTRIBUTE then
		return true
	end
	return string.find(string.lower(tostring(name)), "dash", 1, true) ~= nil
end

local function insideBox(frame: any, position: any, box: any)
	local offset = frame:PointToObjectSpace(position)
	local forward = -offset.Z
	return forward >= -box.back and forward <= box.forward + REACH.margin and math.abs(offset.X) <= box.side + REACH.margin / 2
end

local function inReachBox(character: any, frame: any, shift: any, box: any)
	local found = false
	for _, part in ipairs(character:GetChildren()) do
		if part:IsA("BasePart") and string.sub(part.Name, 1, #HITBOX_PREFIX) == HITBOX_PREFIX then
			found = true
			if insideBox(frame, part.Position + shift, box) then
				return true
			end
		end
	end
	local root = rootOf(character)
	return not found and root ~= nil and insideBox(frame, root.Position + shift, box)
end

local function reaches(character: any, frame: any, shift: any, box: any)
	local root = rootOf(character)
	if not root then
		return false
	end
	if CONFIG.FacingCheck ~= false then
		return inReachBox(character, frame, shift, box)
	end
	return flat(root.Position + shift - frame.Position).Magnitude <= box.forward + REACH.margin
end

local function facesToward(frame: any, from: any, target: any, limit: any)
	local look = flat(frame.LookVector)
	local offset = flat(target - from)
	if offset.Magnitude < 0.1 or look.Magnitude < 0.1 then
		return true
	end
	return look.Unit:Dot(offset.Unit) >= math.cos(limit)
end

local function inCloseSnap(mine: any, theirs: any, box: any)
	local offset = flat(mine.Position - theirs.Position)
	local snapLimit = box.forward + moveData.closeSnap.extra + REACH.closeSnapExtra + REACH.margin
	if offset.Magnitude > snapLimit then
		return false
	end
	local snapAngle = REACH.closeSnapAngle or moveData.closeSnap.angle
	return facesToward(theirs.CFrame, theirs.Position, mine.Position, math.rad(snapAngle))
end

local function resolve(threat: any)
	local now = os.clock()
	local mine = rootOf(LocalPlayer.Character)
	local theirs = rootOf(threat.character)
	if mine and theirs and isAlive(threat.character) then
		local horizon = math.max(threat.hitAt - now, 0) + REACH.lag
		local velocity, turn = estimateMotion(threat.character, now)
		velocity = fasterOf(velocity, flat(theirs.AssemblyLinearVelocity))
		local shift = flat(mine.AssemblyLinearVelocity) * horizon
		local dashed = dashAt[threat.character]
		local box = threat.move.box
		local inside: any = nil
		if dashed and now - dashed <= moveData.dashAssist.window then
			inside = flat(mine.Position - theirs.Position).Magnitude <= box.forward + moveData.dashAssist.close + REACH.margin
		else
			inside = reaches(LocalPlayer.Character, theirs.CFrame, Vector3.zero, box)
				or reaches(LocalPlayer.Character, predictFrame(theirs, velocity, 0, horizon), shift, box)
				or reaches(LocalPlayer.Character, predictFrame(theirs, velocity, turn, horizon), shift, box)
				or (CONFIG.FacingCheck ~= false and inCloseSnap(mine, theirs, box))
		end
		decisions[threat.character] = {
			t = now,
			inside = inside and true or false,
			distance = flat(mine.Position - theirs.Position).Magnitude,
			speed = velocity.Magnitude,
			turn = turn,
			horizon = horizon,
		}
		if inside and threatHandlers then
			if threatHandlers.onThreat(threat.character, threat.move, threat.hitAt, threat.endsAt, threat.track) then
				return true
			end
		end
	end
	return now >= threat.expires
end

local function openDecision(character: any, move: any, track: any)
	local now = os.clock()
	local speed = track.Speed
	local playing = speed > 0 and track.Length / speed or track.Length
	local windup = move.windup
	local jitter = moveData.windupJitter
	if jitter and jitter > 0 and windup > jitter then
		windup = windup - jitter * 0.5
	end
	local threat = {
		character = character,
		move = move,
		hitAt = now + windup,
		endsAt = now + math.max(playing, windup + REACH.holdPadding),
		track = track,
		expires = now + math.max(windup - pingMilliseconds() / 1000 - REACH.openPadding, 0),
	}
	if threatHandlers and threatHandlers.onThreatStart then
		threatHandlers.onThreatStart(character, move, threat.hitAt, threat.endsAt, track)
	end
	if not resolve(threat) then
		table.insert(pendingThreats, threat)
	end
end

local function resolvePending()
	for index = #pendingThreats, 1, -1 do
		local threat = pendingThreats[index]
		if resolve(threat) then
			table.remove(pendingThreats, index)
		end
	end
end

local function unwatchCharacter(character: any)
	watchedCharacters[character] = nil
	motion[character] = nil
	dashAt[character] = nil
	decisions[character] = nil
end

local function watchCharacter(character: any)
	if not character or character == LocalPlayer.Character or watchedCharacters[character] then
		return
	end
	if not character:IsA("Model") then
		return
	end
	watchedCharacters[character] = true
	connectThreat(character.AttributeChanged, function(name: any)
		if isDashAttribute(name) then
			dashAt[character] = os.clock()
		end
	end)
	connectThreat(character.Destroying, function()
		unwatchCharacter(character)
	end)
	connectThreat(character.AncestryChanged, function(_: any, parent: any)
		if parent == nil then
			unwatchCharacter(character)
		end
	end)
	task.spawn(function()
		local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 5)
		local animator = humanoid and (humanoid:FindFirstChildOfClass("Animator") or humanoid:WaitForChild("Animator", 5))
		if not animator or not character.Parent or not threatHandlers then
			return
		end
		connectThreat(animator.AnimationPlayed, function(track: any)
			if not track or not track.Animation then
				return
			end
			local animation = track.Animation.AnimationId
			local move = findMove(animation)
			if move then
				openDecision(character, move, track)
			end
		end)
	end)
end

function threats.start(callbacks: any)
	threatHandlers = callbacks
	for _, character in ipairs(collectCharacters()) do
		watchCharacter(character)
	end
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer then
			connectThreat(player.CharacterAdded, watchCharacter)
		end
	end
	connectThreat(Players.PlayerAdded, function(player: any)
		if player ~= LocalPlayer then
			if player.Character then
				watchCharacter(player.Character)
			end
			connectThreat(player.CharacterAdded, watchCharacter)
		end
	end)
	connectThreat(workspace.ChildAdded, function(child: any)
		if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
			watchCharacter(child)
		end
	end)
	connectThreat(workspace.DescendantAdded, function(child: any)
		if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
			watchCharacter(child)
		end
	end)
	connectThreat(RunService.Heartbeat, trackMotion)
	connectThreat(RunService.Heartbeat, resolvePending)
end

function threats.stop()
	threatHandlers = nil
	for _, connection in ipairs(threatConnections) do
		connection:Disconnect()
	end
	table.clear(threatConnections)
	table.clear(pendingThreats)
	table.clear(watchedCharacters)
	table.clear(motion)
	table.clear(dashAt)
	table.clear(decisions)
end

local BLOCK_KEY = Enum.KeyCode.F
local block = {}
local pressed = false
local pressAt = 0
local graceUntil = 0
local holdGeneration = 0
local GUARD_SOURCE = "guard"
local sources: any = {}
local PRESS_GRACE = 0.16
local RETRY_INTERVAL = 0.06
local MIN_HOLD = 0.14

local actionCheck: any = nil
do
	local module = ReplicatedStorage:FindFirstChild("ActionCheck")
	if module then
		local ok, loaded = pcall(function()
			local loader: any = require
			return loader(module)
		end)
		if ok and type(loaded) == "table" and type(loaded.Check) == "function" then
			actionCheck = loaded
		end
	end
end

local function communicate(): any
	local character = LocalPlayer.Character
	return character and character:FindFirstChild("Communicate")
end

local function userHoldsBlock()
	local ok, down = pcall(function()
		return UserInputService:IsKeyDown(BLOCK_KEY) and not UserInputService:GetFocusedTextBox()
	end)
	return ok and down == true
end

local function canAct(character: any)
	if not character then
		return false
	end
	if not actionCheck then
		return true
	end
	local ok, allowed = pcall(function()
		return actionCheck.Check(actionCheck, character, {"Block"})
	end)
	return not ok or (allowed ~= nil and allowed ~= false)
end

block.canBlock = canAct

local function press(remote: any)
	pcall(function()
		remote:FireServer({Tick = 1, Goal = "KeyPress", Key = BLOCK_KEY, MousePos = Mouse.Hit})
	end)
end

local function sendRelease()
	if userHoldsBlock() then
		return
	end
	local remote: any = communicate()
	if remote then
		pcall(function()
			remote:FireServer({Goal = "KeyRelease", Key = BLOCK_KEY, Tick = 1})
		end)
	end
end

local function refreshSources(now: any)
	local active = false
	for source, expiresAt in pairs(sources) do
		if expiresAt <= now then
			sources[source] = nil
		else
			active = true
		end
	end
	return active
end

local function dropHold()
	pressed = false
	pressAt = 0
	graceUntil = 0
	sendRelease()
end

function block.hold(seconds: any, source: any)
	local character = LocalPlayer.Character
	local remote = communicate()
	if not remote or not character then
		return false
	end
	local now = os.clock()
	local span = math.max(tonumber(seconds) or 0, MIN_HOLD)
	local key = source or "main"
	sources[key] = math.max(sources[key] or 0, now + span)
	if pressed then
		return true
	end
	pressed = true
	holdGeneration = holdGeneration + 1
	pressAt = 0
	graceUntil = 0
	if userHoldsBlock() then
		return true
	end
	if canAct(character) and not character:GetAttribute("Blocking") then
		press(remote)
		pressAt = now
		graceUntil = now + PRESS_GRACE
	end
	return true
end

function block.guard(seconds: any)
	return block.hold(seconds, GUARD_SOURCE)
end

function block.release(source: any)
	if source then
		sources[source] = nil
		if refreshSources(os.clock()) then
			return
		end
		if pressed then
			dropHold()
		end
		return
	end
	for key in pairs(sources) do
		if key ~= GUARD_SOURCE then
			sources[key] = nil
		end
	end
	if refreshSources(os.clock()) then
		return
	end
	if pressed then
		dropHold()
	end
end

function block.dropGuard()
	block.release(GUARD_SOURCE)
end

function block.cancel()
	block.release()
end

function block.generation()
	return holdGeneration
end

local blockConnection = RunService.Heartbeat:Connect(function()
	if not pressed then
		return
	end
	local now = os.clock()
	if not refreshSources(now) then
		dropHold()
		return
	end
	local character = LocalPlayer.Character
	local remote = communicate()
	if not remote or not character then
		return
	end
	if userHoldsBlock() then
		pressed = false
		pressAt = 0
		graceUntil = 0
		return
	end
	if character:GetAttribute("Blocking") then
		return
	end
	if pressAt == 0 then
		if canAct(character) then
			press(remote)
			pressAt = now
			graceUntil = now + PRESS_GRACE
		end
		return
	end
	if now <= graceUntil and now - pressAt >= RETRY_INTERVAL then
		press(remote)
		pressAt = now
	end
end)

function block.stop()
	blockConnection:Disconnect()
	table.clear(sources)
	if pressed then
		dropHold()
	end
end

local INTERRUPT_TOLERANCE = 0.08
local holds: any = {}

local function holdsRemain()
	local now = os.clock()
	for token, endsAt in pairs(holds) do
		if endsAt <= now then
			holds[token] = nil
		else
			return true
		end
	end
	return false
end

local function watchInterrupt(track: any, endsAt: any)
	if not track then
		return
	end
	local token = {}
	holds[token] = endsAt
	local generation = holdGeneration
	local startedAt = os.clock()
	local expected = track.Length / math.max(track.Speed, 0.01)
	track.Stopped:Once(function()
		holds[token] = nil
		if holdGeneration ~= generation then
			return
		end
		if os.clock() - startedAt < expected - INTERRUPT_TOLERANCE and not holdsRemain() then
			block.cancel()
		end
	end)
end

local rotation = {}
local ROTATE_BINDING = "SigmaAndSkibidiCameraRotate"
local ROTATE_TURN_RATE = 13
local ROTATE_DEADZONE = 0.35
local ROTATE_MIN_LEAD = 0.02
local ROTATE_MAX_LEAD = 0.35
local ROTATE_MAX_SHIFT_RATIO = 0.5

local rotateMode = CONFIG.Mode
local rotateTargets: any = {}
local rotateBound = false
local rotatePriority: any = nil
local rotateInput: any = nil
local rotateModule: any = nil
local rotateHookInput: any = nil
local rotateOriginalGetRotation: any = nil
local rotatePending = Vector2.zero
local rotateCameraLocking = false
local cameraHooked = false
local rotateLockedHumanoid: any = nil
local rotateLockedAutoRotate: any = nil
local shiftEngaged = false
local shiftSeenLocked = false
local shiftStopped = false
local rotateNextHookScan = 0

local function isCameraInput(object: any)
	return type(rawget(object, "getRotation")) == "function" and type(rawget(object, "getZoomDelta")) == "function"
end

local function isCameraModule(object: any)
	return rawget(object, "activeMouseLockController") ~= nil and rawget(object, "cameraTypeChangedConn") ~= nil
end

local function findCameraControllers(): (any, any)
	if type(getgc) ~= "function" then
		return nil, nil
	end
	local scanned, objects = pcall(function()
		return getgc(true)
	end)
	if not scanned or type(objects) ~= "table" then
		return nil, nil
	end
	local inputObject: any = nil
	local moduleObject: any = nil
	for _, object in ipairs(objects) do
		if type(object) == "table" then
			if not inputObject and isCameraInput(object) then
				inputObject = object
			elseif not moduleObject and isCameraModule(object) then
				moduleObject = object
			end
			if inputObject and moduleObject then
				break
			end
		end
	end
	return inputObject, moduleObject
end

local function cameraHook(...: any)
	local originalCall: any = rotateOriginalGetRotation
	local value: any = originalCall(...)
	if typeof(value) ~= "Vector2" then
		return value
	end
	if rotateCameraLocking then
		value = Vector2.new(0, value.Y)
	end
	value = value + rotatePending
	rotatePending = Vector2.zero
	return value
end

local function ensureCameraHook()
	if cameraHooked then
		return true
	end
	if (not rotateInput or not rotateModule) and os.clock() >= rotateNextHookScan then
		rotateNextHookScan = os.clock() + 2
		local ok, foundInput, foundModule = pcall(findCameraControllers)
		if ok then
			if foundInput and not rotateInput then
				rotateInput = foundInput
			end
			if foundModule and not rotateModule then
				rotateModule = foundModule
			end
		end
	end
	local input: any = rotateInput
	if not input then
		return false
	end
	local original: any = rawget(input, "getRotation")
	if type(original) ~= "function" then
		return false
	end
	local ok = pcall(function()
		input.getRotation = cameraHook
	end)
	if ok then
		rotateOriginalGetRotation = original
		rotateHookInput = input
		cameraHooked = true
		return true
	end
	return false
end

local function releaseAutoRotate()
	if rotateLockedHumanoid then
		pcall(function()
			rotateLockedHumanoid.AutoRotate = rotateLockedAutoRotate
		end)
		rotateLockedHumanoid = nil
		rotateLockedAutoRotate = nil
	end
end

local function resetShiftlockState()
	shiftEngaged = false
	shiftSeenLocked = false
	shiftStopped = false
end

local function mouseLocked()
	return UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
end

local function holdShiftlock()
	if not shiftEngaged then
		shiftEngaged = true
		if not mouseLocked() then
			local controller: any = rotateModule and rotateModule.activeMouseLockController
			if type(controller) == "table" and controller.GetIsMouseLocked and controller.OnMouseLockToggled then
				task.spawn(function()
					local getLocked: any = controller.GetIsMouseLocked
					local toggleLock: any = controller.OnMouseLockToggled
					local ok, locked = pcall(function()
						return getLocked(controller)
					end)
					if ok and not locked then
						pcall(function()
							toggleLock(controller)
						end)
					end
				end)
			end
		end
	end
	if mouseLocked() then
		shiftSeenLocked = true
	elseif shiftSeenLocked then
		shiftStopped = true
	end
	return not shiftStopped
end

local function yawOf(direction: any)
	return math.atan2(-direction.X, -direction.Z)
end

local function yawVector(yaw: any)
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

local function predictedTargetPosition(character: any, now: any): any
	local root = rootOf(character)
	if not root then
		return nil
	end
	local lead = math.clamp(pingMilliseconds() / 1000, ROTATE_MIN_LEAD, ROTATE_MAX_LEAD) + REACH.lag
	local velocity = estimateMotion(character, now)
	velocity = fasterOf(velocity, flat(root.AssemblyLinearVelocity))
	local shift = velocity * lead
	local mine = rootOf(LocalPlayer.Character)
	if mine then
		local limit = flat(root.Position - mine.Position).Magnitude * ROTATE_MAX_SHIFT_RATIO
		if shift.Magnitude > limit then
			if limit > 0 then
				shift = shift.Unit * limit
			else
				shift = Vector3.zero
			end
		end
	end
	return root.Position + shift
end

local function activeTarget(now: any): any
	local bestCharacter: any = nil
	local bestExpiry: any = nil
	for character, expires in pairs(rotateTargets) do
		if expires <= now or not isAlive(character) then
			rotateTargets[character] = nil
		elseif not bestExpiry or expires > bestExpiry then
			bestCharacter = character
			bestExpiry = expires
		end
	end
	return bestCharacter
end

local function rotationStep(deltaTime: any)
	local now = os.clock()
	local target: any = activeTarget(now)
	local character: any = LocalPlayer.Character
	local root: any = rootOf(character)
	local humanoid: any = humanoidOf(character)
	local camera: any = workspace.CurrentCamera
	if not (target and root and humanoid and humanoid.Health > 0 and camera) then
		releaseAutoRotate()
		resetShiftlockState()
		rotateCameraLocking = false
		rotatePending = Vector2.zero
		return
	end
	local targetPosition: any = predictedTargetPosition(target, now)
	if not targetPosition then
		releaseAutoRotate()
		resetShiftlockState()
		return
	end
	local offset = flat(targetPosition - root.Position)
	if offset.Magnitude <= ROTATE_DEADZONE then
		releaseAutoRotate()
		rotateCameraLocking = false
		rotatePending = Vector2.zero
		return
	end
	local dt = math.clamp(deltaTime or 0.016, 0.001, 0.05)
	local alpha = 1 - math.exp(-ROTATE_TURN_RATE * dt)
	local wantedYaw = yawOf(offset)

	local currentYaw = yawOf(root.CFrame.LookVector)
	local yawDelta = wrapAngle(wantedYaw - currentYaw) * alpha
	local newYaw = currentYaw + yawDelta
	if rotateLockedHumanoid ~= humanoid then
		releaseAutoRotate()
		rotateLockedHumanoid = humanoid
		rotateLockedAutoRotate = humanoid.AutoRotate
	end
	humanoid.AutoRotate = false
	root.CFrame = CFrame.lookAt(root.Position, root.Position + yawVector(newYaw))
	pcall(function()
		root.AssemblyAngularVelocity = Vector3.zero
	end)

	if cameraHooked then
		if holdShiftlock() then
			local cameraYaw = yawOf(camera.CFrame.LookVector)
			local cameraDelta = wrapAngle(wantedYaw - cameraYaw) * alpha
			rotateCameraLocking = true
			rotatePending = Vector2.new(-cameraDelta, 0)
		else
			rotateCameraLocking = false
			rotatePending = Vector2.zero
		end
	else
		local cameraYaw = yawOf(camera.CFrame.LookVector)
		local cameraDelta = math.clamp(wrapAngle(wantedYaw - cameraYaw) * alpha, -ROTATE_TURN_RATE * dt, ROTATE_TURN_RATE * dt)
		camera.CFrame = CFrame.new(camera.CFrame.Position) * CFrame.Angles(0, cameraDelta, 0) * camera.CFrame.Rotation
	end
end

function rotation.refreshBinding()
	if rotateMode ~= "Camera" then
		return
	end
	local priority
	if ensureCameraHook() then
		priority = Enum.RenderPriority.Camera.Value - 1
	else
		priority = Enum.RenderPriority.Camera.Value + 1
	end
	if rotateBound and rotatePriority == priority then
		return
	end
	if rotateBound then
		RunService:UnbindFromRenderStep(ROTATE_BINDING)
		rotateBound = false
	end
	RunService:BindToRenderStep(ROTATE_BINDING, priority, rotationStep)
	rotatePriority = priority
	rotateBound = true
end

function rotation.clear()
	table.clear(rotateTargets)
	releaseAutoRotate()
	resetShiftlockState()
	rotateCameraLocking = false
	rotatePending = Vector2.zero
end

function rotation.track(character: any, seconds: any)
	if rotateMode ~= "Camera" or not character then
		return
	end
	local now = os.clock()
	rotateTargets[character] = math.max(rotateTargets[character] or 0, now + (seconds or 0.3))
	rotation.refreshBinding()
end

function rotation.isActive()
	return rotateMode == "Camera" and activeTarget(os.clock()) ~= nil
end

function rotation.setMode(mode: any)
	rotateMode = mode == "Camera" and "Camera" or "Silent"
	rotation.clear()
	if rotateMode == "Camera" then
		task.spawn(function()
			pcall(rotation.refreshBinding)
		end)
	elseif rotateBound then
		RunService:UnbindFromRenderStep(ROTATE_BINDING)
		rotateBound = false
	end
end

function rotation.stop()
	rotateMode = "Silent"
	rotation.clear()
	if rotateBound then
		RunService:UnbindFromRenderStep(ROTATE_BINDING)
		rotateBound = false
	end
	if cameraHooked and rotateHookInput then
		pcall(function()
			if rotateHookInput.getRotation == cameraHook then
				rotateHookInput.getRotation = rotateOriginalGetRotation
			end
		end)
	end
	cameraHooked = false
	rotateHookInput = nil
	rotateOriginalGetRotation = nil
end

function rotation.mode()
	return rotateMode
end

local autoEnabled = false
local chainArmed = false
local lockedGuy: any = nil
local frontSet: any = {}
local guyStunUntil = 0
local pendingGuyHit: any = {}
local lastHealth: any = {}
local lastBlockTarget: any = nil
local lastBlockAt = 0
local lastCounterSentAt = 0
local counterFlightUntil = 0
local counterToken = 0
local lastReactionHandled = 0
local localCharacter: any = nil
local localConnections: any = {}
local guiStatusLabel: any = nil
local guiCallbacks: any = {
	onArmed = function(armed: any) end,
	refreshEnabled = function(enabled: any) end,
	refreshMode = function(mode: any) end,
	refreshKeycap = function() end,
	refreshHud = function(text: any) end,
	refreshAutoBlock = function(enabled: any) end,
	destroy = function() end,
	toggleGui = function() end,
}
local chainReason: any = "Ready"
local statusHoldUntil = 0
local statusHoldText: any = nil
local unloaded = false
local HIT_ARM_WINDOW = 0.45
local BLOCK_REACT_WINDOW = 1.2

local function refreshStatus()
	local label = guiStatusLabel
	local now = os.clock()
	local text
	if statusHoldText and now < statusHoldUntil then
		text = statusHoldText
	else
		statusHoldText = nil
		statusHoldUntil = 0
		text = chainReason
	end
	if label and label.Parent and label.Text ~= text then
		label.Text = text
	end
	pcall(function()
		guiCallbacks.refreshHud(text)
	end)
end

local function setStatus(text: any, ...: any)
	local holdSeconds = ...
	local now = os.clock()
	if holdSeconds and holdSeconds > 0 then
		statusHoldText = text
		statusHoldUntil = now + holdSeconds
	else
		statusHoldText = nil
		statusHoldUntil = 0
		chainReason = text
	end
	refreshStatus()
end

local function currentFriend(): any
	if not lockedGuy then
		return nil
	end
	for character in pairs(frontSet) do
		if character ~= lockedGuy and isAlive(character) then
			return character
		end
	end
	return nil
end

local function hasFriendInFront(): any
	if not lockedGuy then
		return false
	end
	for character in pairs(frontSet) do
		if character ~= lockedGuy and isAlive(character) then
			return true
		end
	end
	return false
end

local function filterFrontCharacters(characters: any): any
	local list: any = {}
	local myCharacter: any = LocalPlayer.Character
	local myRoot: any = rootOf(myCharacter)
	local myHumanoid: any = humanoidOf(myCharacter)
	if not myRoot or not myHumanoid or myHumanoid.Health <= 0 then
		return list
	end
	local camera: any = workspace.CurrentCamera
	local lookSource: any = camera and camera.CFrame.LookVector or myRoot.CFrame.LookVector
	local lookFlat: any = flat(lookSource)
	if lookFlat.Magnitude < 0.001 then
		lookFlat = flat(myRoot.CFrame.LookVector)
	end
	if lookFlat.Magnitude < 0.001 then
		return list
	end
	lookFlat = lookFlat.Unit
	local myPosition: any = myRoot.Position
	local ranked: any = {}
	for _, character in ipairs(characters) do
		if character ~= myCharacter and isAlive(character) then
			local root: any = rootOf(character)
			if root then
				local offset: any = flat(root.Position - myPosition)
				local distance: any = offset.Magnitude
				if distance <= CONFIG.MaxDistance then
					local forwardDot = 1
					if distance > 0.05 then
						forwardDot = offset.Unit:Dot(lookFlat)
					end
					if forwardDot >= CONFIG.MinForwardDot then
						table.insert(ranked, {character = character, distance = distance})
					end
				end
			end
		end
	end
	table.sort(ranked, function(a: any, b: any)
		return a.distance < b.distance
	end)
	for _, entry in ipairs(ranked) do
		table.insert(list, entry.character)
	end
	return list
end

local function dispatchM1()
	local pressedOk = pressMouse()
	if not pressedOk then
		local remote = communicate()
		if remote then
			pcall(function()
				remote:FireServer({Tick = 1, Goal = "LeftClick", MousePos = Mouse.Hit})
			end)
		end
	end
	task.delay(CONFIG.M1HoldTime, function()
		local releasedOk = releaseMouse()
		if not releasedOk then
			local remote = communicate()
			if remote then
				pcall(function()
					remote:FireServer({Tick = 1, Goal = "LeftClickRelease"})
				end)
			end
		end
	end)
end

local scheduleCounterM1: any = nil

local function sendCounterM1(): any
	if not autoEnabled or not chainArmed then
		return false
	end
	if not isAlive(lockedGuy) then
		return false
	end
	local now = os.clock()
	if now - lastCounterSentAt < CONFIG.CounterM1MinInterval then
		scheduleCounterM1()
		return false
	end
	lastCounterSentAt = now
	counterFlightUntil = now + (CONFIG.CounterM1Flight or 0.22)
	if CONFIG.Mode == "Camera" then
		rotation.track(lockedGuy, 0.8)
	end
	dispatchM1()
	return true
end

scheduleCounterM1 = function()
	if not autoEnabled or not chainArmed then
		return
	end
	local now = os.clock()
	local jitter = CONFIG.CounterM1Jitter or 0
	local delay = math.max(CONFIG.CounterM1Delay or 0.08, 0) + math.random() * math.max(jitter, 0)
	local minGap = math.max(CONFIG.CounterM1MinInterval or 0, 0)
	local fireAt = math.max(now + delay, lastCounterSentAt + minGap)
	counterToken = counterToken + 1
	local token = counterToken
	task.delay(math.max(fireAt - now, 0), function()
		if token ~= counterToken then
			return
		end
		if not autoEnabled or not chainArmed then
			return
		end
		sendCounterM1()
	end)
end

local function handleReaction()
	local now = os.clock()
	if lastBlockAt == 0 or now - lastBlockAt > BLOCK_REACT_WINDOW then
		return
	end
	if now - lastReactionHandled < (CONFIG.CounterReactDebounce or 0.16) then
		return
	end
	lastReactionHandled = now
	lastBlockAt = 0
	block.release()
	if not autoEnabled or not chainArmed then
		return
	end
	local attacker = lastBlockTarget
	if not attacker or not isAlive(attacker) or attacker == lockedGuy then
		attacker = currentFriend()
	end
	if not attacker then
		return
	end
	scheduleCounterM1()
end

local function breakChain(reason: any)
	if not chainArmed then
		return
	end
	chainArmed = false
	local previousGuy = lockedGuy
	lockedGuy = nil
	lastBlockTarget = nil
	lastBlockAt = 0
	counterFlightUntil = 0
	counterToken = counterToken + 1
	guyStunUntil = 0
	table.clear(frontSet)
	if previousGuy then
		pendingGuyHit[previousGuy] = nil
	end
	if CONFIG.Mode == "Camera" then
		rotation.clear()
	end
	chainReason = autoEnabled and "Watching" or "Ready"
	if reason then
		setStatus((autoEnabled and "Watching" or "Ready") .. " | " .. tostring(reason), 1.4)
	else
		setStatus(chainReason)
	end
	pcall(function()
		guiCallbacks.onArmed(false)
	end)
end

local function lockChain(guy: any, now: any)
	if chainArmed or not guy or not isAlive(guy) then
		return
	end
	chainArmed = true
	lockedGuy = guy
	guyStunUntil = now + CONFIG.GuyStunDuration
	lastBlockTarget = nil
	lastBlockAt = 0
	counterFlightUntil = 0
	counterToken = counterToken + 1
	if CONFIG.Mode == "Camera" then
		rotation.track(guy, 0.35)
	end
	chainReason = "Armed | friend M1"
	setStatus(chainReason)
	pcall(function()
		guiCallbacks.onArmed(true)
	end)
end

local function onThreatHandler(character: any, move: any, hitAt: any, endsAt: any, track: any)
	if not autoEnabled or not chainArmed then
		return false
	end
	if not move or move.kind ~= "m1" then
		return false
	end
	if not character or character == lockedGuy or not frontSet[character] then
		return false
	end
	if not isAlive(character) then
		return false
	end
	if not block.canBlock(LocalPlayer.Character) then
		return false
	end
	if not block.hold(math.max(endsAt - os.clock(), 0)) then
		return false
	end
	lastBlockTarget = character
	lastBlockAt = os.clock()
	watchInterrupt(track, endsAt)
	return true
end

local function unbindLocalCharacter()
	for _, connection in ipairs(localConnections) do
		connection:Disconnect()
	end
	table.clear(localConnections)
end

local function recordLocalDamage(value: any)
	if value == nil then
		return
	end
	local id = hitId(value)
	if id == "" then
		return
	end
	for _, player in ipairs(Players:GetPlayers()) do
		if hitId(player.UserId) == id then
			local victim = player.Character
			if victim then
				pendingGuyHit[victim] = os.clock()
			end
		end
	end
end

local function bindLocalCharacter(character: any)
	unbindLocalCharacter()
	localCharacter = character
	if not character then
		return
	end
	local damageConnection: any = character:GetAttributeChangedSignal("LastDamageDone"):Connect(function()
		local ok, value = pcall(function()
			return character:GetAttribute("LastDamageDone")
		end)
		if ok then
			recordLocalDamage(value)
		end
	end)
	table.insert(localConnections, damageConnection)
	local lastReactValue = 0
	local okReact, currentReact = pcall(function()
		return character:GetAttribute("BlockReact")
	end)
	if okReact and type(currentReact) == "number" then
		lastReactValue = math.abs(currentReact)
	end
	local reactConnection: any = character:GetAttributeChangedSignal("BlockReact"):Connect(function()
		local ok, value = pcall(function()
			return character:GetAttribute("BlockReact")
		end)
		if not ok then
			return
		end
		local numeric = type(value) == "number" and math.abs(value) or 0
		if numeric > lastReactValue then
			lastReactValue = numeric
			handleReaction()
		elseif numeric < lastReactValue then
			lastReactValue = numeric
		end
	end)
	table.insert(localConnections, reactConnection)
	local humanoid = humanoidOf(character)
	if humanoid then
		local lastLocalHealth = humanoid.Health
		local healthConnection: any = humanoid.HealthChanged:Connect(function(health: any)
			if health < lastLocalHealth - 0.01 and chainArmed then
				breakChain("interrupted")
			end
			lastLocalHealth = health
		end)
		table.insert(localConnections, healthConnection)
		local stateConnection: any = humanoid.StateChanged:Connect(function(_: any, newState: any)
			if chainArmed and STUN_STATES[newState] then
				breakChain("interrupted")
			end
		end)
		table.insert(localConnections, stateConnection)
	end
end

local function chainTick()
	if unloaded then
		return
	end
	local now = os.clock()
	local myCharacter: any = LocalPlayer.Character
	if myCharacter and myCharacter ~= localCharacter then
		bindLocalCharacter(myCharacter)
	end
	local allCharacters: any = collectCharacters()
	local seen: any = {}
	for _, character in ipairs(allCharacters) do
		seen[character] = true
		local humanoid: any = humanoidOf(character)
		if humanoid then
			local health: any = humanoid.Health
			local previous: any = lastHealth[character]
			if previous and health < previous - 0.01 then
				pendingGuyHit[character] = now
				if chainArmed and character == lockedGuy then
					guyStunUntil = math.max(guyStunUntil, now + CONFIG.GuyStunDuration)
				end
			end
			lastHealth[character] = health
		end
	end
	for character in pairs(lastHealth) do
		if not seen[character] then
			lastHealth[character] = nil
		end
	end
	for character, hitTime in pairs(pendingGuyHit) do
		if now - hitTime > 2 then
			pendingGuyHit[character] = nil
		end
	end

	if not autoEnabled then
		if chainArmed then
			breakChain(nil)
		end
		refreshStatus()
		return
	end
	local myHumanoid: any = humanoidOf(myCharacter)
	if not myCharacter or not rootOf(myCharacter) or not myHumanoid or myHumanoid.Health <= 0 then
		if chainArmed then
			breakChain("down")
		end
		return
	end

	local front = filterFrontCharacters(allCharacters)
	table.clear(frontSet)
	for _, character in ipairs(front) do
		frontSet[character] = true
	end

	if chainArmed then
		if not lockedGuy or not frontSet[lockedGuy] or not isAlive(lockedGuy) then
			breakChain("middle lost")
			return
		end
		if not hasFriendInFront() then
			breakChain("no friend ahead")
			return
		end
		if isCharacterStunned(lockedGuy) then
			guyStunUntil = math.max(guyStunUntil, now + 0.3)
		end
		if now > guyStunUntil and now >= counterFlightUntil then
			breakChain("stun ended")
			return
		end
		if CONFIG.Mode == "Camera" then
			rotation.track(lockedGuy, 0.35)
		end
		refreshStatus()
	else
		if #front >= 2 then
			local candidate = front[1]
			local hitTime = pendingGuyHit[candidate]
			local hitRecently = hitTime ~= nil and now - hitTime <= HIT_ARM_WINDOW
			if isCharacterStunned(candidate) or hitRecently then
				lockChain(candidate, now)
			else
				chainReason = "Watching | 2 ahead"
				refreshStatus()
			end
		else
			chainReason = "Watching"
			refreshStatus()
		end
	end
end

local function setAutoEnabled(value: any)
	value = value and true or false
	if autoEnabled == value then
		return
	end
	autoEnabled = value
	if value then
		chainReason = "Watching"
		setStatus("Watching")
	else
		counterToken = counterToken + 1
		breakChain(nil)
		block.cancel()
		rotation.clear()
		chainReason = "Ready"
		setStatus("Ready")
	end
	getgenv().sigmaandskibidi_enabled = autoEnabled
	pcall(function()
		guiCallbacks.refreshEnabled(autoEnabled)
	end)
end

local function setMode(mode: any)
	local normalized = mode == "Camera" and "Camera" or "Silent"
	CONFIG.Mode = normalized
	getgenv().sigmaandskibidi_mode = normalized
	rotation.setMode(normalized)
	if normalized == "Camera" and chainArmed and lockedGuy then
		rotation.track(lockedGuy, 0.35)
	end
	pcall(function()
		guiCallbacks.refreshMode(normalized)
	end)
end

local keybindConnection: any = nil
local playerCharacterConnection: any = nil
local api: any = nil
local autoBlock: any = {enabled = false, bound = false, threats = {}, lockedHumanoid = nil, lockedAutoRotate = nil, steerTarget = nil, turnRate = 0}
local setAutoBlockEnabled: any = function(_value: any) end

do
	local AUTO_BLOCK_BINDING = "SigmaAndSkibidiAutoBlock"
	local AUTO_BLOCK_PRIORITY = Enum.RenderPriority.Camera.Value - 3

	local function autoBlockYaw(direction: any)
		return math.atan2(-direction.X, -direction.Z)
	end

	local function autoBlockVector(yaw: any)
		return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	end

	local function autoBlockReleaseSteer()
		local locked = autoBlock.lockedHumanoid
		if locked then
			local saved = autoBlock.lockedAutoRotate
			pcall(function()
				locked.AutoRotate = saved
			end)
			autoBlock.lockedHumanoid = nil
			autoBlock.lockedAutoRotate = nil
		end
		autoBlock.turnRate = 0
		autoBlock.steerTarget = nil
	end

	local function onThreatStart(character: any, _move: any, hitAt: any, endsAt: any, _track: any)
		if not character then
			return
		end
		local now = os.clock()
		local untilAt = math.max(tonumber(endsAt) or now, tonumber(hitAt) or now, now + 0.3) + 0.12
		autoBlock.threats[character] = math.max(autoBlock.threats[character] or 0, untilAt)
	end

	local function autoBlockPick(now: any): (any, any, any)
		local character = LocalPlayer.Character
		local mine = rootOf(character)
		if not mine then
			return nil, nil, false
		end
		local cfg = CONFIG.AutoBlock
		local dashWindow = moveData.dashAssist and moveData.dashAssist.window or 0.6
		local pingLead = pingMilliseconds() / 1000
		local bestChar: any = nil
		local bestDir: any = nil
		local bestScore = math.huge
		local bestUrgent = false
		for other in pairs(watchedCharacters) do
			if other ~= character and isAlive(other) then
				local root = rootOf(other)
				if root then
					local offset = flat(root.Position - mine.Position)
					local distance = offset.Magnitude
					local vertical = math.abs(root.Position.Y - mine.Position.Y)
					if distance <= cfg.NoticeRange and vertical <= cfg.Vertical then
						local threatAt = autoBlock.threats[other]
						local threatActive = threatAt ~= nil and threatAt > now
						local dashedAt = dashAt[other]
						local dashActive = dashedAt ~= nil and now - dashedAt <= dashWindow
						local decision = decisions[other]
						local decisionActive = decision ~= nil and now - decision.t <= 0.35 and decision.inside == true
						local velocity = estimateMotion(other, now)
						velocity = fasterOf(velocity, flat(root.AssemblyLinearVelocity))
						local lead = math.clamp(pingLead * 0.5 + distance * 0.006, cfg.LeadMin, cfg.LeadMax)
						local predicted = root.Position + velocity * lead
						local toTarget = flat(predicted - mine.Position)
						if toTarget.Magnitude < 0.05 then
							toTarget = distance >= 0.05 and offset or flat(root.CFrame.LookVector)
						end
						local theirLook = flat(root.CFrame.LookVector)
						local facingMe = 0
						if theirLook.Magnitude > 0.05 and distance > 0.05 then
							facingMe = -offset.Unit:Dot(theirLook.Unit)
						end
						local approaching = 0
						if distance > 0.05 and velocity.Magnitude > 0.05 then
							approaching = velocity.Unit:Dot(-offset.Unit)
						end
						local urgent = threatActive or decisionActive or dashActive or (distance <= 6.5 and facingMe >= 0.35)
						local qualify = distance <= cfg.Range or urgent or (facingMe >= 0.3) or (approaching >= 0.45)
						if qualify then
							local score = distance
							if threatActive then
								score = score - 120
							end
							if decisionActive then
								score = score - 100
							end
							if dashActive then
								score = score - 35
							end
							if distance > cfg.Range then
								score = score + 50
							end
							score = score - facingMe * 5 - approaching * 2
							if other == autoBlock.steerTarget then
								score = score - 3
							end
							if score < bestScore then
								bestScore = score
								bestChar = other
								bestDir = toTarget
								bestUrgent = urgent
							end
						end
					end
				end
			end
		end
		return bestChar, bestDir, bestUrgent
	end

	local function autoBlockStep(deltaTime: any)
		if unloaded or not autoBlock.enabled then
			return
		end
		local now = os.clock()
		for other, untilAt in pairs(autoBlock.threats) do
			if untilAt <= now or not isAlive(other) then
				autoBlock.threats[other] = nil
			end
		end
		local character = LocalPlayer.Character
		local mine = rootOf(character)
		local humanoid = humanoidOf(character)
		if not mine or not humanoid or humanoid.Health <= 0 then
			autoBlockReleaseSteer()
			block.dropGuard()
			return
		end
		if rotation.isActive() then
			autoBlockReleaseSteer()
			return
		end
		local target, direction, urgent = autoBlockPick(now)
		if not target or not direction or direction.Magnitude < 0.05 then
			autoBlockReleaseSteer()
			block.dropGuard()
			return
		end
		if autoBlock.lockedHumanoid ~= humanoid then
			autoBlockReleaseSteer()
			autoBlock.lockedHumanoid = humanoid
			autoBlock.lockedAutoRotate = humanoid.AutoRotate
		end
		autoBlock.steerTarget = target
		local cfg = CONFIG.AutoBlock
		local dt = math.clamp(tonumber(deltaTime) or 0.016, 0.001, 0.05)
		local currentYaw = autoBlockYaw(mine.CFrame.LookVector)
		local wantedYaw = autoBlockYaw(direction)
		local diff = wrapAngle(wantedYaw - currentYaw)
		local boost = urgent and cfg.UrgentBoost or 1
		local maxRate = cfg.MaxTurnRate * boost
		local desiredRate = math.clamp(diff * cfg.TurnResponse, -maxRate, maxRate)
		local maxChange = cfg.TurnAccel * boost * dt
		local rate = autoBlock.turnRate
		if rate < desiredRate then
			rate = math.min(rate + maxChange, desiredRate)
		elseif rate > desiredRate then
			rate = math.max(rate - maxChange, desiredRate)
		end
		local yawStep = rate * dt
		if math.abs(yawStep) > math.abs(diff) then
			yawStep = diff
			rate = diff / dt
		end
		autoBlock.turnRate = rate
		local newYaw = currentYaw + yawStep
		humanoid.AutoRotate = false
		mine.CFrame = CFrame.lookAt(mine.Position, mine.Position + autoBlockVector(newYaw))
		pcall(function()
			mine.AssemblyAngularVelocity = Vector3.zero
		end)
		block.guard(cfg.Hold)
	end

	setAutoBlockEnabled = function(value: any)
		value = value and true or false
		if autoBlock.enabled == value then
			return
		end
		autoBlock.enabled = value
		autoBlockEnabled = value
		if value then
			if not autoBlock.bound then
				autoBlock.bound = pcall(function()
					RunService:BindToRenderStep(AUTO_BLOCK_BINDING, AUTO_BLOCK_PRIORITY, autoBlockStep)
				end)
			end
			getgenv().sigmaandskibidi_autoblock = true
		else
			if autoBlock.bound then
				pcall(function()
					RunService:UnbindFromRenderStep(AUTO_BLOCK_BINDING)
				end)
				autoBlock.bound = false
			end
			autoBlockReleaseSteer()
			table.clear(autoBlock.threats)
			block.dropGuard()
			getgenv().sigmaandskibidi_autoblock = false
		end
		pcall(function()
			guiCallbacks.refreshAutoBlock(autoBlock.enabled)
		end)
	end

	autoBlock.onThreatStart = onThreatStart
	autoBlock.setEnabled = function(value: any)
		setAutoBlockEnabled(value)
	end
	autoBlock.isEnabled = function()
		return autoBlock.enabled
	end
	autoBlock.shutdown = function()
		if autoBlock.bound then
			pcall(function()
				RunService:UnbindFromRenderStep(AUTO_BLOCK_BINDING)
			end)
			autoBlock.bound = false
		end
		autoBlock.enabled = false
		autoBlockReleaseSteer()
		table.clear(autoBlock.threats)
	end
end

local function unload()
	if unloaded then
		return
	end
	unloaded = true
	chainArmed = false
	lockedGuy = nil
	lastBlockTarget = nil
	lastBlockAt = 0
	counterFlightUntil = 0
	table.clear(frontSet)
	table.clear(pendingGuyHit)
	table.clear(lastHealth)
	counterToken = counterToken + 1
	autoBlockEnabled = false
	autoBlock.shutdown()
	pcall(threats.stop)
	pcall(block.stop)
	pcall(rotation.stop)
	unbindLocalCharacter()
	if keybindConnection then
		keybindConnection:Disconnect()
		keybindConnection = nil
	end
	if playerCharacterConnection then
		playerCharacterConnection:Disconnect()
		playerCharacterConnection = nil
	end
	pcall(function()
		guiCallbacks.destroy()
	end)
	restoreNetworkFlags()
	if getgenv().sigmaandskibidi_unload == unload then
		getgenv().sigmaandskibidi_unload = nil
	end
	getgenv().sigmaandskibidi = nil
	getgenv().sigmaandskibidi_enabled = false
	getgenv().sigmaandskibidi_autoblock = false
end

do
	local candidates = {Enum.KeyCode.B, Enum.KeyCode.G, Enum.KeyCode.H, Enum.KeyCode.J}
	if AutoBlockKey == ToggleKey or AutoBlockKey == GuiToggleKey then
		local replacement: any = nil
		for _, candidate in ipairs(candidates) do
			if candidate ~= ToggleKey and candidate ~= GuiToggleKey then
				replacement = candidate
				break
			end
		end
		if replacement then
			AutoBlockKey = replacement
			getgenv().sigmaandskibidi_autoblock_keybind = replacement
		end
	end
end

keybindConnection = UserInputService.InputBegan:Connect(function(input: any, processed: any)
	if not input or unloaded then
		return
	end
	local key: any = nil
	if input.UserInputType == Enum.UserInputType.Keyboard then
		key = input.KeyCode
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.MouseButton3 then
		key = input.UserInputType
	end
	if not key then
		return
	end
	if keybindChanging then
		if key == Enum.KeyCode.Escape then
			keybindChanging = false
			keybindTarget = nil
			pcall(function()
				guiCallbacks.refreshKeycap()
			end)
			return
		end
		if keybindTarget == "autoblock" then
			if not isAutoBlockKey(key) then
				return
			end
			if key == ToggleKey or key == GuiToggleKey then
				return
			end
			AutoBlockKey = key
			getgenv().sigmaandskibidi_autoblock_keybind = key
		else
			if typeof(key) ~= "EnumItem" or key.EnumType ~= Enum.KeyCode then
				return
			end
			if not isAcceptableKey(key) then
				return
			end
			if key == AutoBlockKey then
				return
			end
			if keybindTarget == "gui" then
				if key == ToggleKey then
					return
				end
				GuiToggleKey = key
				getgenv().sigmaandskibidi_gui_keybind = key
			else
				if key == GuiToggleKey then
					return
				end
				ToggleKey = key
				getgenv().sigmaandskibidi_keybind = key
			end
		end
		keybindChanging = false
		keybindTarget = nil
		pcall(function()
			guiCallbacks.refreshKeycap()
		end)
		return
	end
	if input.UserInputType == Enum.UserInputType.Keyboard then
		if processed then
			return
		end
		if key == AutoBlockKey then
			setAutoBlockEnabled(not autoBlockEnabled)
		elseif key == ToggleKey then
			setAutoEnabled(not autoEnabled)
		elseif key == GuiToggleKey then
			pcall(function()
				guiCallbacks.toggleGui()
			end)
		end
		return
	end
	if key == AutoBlockKey then
		setAutoBlockEnabled(not autoBlockEnabled)
	end
end)

getgenv().sigmaandskibidi_enabled = false
getgenv().sigmaandskibidi_keybind = ToggleKey
getgenv().sigmaandskibidi_gui_keybind = GuiToggleKey
getgenv().sigmaandskibidi_autoblock_keybind = AutoBlockKey
getgenv().sigmaandskibidi_autoblock = false

rotation.setMode(CONFIG.Mode)

bindLocalCharacter(LocalPlayer.Character)
playerCharacterConnection = LocalPlayer.CharacterAdded:Connect(function(character: any)
	bindLocalCharacter(character)
	breakChain("respawned")
end)

threats.start({onThreat = onThreatHandler, onThreatStart = autoBlock.onThreatStart})

task.spawn(function()
	while not unloaded do
		local ok, err = pcall(chainTick)
		if not ok then
			warn("SigmaAndSkibidi chain error: " .. tostring(err))
		end
		task.wait(0.05)
	end
end)

getgenv().sigmaandskibidi_unload = unload
api = {
	version = "2.0",
	config = CONFIG,
	setEnabled = setAutoEnabled,
	setMode = setMode,
	setAutoBlock = setAutoBlockEnabled,
	isEnabled = function()
		return autoEnabled
	end,
	isAutoBlockEnabled = function()
		return autoBlock.enabled
	end,
	isArmed = function()
		return chainArmed
	end,
	unload = unload,
}
getgenv().sigmaandskibidi = api

local AVATAR_OWNER_B64 = [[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]]

local AVATAR_TESTER_B64 = [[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]]

local AVATAR_HELPER_B64 = [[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]]

local AVATAR_MIT_B64 = [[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]]

local GLOW_RED_B64 = [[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]]

local GRID_DOTS_B64 = [[iVBORw0KGgoAAAANSUhEUgAAABgAAAAYCAYAAADgdz34AAAASUlEQVR42mNgGAWjYBQMLvD//3+m////M5Gih5EEwzkYGBjkodyHjIyMP6jtcvX///+vh2J1Yn3CROtgHRxBREkkj4JRMAroAAAWjCmfvL7IXwAAAABJRU5ErkJggg==]]

local ICON_HOME_B64 = [[iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAFDklEQVR42u2bTWgkRRTHf9XT2T24GUgkYPbuSfyIYDAELysYPOnJo4fVNeBpL15dvQvrSUIgHvRiwPsuKKtgFInsiiD4cfBmFPFjNzEHd7r7edhX+FL2zHRnpnpmkikYuumprq7/v/7v1atX3U5EOM0l4ZSXKQFTAk55SUf4bAe09DwHRuKN3YhmAVcC2I2ChFEooKUjPgu8otc2gQPz34lVgAc4D1wDlvX6V8BzwC9Nk5A0rLYcWASuK/i7QAd4ArgJrGqdVE3ixBCQApmCvqmAc+AMMGOI+RS4pHWTJkhIGvL0GXAR+FiB5kbqmZ4XetwErpqZoRW1hyIS69cy51flv5LrMTPXCvPz/18XkTm9P43Vz1jgfYfnRGTbAA9BviciV0rI6ejxlogsxSQh5sg/KCK7CuRuAFBUFf6eiyKyHyjDk/CniKxpvURE3LgS4Az4NRH5IwDige0rYE/WGT1fFpEfg7rWTC6b5yTjRoAdmXXT6XA09xRoKGl/Pi8iO8E9hWln09RtjQsBLQNiwwAP7XlXRBZ72LNtZ9O0UwTt7PRpp1ECykYuKxm5LRGZrTByVkmXS5SU9VFSowTMlNhup4ftUtF2rY2vqROs4ktcUwRYZ9fPe78wgPf2I7uk06Ftu9ts0opNgH3AGw3M31Xjie3jBk0xOjPsCK5fRDkQ6cMKbophyHFIZrdWxy/UefBqj+CmIyKXBnVINVS4rDNBt6BpvWrQ1C+4aZngplMyzfkpadV00EVcYFkSFs3UWxg1+v5tVAmaqtjdhnlIHsj+ExE5H0HydYKvt7U/eUn8saMxSle/kHTJEeTAec3crJsUla8vutb/ENjTxEaTubzcJFl2tT8S5CByzTB9qYmYrDS3UCJ772h+CySfB1ITrdM29taUAvyz2iJyuyQ2yHoETUk3BfiszAVgC1gIMjc2ReWPMyPeWwDYD/pkk68e06xiumAyT/9LifkGnlU5/aP/e+l8C/xkTABtbBQbC6J92wd+MGbhCfncgHeKRRTbEbKSoFE0Xe2As3pMgY+AFeB7A5ymMrcVUu22ZMDTwFtGtR7LtQDrEQK8zG8AL6lz+xl4HXgG+Bs4NyH7neeA14CXFceeYrphnHzpzpCXzLvAtl47NHLKJ4AAMdnkLeADg8MZ9XbdGvM3HxqJyag2LwcgwU+Vh4FjrLQvkCtbbkJGnePiSPuwOCybdDWdpphjMQQ1jGx32A0BQNRt8zSyNy6Ax4Erev5NxXsf1fvfBG6ZtiaGAD9qD+h6YkGvP1+znRUl49dYSkgjjn4OPKLgO3pNKjjVxIz4AvBQzPcGYhHg5fqdhqZts4JMa6oom+RXZO4YAJ6Ar4HbPfqzokdp4h2B2ATYNz0KBfSqrtHLyhmV+3xTgVfaQEQWlvuUCGvTXu6zTS+wRrGWL8yaowgIKJi+KTolYErAlIApAZM1CyQmYJHAqyc96icD1LeD55okwJXM8wc9pq+Dkljg0EyFg9QvTBK0MQKygIg2997+zHq03+Zo9vadPqFwnfoAjw1izmnNuu2AgBR4qqZ6liLXl2ET4CO2OeBhk2eTYEOCinn7fpspdesnQSR5to5fSGvswtwBPuPeHsEgZtSKVN+D/kKX4JWySFU/mPAM3w+8DzxplreMSRrc6SrzReD3qhmkOl+M2AbnxpSAv+omUut+MuOGnDInQi6yVv/SY67vHeO7I9RIJCjTtcCUgJNR/gWmYdxesIj9DQAAAABJRU5ErkJggg==]]

local ICON_SCRIPT_B64 = [[iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAEIElEQVR42u2bO2gUURSGv5kdNT5JlChEEJNIfMSIjZrGMlgLmkIQTCMoCBGsfVUWAQUhqIUiPhCJjZWgrYqNihG00KQQRBEiQQ1idncs9hy8DEl2sjtz52bWC4Fhs8ns+e//n/Ofc2e9MAxp5OXT4MtVADz5SX0FjgIQNioDdOfXAJuM1xoGgILs/gVgrQ0APIeqQAAUgaPAVWA5MCUAhHkHwAfKQDfwEhgFeuW1ct4loLpfCdwGFgMTwoaGSIIFoCS63yl0f29D/y4AUJCdPgAcB35L0J8bAQDVfQdwTa4L8rvXtvyAn7HufeAu0CLBBsA08M0WAEHG1L8I7JHrgoAyBXzMMwNM3Q/KdWAEOylJ0ctjFVDdrwOGJWg/stvjwI+0DVBWAGhQt4BWASP6GcZtVQDbAARC7bNAn6F7ZmBA7gBQ3fcBZwSIYJbP8tZmS+xb1H2rUD+ssrsTeZsI+RL0sCS/mXSvoPwExvLEAG1xB6XsRXUfTZBTwPe8AOBLwL3AkOh+tuC15f0A/DJYs2ABUKu7Grgj94kz6PwiYHhYLE1pZv0r0uwUq9xLd/udvC+YJwilWhkTpKj7AeBgjODNNSbvL9piQNIjMS15O4BnQJNBf6owwAOuA59i2ODQyB1NwCXpIOdtn5MEQNvbJuA50DNLyUt6PQT6pY0uZykB1f1lCb5Yw/+Pq+WSADsqMvtTa+JMigE61xsQGhdTTLChsdO7gFfG/TNJgr7cvEN2f656n8TSPuKkBB/UkzTrZYBnaPypTHfS1L2COyLUD+qtGH5C1B8yRltpBa/AfqUyQfaSODSphwEa/H7ggSSiuAamFpC0j9gHPK5H90nkALPe35Ogl6Soe02q5yT4ICmzVCsD1HC0UznGno7RwOjftAA3gRUxZgMm9V8Ae43zwnChHo728O/gw49Z8ial5I0Z7HOiGfLmoWel7W6jdMYtecck+CDpPiFIwJSU5gFWCeiKOfDQ4G8A99MI3vZUWGm7PcbUV88J3wAnksr4WQMQSqPUUQWA0GDWEZkQpTYiCywfiKwC1lcBIFGr6woD9D6dVJ79mW3spcGPSI8fpD0c8S0yAGDzHH4hFavr2tng1jn0rMEelumOnycAqlUAtbrnDatbWogzwbno30TlEbgtkZY5VavrCgO0BLZFQNGSNwEckp4izNuzwhrsRmBppAHSAYdpdcvk7HDUM0rgIiNAK1bXJQC2Rzo8K1bXBQBUz90zNFGpW10XACgL9Tsjjc4pw+pmsvs2yqD2AM1Unv1pltcTm+q6zgDVf7v0ANi2uq4A0GmUOKtW1xUAuuT6tG2rm3UO0PL2CNhAZSCKTaubNQPKwDLRf79x+uvMF5XSZIBWgDZgG/DEFd1ndS7gubTzWYzEwkb+7nAZ/n952sn1F89fST/d8tI9AAAAAElFTkSuQmCC]]

local ICON_GEAR_B64 = [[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]]

local ICON_EXTRA_B64 = [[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]]

local COLORS = {
	Base = Color3.fromRGB(8, 9, 12),
	BaseDeep = Color3.fromRGB(5, 6, 8),
	Sidebar = Color3.fromRGB(11, 12, 16),
	Surface = Color3.fromRGB(15, 17, 22),
	SurfaceHi = Color3.fromRGB(21, 23, 30),
	SurfaceTop = Color3.fromRGB(28, 31, 40),
	Panel = Color3.fromRGB(16, 18, 24),
	PanelTint = Color3.fromRGB(23, 15, 19),
	PanelHover = Color3.fromRGB(26, 29, 37),
	Raised = Color3.fromRGB(24, 27, 34),
	RaisedHover = Color3.fromRGB(34, 37, 47),
	Accent = Color3.fromRGB(255, 45, 63),
	AccentHover = Color3.fromRGB(255, 92, 102),
	AccentSoft = Color3.fromRGB(255, 130, 136),
	AccentDeep = Color3.fromRGB(158, 18, 34),
	AccentInk = Color3.fromRGB(62, 12, 20),
	AccentTint = Color3.fromRGB(40, 14, 19),
	Ember = Color3.fromRGB(255, 122, 61),
	Text = Color3.fromRGB(242, 239, 235),
	Muted = Color3.fromRGB(156, 158, 170),
	Dim = Color3.fromRGB(118, 122, 138),
	Stroke = Color3.fromRGB(43, 46, 58),
	StrokeSoft = Color3.fromRGB(26, 28, 37),
	Edge = Color3.fromRGB(38, 42, 55),
	Ink = Color3.fromRGB(20, 12, 14),
	Success = Color3.fromRGB(92, 220, 160),
}

local FONT_HEAD = Enum.Font.Oswald
local FONT_BODY = Enum.Font.Gotham
local FONT_BOLD = Enum.Font.GothamBold

local function makeInstance(className: any, props: any, ...: any): any
	local children = ...
	local object: any = Instance.new(className)
	for key, value in pairs(props) do
		if key ~= "Parent" then
			object[key] = value
		end
	end
	if children then
		for _, child in ipairs(children) do
			local childObject: any = child
			childObject.Parent = object
		end
	end
	if props.Parent then
		object.Parent = props.Parent
	end
	return object
end

local function rounded(parent: any, radius: any): any
	return makeInstance("UICorner", {
		CornerRadius = UDim.new(0, radius),
		Parent = parent,
	})
end

local function stroked(parent: any, color: any, thickness: any): any
	return makeInstance("UIStroke", {
		Color = color,
		Thickness = thickness or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

local function makeGradient(parent: any, colorA: any, colorB: any, rotation: any): any
	return makeInstance("UIGradient", {
		Color = ColorSequence.new(colorA, colorB),
		Rotation = rotation or 0,
		Parent = parent,
	})
end

COLORS.Sheens = {}

local function addSheen(parent: any, zIndex: any, radius: any): any
	local sheen = makeInstance("Frame", {
		Name = "Sheen",
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(1, 1),
		Size = UDim2.new(1, -2, 1, -2),
		ZIndex = zIndex or 2,
		Parent = parent,
	})
	rounded(sheen, math.max(1, (radius or 8) - 2))
	local gradient = makeInstance("UIGradient", {
		Rotation = 115,
		Offset = Vector2.new(-0.9, 0),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.34, 1),
			NumberSequenceKeypoint.new(0.5, 0.974),
			NumberSequenceKeypoint.new(0.66, 1),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = sheen,
	})
	table.insert(COLORS.Sheens, gradient)
	return gradient
end

local function makeLabel(props: any): any
	local base = {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Font = FONT_BODY,
		TextColor3 = COLORS.Text,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	}
	for key, value in pairs(props) do
		base[key] = value
	end
	return makeInstance("TextLabel", base)
end

local function makeButton(props: any): any
	local base = {
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Font = FONT_BODY,
		TextColor3 = COLORS.Text,
		TextSize = 12,
		Text = "",
	}
	for key, value in pairs(props) do
		base[key] = value
	end
	return makeInstance("TextButton", base)
end

local B64_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local b64Values = {}
for index = 1, #B64_CHARS do
	b64Values[string.byte(B64_CHARS, index)] = index - 1
end

local function decodeBase64(data: any)
	local pieces = {}
	local count = 0
	local accumulator = 0
	local bits = 0
	for index = 1, #data do
		local code = string.byte(data, index)
		if code == 61 then
			break
		end
		local value = b64Values[code]
		if value then
			accumulator = accumulator * 64 + value
			bits = bits + 6
			while bits >= 8 do
				bits = bits - 8
				local divisor = 2 ^ bits
				count = count + 1
				pieces[count] = string.char(math.floor(accumulator / divisor) % 256)
				accumulator = accumulator % divisor
			end
		end
	end
	return table.concat(pieces)
end

local function loadEmbeddedAsset(key: any, filename: any, encoded: any)
	if type(encoded) ~= "string" or #encoded == 0 then
		return nil
	end
	local cache = getgenv().sigmaandskibidi_assets
	if type(cache) ~= "table" then
		cache = {}
		getgenv().sigmaandskibidi_assets = cache
	end
	if type(cache[key]) == "string" and #cache[key] > 0 then
		return cache[key]
	end
	if type(writefile) ~= "function" or type(getcustomasset) ~= "function" then
		return nil
	end
	local exists = false
	if type(isfile) == "function" then
		local ok, result = pcall(function()
			return isfile(filename)
		end)
		exists = ok and result == true
	end
	if not exists then
		local decoded = decodeBase64(encoded)
		if #decoded == 0 then
			return nil
		end
		local ok = pcall(function()
			writefile(filename, decoded)
		end)
		if not ok then
			return nil
		end
	end
	local ok, uri = pcall(function()
		return getcustomasset(filename)
	end)
	if ok and type(uri) == "string" and #uri > 0 then
		cache[key] = uri
		return uri
	end
	return nil
end

local EXTRA: any = {}

EXTRA.enabled = true
EXTRA.invisEnabled = true
EXTRA.guardEnabled = true
EXTRA.refresh = function() end
EXTRA.scanNow = function() end
EXTRA.setEnabled = function(enabled: any)
	EXTRA.enabled = enabled == true
end
EXTRA.setInvisEnabled = function(enabled: any)
	EXTRA.invisEnabled = enabled == true
end
EXTRA.setGuardEnabled = function(enabled: any)
	EXTRA.guardEnabled = enabled == true
end
EXTRA.stats = function()
	return {
		enabled = EXTRA.enabled == true,
		invisEnabled = EXTRA.invisEnabled == true,
		guardEnabled = EXTRA.guardEnabled == true,
	}
end

local function encodeQuery(text: any)
	local ok, encoded = pcall(function()
		return HttpService:UrlEncode(tostring(text))
	end)
	if ok and type(encoded) == "string" then
		return encoded
	end
	return tostring(text)
end

local function httpGet(url: any): any
	local ok, body = pcall(function()
		local response: any = request({Url = url, Method = "GET"})
		if type(response) == "table" then
			return response.Body or response.body
		end
		return nil
	end)
	if ok and type(body) == "string" and #body > 0 then
		return body
	end
	local ok2, body2 = pcall(function()
		local response: any = http_request({Url = url, Method = "GET"})
		if type(response) == "table" then
			return response.Body or response.body
		end
		return nil
	end)
	if ok2 and type(body2) == "string" and #body2 > 0 then
		return body2
	end
	local fallbackOk, fallbackBody = pcall(function()
		local gameAny: any = game
		return gameAny:HttpGet(url)
	end)
	if fallbackOk and type(fallbackBody) == "string" and #fallbackBody > 0 then
		return fallbackBody
	end
	return nil
end

local function decodeJson(body: any): any
	if type(body) ~= "string" or #body == 0 then
		return nil
	end
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(body)
	end)
	if ok then
		return decoded
	end
	return nil
end

local function serverListFrom(decoded: any): any
	if type(decoded) ~= "table" then
		return nil
	end
	if type(decoded.servers) == "table" then
		return decoded.servers
	end
	if type(decoded.data) == "table" then
		if type(decoded.data.servers) == "table" then
			return decoded.data.servers
		end
		if #decoded.data > 0 then
			return decoded.data
		end
	end
	if #decoded > 0 then
		return decoded
	end
	return nil
end

local function regionFromServer(entry: any): (any, any)
	if type(entry) ~= "table" then
		return nil, nil
	end
	local city = entry.city
	local countryCode = entry.region_code or entry.country_code
	if (type(city) ~= "string" or #city == 0) and type(entry.server) == "table" then
		city = city or entry.server.city
		countryCode = countryCode or entry.server.region_code or entry.server.country_code
	end
	if type(city) == "string" and #city > 0 then
		if type(countryCode) == "string" and #countryCode == 2 then
			return city, string.upper(countryCode)
		end
		return city, nil
	end
	return nil, nil
end

local function jobIdFromEntry(entry: any): any
	if type(entry) == "string" then
		if #entry > 8 then
			return entry
		end
		return nil
	end
	if type(entry) ~= "table" then
		return nil
	end
	for _, key in ipairs({"id", "job_id", "jobId", "server_id", "serverId", "guid"}) do
		local value = entry[key]
		if type(value) == "string" and #value > 8 then
			return value
		end
	end
	if type(entry.server) == "table" then
		return jobIdFromEntry(entry.server)
	end
	return nil
end

local function findHopCandidate(): (any, any)
	local placeId: any = game.PlaceId
	local currentJob: any = game.JobId
	if type(currentJob) ~= "string" or #currentJob == 0 then
		return nil, "No live server"
	end
	local detailsUrl = "https://apis.rovalra.com/v1/servers/details?place_id=" .. tostring(placeId) .. "&server_ids=" .. encodeQuery(currentJob)
	local details: any = decodeJson(httpGet(detailsUrl))
	local city: any = nil
	local countryCode: any = nil
	local detailsList: any = serverListFrom(details)
	if detailsList then
		for _, entry in ipairs(detailsList) do
			local foundCity, foundCountryCode = regionFromServer(entry)
			if foundCity then
				city = foundCity
				countryCode = foundCountryCode
				break
			end
		end
	end
	local candidates: any = {}
	local seen: any = {[currentJob] = true}
	if city then
		local regionUrl = "https://apis.rovalra.com/v1/servers/region?place_id=" .. tostring(placeId) .. "&limit=100&city=" .. encodeQuery(city)
		if countryCode and #countryCode == 2 then
			regionUrl = regionUrl .. "&country=" .. encodeQuery(countryCode)
		end
		regionUrl = regionUrl .. "&cursor=0"
		local regionList: any = serverListFrom(decodeJson(httpGet(regionUrl)))
		if regionList then
			for _, entry in ipairs(regionList) do
				local id = jobIdFromEntry(entry)
				if id and not seen[id] then
					seen[id] = true
					table.insert(candidates, id)
				end
			end
		end
	end
	if #candidates > 0 then
		return candidates[math.random(1, #candidates)], city
	end
	local publicUrl = "https://games.roblox.com/v1/games/" .. tostring(placeId) .. "/servers/Public?limit=100&sortOrder=Asc&excludeFullGames=true"
	local publicList: any = serverListFrom(decodeJson(httpGet(publicUrl)))
	if publicList then
		for _, entry in ipairs(publicList) do
			local id = jobIdFromEntry(entry)
			if id and not seen[id] then
				seen[id] = true
				table.insert(candidates, id)
			end
		end
	end
	if #candidates == 0 then
		return nil, "No servers found"
	end
	return candidates[math.random(1, #candidates)], city and ("region " .. city) or "public"
end

local function rejoinServer()
	local jobId = game.JobId
	if type(jobId) ~= "string" or #jobId == 0 then
		setStatus("No live server", 2.5)
		return
	end
	setStatus("Rejoining | same server", 4)
	local ok = pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, jobId, LocalPlayer)
	end)
	if not ok then
		setStatus("Rejoin failed", 3)
	end
end

local function hopServer()
	setStatus("Finding region | RoValra", 6)
	local ok, candidate, regionInfo = pcall(findHopCandidate)
	if not ok then
		setStatus("Region lookup failed", 3)
		return
	end
	if not candidate then
		setStatus(tostring(regionInfo or "No servers found"), 3)
		return
	end
	setStatus("Hopping | " .. tostring(regionInfo or "public"), 5)
	local teleportOk = pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, candidate, LocalPlayer)
	end)
	if not teleportOk then
		setStatus("Hop failed", 3)
	end
end

local function buildGui()
	local W: any = {}
	table.clear(COLORS.Sheens)
	W.glowUri = loadEmbeddedAsset("ui_glow_red_png", "sigmaandskibidi_glow_red.png", GLOW_RED_B64)
	W.gridUri = loadEmbeddedAsset("ui_grid_dots_png", "sigmaandskibidi_grid_dots.png", GRID_DOTS_B64)
	W.homeIconUri = loadEmbeddedAsset("ui_icon_home_png", "sigmaandskibidi_icon_home.png", ICON_HOME_B64)
	W.scriptIconUri = loadEmbeddedAsset("ui_icon_script_png", "sigmaandskibidi_icon_script.png", ICON_SCRIPT_B64)
	W.gearIconUri = loadEmbeddedAsset("ui_icon_gear_png", "sigmaandskibidi_icon_gear.png", ICON_GEAR_B64)
	W.extraIconUri = loadEmbeddedAsset("ui_icon_extra_png", "sigmaandskibidi_icon_extra.png", ICON_EXTRA_B64)
	W.refreshers = {
		keycap = function() end,
		mode = function(mode: any) end,
		enabled = function(enabled: any) end,
		extra = function(state: any) end,
	}
	W.modeButtons = {}
	W.navButtons = {}
	W.pages = {}
	W.currentPage = nil
	W.showPage = function(id: any) end
	W.guiConnections = {}
	W.guiExternalConnections = {}
	W.hudEnabled = getgenv().sigmaandskibidi_hud ~= false
	W.setHudEnabled = function(enabled: any) end

	local function playTween(object: any, duration: any, goal: any, _style: any, _direction: any): any
		local info = TweenInfo.new(duration or 0.24, Enum.EasingStyle.Cubic, Enum.EasingDirection.InOut)
		local anim = TweenService:Create(object, info, goal)
		anim:Play()
		return anim
	end

	local function attachPress(button: any)
		local scale = makeInstance("UIScale", {Scale = 1, Parent = button})
		button.MouseButton1Down:Connect(function()
			playTween(scale, 0.08, {Scale = 0.955})
		end)
		button.MouseButton1Up:Connect(function()
			playTween(scale, 0.16, {Scale = 1})
		end)
		button.MouseLeave:Connect(function()
			playTween(scale, 0.16, {Scale = 1})
		end)
	end

	local function makePanel(parent: any, x: any, y: any, w: any, h: any, tinted: any, radius: any)
		local frame = makeInstance("Frame", {
			BackgroundColor3 = tinted and COLORS.PanelTint or COLORS.Surface,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, h),
			ClipsDescendants = true,
			Parent = parent,
		})
		rounded(frame, radius or 8)
		stroked(frame, COLORS.Edge, 1)
		addSheen(frame, 2, radius or 8)
		makeInstance("Frame", {
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0.86,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(1, 0),
			Size = UDim2.new(1, -2, 0, 1),
			ZIndex = 2,
			Parent = frame,
		})
		if tinted then
			makeGradient(frame, Color3.fromRGB(54, 21, 28), Color3.fromRGB(10, 10, 14), 90)
		else
			makeGradient(frame, Color3.fromRGB(35, 39, 52), Color3.fromRGB(13, 15, 21), 90)
		end
		return frame
	end

	local function makeKeycap(parent: any, x: any, y: any, w: any, h: any, fontSize: any)
		local button = makeButton({
			Text = "",
			BackgroundColor3 = COLORS.Raised,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, h),
			ZIndex = 5,
			Parent = parent,
		})
		rounded(button, 6)
		local stroke = stroked(button, COLORS.Stroke, 1)
		makeInstance("Frame", {
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0.82,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(1, 0),
			Size = UDim2.new(1, -2, 0, 1),
			ZIndex = 6,
			Parent = button,
		})
		makeInstance("Frame", {
			BackgroundColor3 = COLORS.BaseDeep,
			BackgroundTransparency = 0.4,
			BorderSizePixel = 0,
			Position = UDim2.new(0, 1, 1, -4),
			Size = UDim2.new(1, -2, 0, 3),
			ZIndex = 6,
			Parent = button,
		})
		local label = makeLabel({
			Text = "",
			Font = FONT_HEAD,
			TextSize = fontSize or 17,
			TextColor3 = COLORS.Text,
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			ZIndex = 7,
			Parent = button,
		})
		attachPress(button)
		return button, stroke, label
	end

	local function pageHeader(page: any, index: any, title: any, subtitle: any)
		local tick = makeInstance("Frame", {
			BackgroundColor3 = COLORS.Accent,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(26, 18),
			Size = UDim2.fromOffset(3, 38),
			ZIndex = 3,
			Parent = page,
		})
		rounded(tick, 1)
		makeGradient(tick, COLORS.AccentHover, COLORS.AccentDeep, 90)
		makeLabel({
			Text = index .. "  " .. subtitle,
			Font = FONT_BOLD,
			TextSize = 9,
			TextColor3 = COLORS.AccentSoft,
			Position = UDim2.fromOffset(40, 8),
			Size = UDim2.fromOffset(420, 12),
			ZIndex = 3,
			Parent = page,
		})
		makeLabel({
			Text = title,
			Font = FONT_HEAD,
			TextSize = 32,
			TextColor3 = COLORS.Text,
			Position = UDim2.fromOffset(40, 18),
			Size = UDim2.fromOffset(360, 40),
			ZIndex = 3,
			Parent = page,
		})
		local rule = makeInstance("Frame", {
			BackgroundColor3 = COLORS.Edge,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(24, 68),
			Size = UDim2.fromOffset(640, 1),
			ZIndex = 2,
			Parent = page,
		})
		makeInstance("UIGradient", {
			Transparency = NumberSequence.new(0.1, 1),
			Parent = rule,
		})
	end

	if not PlayerGui then
		return
	end

	W.screenGui = makeInstance("ScreenGui", {
		Name = "SigmaAndSkibidiGui",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 50,
		Parent = PlayerGui,
	})

	W.window = makeInstance("Frame", {
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(920, 600),
		BackgroundColor3 = COLORS.Base,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 1,
		Parent = W.screenGui,
	})
	rounded(W.window, 10)
	stroked(W.window, COLORS.Stroke, 1)
	makeGradient(W.window, Color3.fromRGB(12, 14, 20), COLORS.BaseDeep, 90)
	W.gridTile = makeInstance("ImageLabel", {
		Name = "GridTile",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Image = W.gridUri or "",
		ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(24, 24),
		ImageTransparency = 0.87,
		Position = UDim2.fromOffset(232, 52),
		Size = UDim2.fromOffset(688, 548),
		ZIndex = 2,
		Parent = W.window,
	})

	W.titleKeyLabel = nil
	do
	W.titleBar = makeInstance("Frame", {
		Name = "TitleBar",
		BackgroundColor3 = COLORS.SurfaceTop,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(920, 52),
		ZIndex = 4,
		Parent = W.window,
	})
	makeGradient(W.titleBar, Color3.fromRGB(43, 49, 64), Color3.fromRGB(11, 13, 18), 90)
	W.titleGlow = makeInstance("ImageLabel", {
		Name = "TitleGlow",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Image = W.glowUri or "",
		Position = UDim2.fromOffset(-44, -48),
		Size = UDim2.fromOffset(176, 156),
		ImageTransparency = 0.42,
		ZIndex = 3,
		Parent = W.titleBar,
	})
	makeInstance("Frame", {
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.86,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(8, 0),
		Size = UDim2.new(1, -16, 0, 1),
		ZIndex = 7,
		Parent = W.titleBar,
	})
	W.titleSweep = makeInstance("Frame", {
		BackgroundColor3 = COLORS.AccentHover,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(-180, 51),
		Size = UDim2.fromOffset(180, 1),
		ZIndex = 6,
		Parent = W.titleBar,
	})
	makeInstance("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = W.titleSweep,
	})
	makeInstance("Frame", {
		BackgroundColor3 = COLORS.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 51),
		Size = UDim2.fromOffset(920, 1),
		ZIndex = 5,
		Parent = W.titleBar,
	})
	do
		local titleGlow = makeInstance("Frame", {
			BackgroundColor3 = COLORS.Accent,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, 51),
			Size = UDim2.fromOffset(340, 1),
			ZIndex = 6,
			Parent = W.titleBar,
		})
		makeInstance("UIGradient", {
			Color = ColorSequence.new(COLORS.AccentHover, COLORS.AccentDeep),
			Transparency = NumberSequence.new(0, 1),
			Parent = titleGlow,
		})
	end

	W.emblem = makeInstance("Frame", {
		Name = "Emblem",
		BackgroundColor3 = COLORS.Accent,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 9),
		Size = UDim2.fromOffset(34, 34),
		ZIndex = 7,
		Parent = W.titleBar,
	})
	rounded(W.emblem, 8)
	makeGradient(W.emblem, COLORS.AccentHover, COLORS.AccentDeep, 90)
	stroked(W.emblem, COLORS.AccentHover, 1)
	makeLabel({
		Text = "S",
		Font = FONT_HEAD,
		TextSize = 21,
		TextColor3 = COLORS.Text,
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 8,
		Parent = W.emblem,
	})
	makeLabel({
		Text = "<font color=\"#ff4453\">SKIBIDI</font> AND <font color=\"#ff4453\">SIGMA</font>",
		RichText = true,
		Font = FONT_HEAD,
		TextSize = 21,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(58, 5),
		Size = UDim2.fromOffset(260, 24),
		ZIndex = 7,
		Parent = W.titleBar,
	})
	do
		local buildDot = makeInstance("Frame", {
			BackgroundColor3 = COLORS.Accent,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(59, 33),
			Size = UDim2.fromOffset(3, 3),
			ZIndex = 7,
			Parent = W.titleBar,
		})
		rounded(buildDot, 2)
	end
	makeLabel({
		Text = "BUILD 3.5",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(66, 29),
		Size = UDim2.fromOffset(120, 11),
		ZIndex = 7,
		Parent = W.titleBar,
	})

	W.dragBar = makeButton({
		Text = "",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(252, 0),
		Size = UDim2.fromOffset(390, 52),
		ZIndex = 9,
		Parent = W.titleBar,
	})

	W.titleChip = makeInstance("Frame", {
		Name = "KeyChip",
		BackgroundColor3 = COLORS.BaseDeep,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(654, 13),
		Size = UDim2.fromOffset(124, 26),
		ZIndex = 10,
		Parent = W.titleBar,
	})
	rounded(W.titleChip, 13)
	stroked(W.titleChip, COLORS.Stroke, 1)
	makeGradient(W.titleChip, Color3.fromRGB(23, 26, 36), COLORS.BaseDeep, 90)
	W.pingChip = makeInstance("Frame", {
		Name = "PingChip",
		BackgroundColor3 = COLORS.BaseDeep,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(552, 13),
		Size = UDim2.fromOffset(90, 26),
		ZIndex = 10,
		Parent = W.titleBar,
	})
	rounded(W.pingChip, 13)
	stroked(W.pingChip, COLORS.Stroke, 1)
	makeGradient(W.pingChip, Color3.fromRGB(23, 26, 36), COLORS.BaseDeep, 90)
	W.pingDot = makeInstance("Frame", {
		BackgroundColor3 = COLORS.Success,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(11, 11),
		Size = UDim2.fromOffset(4, 4),
		ZIndex = 11,
		Parent = W.pingChip,
	})
	rounded(W.pingDot, 2)
	makeLabel({
		Text = "PING",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(20, 8),
		Size = UDim2.fromOffset(30, 10),
		ZIndex = 11,
		Parent = W.pingChip,
	})
	W.pingChipLabel = makeLabel({
		Text = "0 ms",
		Font = FONT_HEAD,
		TextSize = 13,
		TextColor3 = COLORS.Success,
		Position = UDim2.fromOffset(46, 3),
		Size = UDim2.fromOffset(36, 20),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 11,
		Parent = W.pingChip,
	})
	makeLabel({
		Text = "TOGGLE",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(10, 7),
		Size = UDim2.fromOffset(54, 11),
		ZIndex = 11,
		Parent = W.titleChip,
	})
	W.titleKeyBadge = makeInstance("Frame", {
		BackgroundColor3 = COLORS.BaseDeep,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(70, 4),
		Size = UDim2.fromOffset(48, 18),
		ZIndex = 11,
		Parent = W.titleChip,
	})
	rounded(W.titleKeyBadge, 4)
	stroked(W.titleKeyBadge, COLORS.StrokeSoft, 1)
	W.titleKeyLabel = makeLabel({
		Text = keyLabel(ToggleKey),
		Font = FONT_HEAD,
		TextSize = 12,
		TextColor3 = COLORS.AccentSoft,
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 12,
		Parent = W.titleKeyBadge,
	})
	end

	W.hideButton = makeButton({
		Text = "HIDE GUI",
		Font = FONT_BOLD,
		TextSize = 10,
		TextColor3 = COLORS.Muted,
		BackgroundColor3 = COLORS.SurfaceHi,
		Position = UDim2.fromOffset(800, 12),
		Size = UDim2.fromOffset(104, 28),
		ZIndex = 10,
		Parent = W.titleBar,
	})
	rounded(W.hideButton, 14)
	W.hideStroke = stroked(W.hideButton, COLORS.Stroke, 1)
	attachPress(W.hideButton)

	W.sidebar = makeInstance("Frame", {
		Name = "Sidebar",
		BackgroundColor3 = COLORS.Sidebar,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 52),
		Size = UDim2.fromOffset(232, 548),
		ClipsDescendants = true,
		ZIndex = 4,
		Parent = W.window,
	})
	makeGradient(W.sidebar, Color3.fromRGB(20, 23, 33), COLORS.BaseDeep, 90)
	makeInstance("Frame", {
		BackgroundColor3 = COLORS.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(231, 0),
		Size = UDim2.fromOffset(1, 548),
		ZIndex = 5,
		Parent = W.sidebar,
	})
	makeLabel({
		Text = "NAVIGATION",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(16, 20),
		Size = UDim2.fromOffset(120, 11),
		ZIndex = 6,
		Parent = W.sidebar,
	})

	W.navIndicator = makeInstance("Frame", {
		Name = "NavIndicator",
		BackgroundColor3 = COLORS.Accent,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(14, 54),
		Size = UDim2.fromOffset(4, 28),
		ZIndex = 6,
		Parent = W.sidebar,
	})
	rounded(W.navIndicator, 2)
	makeGradient(W.navIndicator, COLORS.AccentHover, COLORS.AccentDeep, 90)

	local function paintNav(id: any, active: any)
		local entry = W.navButtons[id]
		if not entry then
			return
		end
		entry.button:SetAttribute("Active", active == true)
		entry.button.BackgroundColor3 = active and Color3.fromRGB(62, 18, 28) or COLORS.SurfaceHi
		playTween(entry.button, 0.22, {BackgroundTransparency = active and 0 or 1})
		playTween(entry.stroke, 0.22, {Transparency = active and 0 or 1, Color = active and COLORS.Accent or COLORS.Stroke})
		playTween(entry.glow, 0.22, {ImageTransparency = active and 0.76 or 1})
		playTween(entry.icon, 0.22, {ImageColor3 = active and COLORS.AccentSoft or COLORS.Muted})
		playTween(entry.index, 0.22, {TextColor3 = active and COLORS.AccentSoft or COLORS.Dim})
		playTween(entry.label, 0.22, {TextColor3 = active and COLORS.Text or COLORS.Muted})
		playTween(entry.sub, 0.22, {TextColor3 = active and COLORS.AccentSoft or COLORS.Dim})
	end

	local function makeNav(id: any, indexText: any, labelText: any, subText: any, iconUri: any, y: any)
		local button = makeButton({
			Text = "",
			BackgroundTransparency = 1,
			BackgroundColor3 = COLORS.SurfaceHi,
			Position = UDim2.fromOffset(14, y),
			Size = UDim2.fromOffset(204, 52),
			ZIndex = 3,
			Parent = W.sidebar,
		})
		rounded(button, 8)
		local stroke = stroked(button, COLORS.Stroke, 1)
		stroke.Transparency = 1
		local glow = makeInstance("ImageLabel", {
			Name = "Glow",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Image = W.glowUri or "",
			ImageTransparency = 1,
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.new(1, 0, 1, 0),
			ZIndex = 2,
			Parent = button,
		})
		local icon = makeInstance("ImageLabel", {
			Name = "Icon",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Image = iconUri or "",
			ImageColor3 = COLORS.Muted,
			Position = UDim2.fromOffset(22, 14),
			Size = UDim2.fromOffset(24, 24),
			ZIndex = 5,
			Parent = button,
		})
		local label = makeLabel({
			Text = labelText,
			Font = FONT_HEAD,
			TextSize = 17,
			TextColor3 = COLORS.Muted,
			Position = UDim2.fromOffset(54, 8),
			Size = UDim2.fromOffset(130, 22),
			ZIndex = 5,
			Parent = button,
		})
		local sub = makeLabel({
			Text = subText,
			Font = FONT_BOLD,
			TextSize = 8,
			TextColor3 = COLORS.Dim,
			Position = UDim2.fromOffset(55, 30),
			Size = UDim2.fromOffset(110, 11),
			ZIndex = 5,
			Parent = button,
		})
		local index = makeLabel({
			Text = indexText,
			Font = FONT_HEAD,
			TextSize = 10,
			TextColor3 = COLORS.Dim,
			Position = UDim2.fromOffset(168, 19),
			Size = UDim2.fromOffset(20, 12),
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 5,
			Parent = button,
		})
		W.navButtons[id] = {button = button, stroke = stroke, glow = glow, icon = icon, index = index, label = label, sub = sub}
		attachPress(button)
		button.MouseEnter:Connect(function()
			if button:GetAttribute("Active") == true then
				return
			end
			playTween(button, 0.18, {BackgroundTransparency = 0.35})
			playTween(stroke, 0.18, {Transparency = 0.45})
			playTween(glow, 0.18, {ImageTransparency = 0.9})
			playTween(icon, 0.18, {ImageColor3 = COLORS.AccentSoft})
			playTween(label, 0.18, {TextColor3 = COLORS.Text})
		end)
		button.MouseLeave:Connect(function()
			if button:GetAttribute("Active") == true then
				return
			end
			paintNav(id, false)
		end)
		button.MouseButton1Click:Connect(function()
			W.showPage(id)
		end)
	end

	makeNav("home", "01", "HOME", "OVERVIEW", W.homeIconUri, 42)
	makeNav("main", "02", "MAIN SCRIPT", "CONTROLS", W.scriptIconUri, 102)
	makeNav("extra", "03", "EXTRA", "ANTI HEADLESS", W.extraIconUri, 162)
	makeNav("settings", "04", "SETTINGS", "INPUTS", W.gearIconUri, 222)

	W.statusCard = makeInstance("Frame", {
		Name = "StatusCard",
		BackgroundColor3 = COLORS.Surface,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(14, 376),
		Size = UDim2.fromOffset(204, 124),
		ZIndex = 5,
		Parent = W.sidebar,
	})
	rounded(W.statusCard, 8)
	stroked(W.statusCard, COLORS.Edge, 1)
	makeGradient(W.statusCard, Color3.fromRGB(37, 41, 54), Color3.fromRGB(13, 15, 21), 90)
	addSheen(W.statusCard, 5, 8)
	makeInstance("Frame", {
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.86,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(1, 0),
		Size = UDim2.new(1, -2, 0, 1),
		ZIndex = 7,
		Parent = W.statusCard,
	})
	do
		local statusRing = makeInstance("Frame", {
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(11, 13),
			Size = UDim2.fromOffset(13, 13),
			ZIndex = 6,
			Parent = W.statusCard,
		})
		rounded(statusRing, 7)
		W.statusRingStroke = stroked(statusRing, COLORS.AccentDeep, 1)
		W.statusRingStroke.Transparency = 0.45
	end
	W.statusDot = makeInstance("Frame", {
		BackgroundColor3 = COLORS.Dim,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(14, 16),
		Size = UDim2.fromOffset(7, 7),
		ZIndex = 7,
		Parent = W.statusCard,
	})
	rounded(W.statusDot, 4)
	makeLabel({
		Text = "STATUS",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(28, 13),
		Size = UDim2.fromOffset(140, 11),
		ZIndex = 6,
		Parent = W.statusCard,
	})
	guiStatusLabel = makeLabel({
		Text = "Ready",
		Font = FONT_HEAD,
		TextSize = 20,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(14, 29),
		Size = UDim2.fromOffset(176, 26),
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 6,
		Parent = W.statusCard,
	})
	makeInstance("Frame", {
		BackgroundColor3 = COLORS.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(14, 64),
		Size = UDim2.fromOffset(176, 1),
		ZIndex = 6,
		Parent = W.statusCard,
	})
	makeLabel({
		Text = "TOGGLE KEY",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(14, 76),
		Size = UDim2.fromOffset(90, 11),
		ZIndex = 6,
		Parent = W.statusCard,
	})
	W.sideKeyLabel = makeLabel({
		Text = keyLabel(ToggleKey),
		Font = FONT_HEAD,
		TextSize = 14,
		TextColor3 = COLORS.AccentSoft,
		Position = UDim2.fromOffset(118, 72),
		Size = UDim2.fromOffset(72, 18),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 6,
		Parent = W.statusCard,
	})
	makeInstance("Frame", {
		BackgroundColor3 = COLORS.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(14, 92),
		Size = UDim2.fromOffset(176, 1),
		ZIndex = 6,
		Parent = W.statusCard,
	})
	makeLabel({
		Text = "PING",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(14, 102),
		Size = UDim2.fromOffset(90, 11),
		ZIndex = 6,
		Parent = W.statusCard,
	})
	W.sidePingLabel = makeLabel({
		Text = "0 ms",
		Font = FONT_HEAD,
		TextSize = 14,
		TextColor3 = COLORS.Success,
		Position = UDim2.fromOffset(104, 98),
		Size = UDim2.fromOffset(86, 18),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 6,
		Parent = W.statusCard,
	})
	makeLabel({
		Text = "v3.5",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(14, 518),
		Size = UDim2.fromOffset(204, 11),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 6,
		Parent = W.sidebar,
	})

	W.content = makeInstance("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(232, 52),
		Size = UDim2.fromOffset(688, 548),
		ClipsDescendants = true,
		ZIndex = 3,
		Parent = W.window,
	})

	W.heroGlow = makeInstance("ImageLabel", {
		Name = "HeroGlow",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Image = W.glowUri or "",
		Position = UDim2.fromOffset(-34, -36),
		Size = UDim2.fromOffset(640, 400),
		ImageTransparency = 0.44,
		ZIndex = 2,
		Parent = W.content,
	})
	W.footerGlow = makeInstance("ImageLabel", {
		Name = "FooterGlow",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Image = W.glowUri or "",
		Position = UDim2.fromOffset(360, 250),
		Size = UDim2.fromOffset(420, 380),
		ImageTransparency = 0.7,
		ZIndex = 2,
		Parent = W.content,
	})

	W.restoreChip = makeButton({
		Text = "S&S",
		Font = FONT_HEAD,
		TextSize = 14,
		TextColor3 = COLORS.AccentSoft,
		BackgroundColor3 = COLORS.SurfaceHi,
		Position = UDim2.fromOffset(18, 18),
		Size = UDim2.fromOffset(62, 34),
		Visible = false,
		ZIndex = 20,
		Parent = W.screenGui,
	})
	rounded(W.restoreChip, 8)
	W.restoreChipStroke = stroked(W.restoreChip, COLORS.AccentDeep, 1)

	local function makePage(id: any)
		local page = makeInstance("Frame", {
			Name = id,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1),
			Visible = false,
			ZIndex = 3,
			Parent = W.content,
		})
		W.pages[id] = page
		return page
	end

	W.homePage = makePage("home")
	pageHeader(W.homePage, "01", "HOME", "OVERVIEW")
	makeLabel({
		Text = "IN SERVER",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(478, 13),
		Size = UDim2.fromOffset(186, 11),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
		Parent = W.homePage,
	})
	W.playerCountLabel = makeLabel({
		Text = "",
		RichText = true,
		Font = FONT_HEAD,
		TextSize = 26,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(478, 25),
		Size = UDim2.fromOffset(186, 30),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
		Parent = W.homePage,
	})

	W.homeStateStroke = nil
	W.homeStateDot = nil
	W.homeStateLabel = nil
	do
	W.banner = makePanel(W.homePage, 24, 82, 640, 150, true, 9)
	do
		local bannerRail = makeInstance("Frame", {
			BackgroundColor3 = COLORS.Accent,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(3, 150),
			ZIndex = 2,
			Parent = W.banner,
		})
		makeGradient(bannerRail, COLORS.AccentHover, COLORS.AccentDeep, 90)
	end

	W.eyebrow = makeInstance("Frame", {
		BackgroundColor3 = COLORS.AccentTint,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(20, 14),
		Size = UDim2.fromOffset(128, 18),
		ZIndex = 4,
		Parent = W.banner,
	})
	rounded(W.eyebrow, 4)
	stroked(W.eyebrow, COLORS.AccentDeep, 1)
	makeLabel({
		Text = "AUTO BLACK FLASH",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = COLORS.AccentSoft,
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 5,
		Parent = W.eyebrow,
	})
	makeLabel({
		Text = "TSB NATIVE",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(158, 17),
		Size = UDim2.fromOffset(120, 11),
		ZIndex = 4,
		Parent = W.banner,
	})
	do
		makeInstance("Frame", {
			BackgroundColor3 = COLORS.StrokeSoft,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(436, 14),
			Size = UDim2.fromOffset(1, 120),
			ZIndex = 4,
			Parent = W.banner,
		})
		makeLabel({
			Text = "PROFILE",
			Font = FONT_BOLD,
			TextSize = 8,
			TextColor3 = COLORS.Dim,
			Position = UDim2.fromOffset(452, 16),
			Size = UDim2.fromOffset(168, 11),
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 4,
			Parent = W.banner,
		})
		local metrics = {
			{label = "RANGE", value = tostring(CONFIG.AutoBlock.Range)},
			{label = "TURN RATE", value = string.format("%.1f", CONFIG.AutoBlock.MaxTurnRate)},
			{label = "M1 DELAY", value = string.format("%.2fs", CONFIG.CounterM1Delay)},
		}
		for metricIndex, metric in ipairs(metrics) do
			local metricY = 34 + (metricIndex - 1) * 28
			makeLabel({
				Text = metric.label,
				Font = FONT_BOLD,
				TextSize = 8,
				TextColor3 = COLORS.Dim,
				Position = UDim2.fromOffset(452, metricY + 3),
				Size = UDim2.fromOffset(90, 12),
				ZIndex = 4,
				Parent = W.banner,
			})
			makeLabel({
				Text = metric.value,
				Font = FONT_HEAD,
				TextSize = 15,
				TextColor3 = COLORS.AccentSoft,
				Position = UDim2.fromOffset(542, metricY - 1),
				Size = UDim2.fromOffset(78, 18),
				TextXAlignment = Enum.TextXAlignment.Right,
				ZIndex = 4,
				Parent = W.banner,
			})
			if metricIndex < 3 then
				makeInstance("Frame", {
					BackgroundColor3 = COLORS.StrokeSoft,
					BorderSizePixel = 0,
					Position = UDim2.fromOffset(452, metricY + 21),
					Size = UDim2.fromOffset(168, 1),
					ZIndex = 4,
					Parent = W.banner,
				})
			end
		end
		makeInstance("Frame", {
			BackgroundColor3 = COLORS.StrokeSoft,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(452, 111),
			Size = UDim2.fromOffset(168, 1),
			ZIndex = 4,
			Parent = W.banner,
		})
		makeLabel({
			Text = "PING",
			Font = FONT_BOLD,
			TextSize = 8,
			TextColor3 = COLORS.Dim,
			Position = UDim2.fromOffset(452, 121),
			Size = UDim2.fromOffset(90, 12),
			ZIndex = 4,
			Parent = W.banner,
		})
		W.profilePingLabel = makeLabel({
			Text = "0 ms",
			Font = FONT_HEAD,
			TextSize = 15,
			TextColor3 = COLORS.Success,
			Position = UDim2.fromOffset(542, 117),
			Size = UDim2.fromOffset(78, 18),
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 4,
			Parent = W.banner,
		})
	end
	makeLabel({
		Text = "BLACK FLASH",
		Font = FONT_HEAD,
		TextSize = 46,
		TextColor3 = COLORS.Accent,
		Position = UDim2.fromOffset(24, 40),
		Size = UDim2.fromOffset(420, 54),
		TextTransparency = 0.58,
		ZIndex = 3,
		Parent = W.banner,
	})
	local heroTitle = makeLabel({
		Text = "BLACK FLASH",
		Font = FONT_HEAD,
		TextSize = 46,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(20, 36),
		Size = UDim2.fromOffset(420, 54),
		ZIndex = 4,
		Parent = W.banner,
	})
	makeInstance("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 170, 179)),
		Rotation = 90,
		Parent = heroTitle,
	})
	W.flashRule = makeInstance("Frame", {
		BackgroundColor3 = COLORS.Accent,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(22, 96),
		Size = UDim2.fromOffset(26, 2),
		ZIndex = 4,
		Parent = W.banner,
	})
	rounded(W.flashRule, 1)
	makeGradient(W.flashRule, COLORS.AccentHover, COLORS.AccentDeep, 0)
	makeLabel({
		Text = "THE STRONGEST BATTLEGROUNDS",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(56, 90),
		Size = UDim2.fromOffset(280, 11),
		ZIndex = 4,
		Parent = W.banner,
	})
	makeLabel({
		Text = "Silent counter with native M1 input",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(22, 108),
		Size = UDim2.fromOffset(340, 13),
		ZIndex = 4,
		Parent = W.banner,
	})
	W.homeStateChip = makeInstance("Frame", {
		BackgroundColor3 = COLORS.BaseDeep,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(20, 124),
		Size = UDim2.fromOffset(216, 20),
		ZIndex = 4,
		Parent = W.banner,
	})
	rounded(W.homeStateChip, 5)
	W.homeStateStroke = stroked(W.homeStateChip, COLORS.StrokeSoft, 1)
	W.homeStateDot = makeInstance("Frame", {
		BackgroundColor3 = COLORS.Dim,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(9, 7),
		Size = UDim2.fromOffset(6, 6),
		ZIndex = 5,
		Parent = W.homeStateChip,
	})
	rounded(W.homeStateDot, 3)
	W.homeStateLabel = makeLabel({
		Text = "AUTO BLACK FLASH : OFF",
		Font = FONT_BOLD,
		TextSize = 9,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(22, 4),
		Size = UDim2.fromOffset(188, 12),
		ZIndex = 5,
		Parent = W.homeStateChip,
	})
	end

	do
	W.serverCard = makeInstance("Frame", {
		BackgroundColor3 = COLORS.Surface,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(24, 248),
		Size = UDim2.fromOffset(392, 126),
		ClipsDescendants = true,
		Parent = W.homePage,
	})
	rounded(W.serverCard, 8)
	stroked(W.serverCard, COLORS.Edge, 1)
	makeGradient(W.serverCard, Color3.fromRGB(35, 39, 52), Color3.fromRGB(13, 15, 21), 90)
	addSheen(W.serverCard, 2, 8)
	makeInstance("Frame", {
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.86,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(1, 0),
		Size = UDim2.new(1, -2, 0, 1),
		ZIndex = 3,
		Parent = W.serverCard,
	})
	makeLabel({
		Text = "01",
		Font = FONT_HEAD,
		TextSize = 12,
		TextColor3 = COLORS.AccentSoft,
		Position = UDim2.fromOffset(16, 13),
		Size = UDim2.fromOffset(20, 16),
		ZIndex = 3,
		Parent = W.serverCard,
	})
	makeLabel({
		Text = "SERVER CONTROL",
		Font = FONT_HEAD,
		TextSize = 17,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(39, 9),
		Size = UDim2.fromOffset(200, 22),
		ZIndex = 3,
		Parent = W.serverCard,
	})
	makeLabel({
		Text = "SHORTCUTS",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(286, 15),
		Size = UDim2.fromOffset(90, 11),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
		Parent = W.serverCard,
	})
	makeInstance("Frame", {
		BackgroundColor3 = COLORS.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 38),
		Size = UDim2.fromOffset(360, 1),
		ZIndex = 2,
		Parent = W.serverCard,
	})

	local function makeCommandRow(parent: any, x: any, y: any, w: any, title: any, sub: any)
		local button = makeButton({
			Text = "",
			BackgroundColor3 = COLORS.Raised,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, 34),
			ZIndex = 4,
			Parent = parent,
		})
		rounded(button, 6)
		local stroke = stroked(button, COLORS.StrokeSoft, 1)
		makeLabel({
			Text = title,
			Font = FONT_BOLD,
			TextSize = 10,
			TextColor3 = COLORS.Text,
			Position = UDim2.fromOffset(14, 4),
			Size = UDim2.fromOffset(260, 13),
			ZIndex = 5,
			Parent = button,
		})
		makeLabel({
			Text = sub,
			Font = FONT_BODY,
			TextSize = 9,
			TextColor3 = COLORS.Dim,
			Position = UDim2.fromOffset(14, 17),
			Size = UDim2.fromOffset(260, 12),
			ZIndex = 5,
			Parent = button,
		})
		local arrow = makeLabel({
			Text = ">",
			Font = FONT_HEAD,
			TextSize = 15,
			TextColor3 = COLORS.Dim,
			Position = UDim2.fromOffset(w - 28, 7),
			Size = UDim2.fromOffset(16, 18),
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 5,
			Parent = button,
		})
		attachPress(button)
		button.MouseEnter:Connect(function()
			playTween(button, 0.16, {BackgroundColor3 = COLORS.RaisedHover})
			playTween(stroke, 0.16, {Color = COLORS.Stroke})
			playTween(arrow, 0.16, {TextColor3 = COLORS.AccentSoft, Position = UDim2.fromOffset(w - 25, 7)})
		end)
		button.MouseLeave:Connect(function()
			playTween(button, 0.18, {BackgroundColor3 = COLORS.Raised})
			playTween(stroke, 0.18, {Color = COLORS.StrokeSoft})
			playTween(arrow, 0.18, {TextColor3 = COLORS.Dim, Position = UDim2.fromOffset(w - 28, 7)})
		end)
		return button
	end

	W.rejoinButton = makeCommandRow(W.serverCard, 16, 46, 360, "REJOIN SERVER", "Reset session state")
	W.rejoinButton.MouseButton1Click:Connect(function()
		pcall(rejoinServer)
	end)
	W.hopButton = makeCommandRow(W.serverCard, 16, 84, 360, "SERVER HOP", "Move to a fresh server")
	W.hopButton.MouseButton1Click:Connect(function()
		task.spawn(function()
			pcall(hopServer)
		end)
	end)
	end

	W.liveCard = makeInstance("Frame", {
		BackgroundColor3 = COLORS.Surface,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(432, 248),
		Size = UDim2.fromOffset(232, 126),
		ClipsDescendants = true,
		Parent = W.homePage,
	})
	rounded(W.liveCard, 8)
	stroked(W.liveCard, COLORS.Edge, 1)
	makeGradient(W.liveCard, Color3.fromRGB(35, 39, 52), Color3.fromRGB(13, 15, 21), 90)
	addSheen(W.liveCard, 2, 8)
	makeInstance("Frame", {
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.86,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(1, 0),
		Size = UDim2.new(1, -2, 0, 1),
		ZIndex = 3,
		Parent = W.liveCard,
	})
	do
		local liveRing = makeInstance("Frame", {
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(13, 50),
			Size = UDim2.fromOffset(13, 13),
			ZIndex = 3,
			Parent = W.liveCard,
		})
		rounded(liveRing, 7)
		W.liveRingStroke = stroked(liveRing, COLORS.AccentDeep, 1)
		W.liveRingStroke.Transparency = 0.45
	end
	makeLabel({
		Text = "02",
		Font = FONT_HEAD,
		TextSize = 12,
		TextColor3 = COLORS.AccentSoft,
		Position = UDim2.fromOffset(14, 13),
		Size = UDim2.fromOffset(20, 16),
		ZIndex = 3,
		Parent = W.liveCard,
	})
	makeLabel({
		Text = "LIVE STATUS",
		Font = FONT_HEAD,
		TextSize = 16,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(38, 10),
		Size = UDim2.fromOffset(170, 20),
		ZIndex = 3,
		Parent = W.liveCard,
	})
	makeInstance("Frame", {
		BackgroundColor3 = COLORS.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(14, 38),
		Size = UDim2.fromOffset(204, 1),
		ZIndex = 2,
		Parent = W.liveCard,
	})
	W.liveDot = makeInstance("Frame", {
		BackgroundColor3 = COLORS.Dim,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 53),
		Size = UDim2.fromOffset(7, 7),
		ZIndex = 4,
		Parent = W.liveCard,
	})
	rounded(W.liveDot, 4)
	W.liveStatusLabel = makeLabel({
		Text = "Ready",
		Font = FONT_HEAD,
		TextSize = 19,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(30, 44),
		Size = UDim2.fromOffset(188, 24),
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 3,
		Parent = W.liveCard,
	})
	makeLabel({
		Text = "CHAIN",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(16, 78),
		Size = UDim2.fromOffset(120, 11),
		ZIndex = 3,
		Parent = W.liveCard,
	})
	W.homeHudEcho = makeLabel({
		Text = "chain idle",
		Font = FONT_BOLD,
		TextSize = 9,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(16, 92),
		Size = UDim2.fromOffset(200, 12),
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 3,
		Parent = W.liveCard,
	})

	W.mainPage = makePage("main")
	pageHeader(W.mainPage, "02", "MAIN SCRIPT", "CONTROLS")
	makeLabel({
		Text = "STATUS",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(440, 13),
		Size = UDim2.fromOffset(224, 11),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
		Parent = W.mainPage,
	})
	W.mainLinkLabel = makeLabel({
		Text = "OFFLINE",
		Font = FONT_HEAD,
		TextSize = 22,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(440, 25),
		Size = UDim2.fromOffset(224, 28),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
		Parent = W.mainPage,
	})

	W.masterCard = makePanel(W.mainPage, 24, 82, 640, 150, true, 9)
	do
		local masterRail = makeInstance("Frame", {
			BackgroundColor3 = COLORS.Accent,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(3, 150),
			ZIndex = 2,
			Parent = W.masterCard,
		})
		makeGradient(masterRail, COLORS.AccentHover, COLORS.AccentDeep, 90)
	end
	W.masterIcon = makeInstance("Frame", {
		BackgroundColor3 = COLORS.Accent,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(18, 22),
		Size = UDim2.fromOffset(48, 48),
		ZIndex = 4,
		Parent = W.masterCard,
	})
	rounded(W.masterIcon, 8)
	stroked(W.masterIcon, COLORS.AccentHover, 1)
	makeLabel({
		Text = "BF",
		Font = FONT_HEAD,
		TextSize = 20,
		TextColor3 = COLORS.Text,
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 5,
		Parent = W.masterIcon,
	})
	makeLabel({
		Text = "AUTO BLACK FLASH",
		Font = FONT_HEAD,
		TextSize = 23,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(82, 10),
		Size = UDim2.fromOffset(340, 30),
		ZIndex = 4,
		Parent = W.masterCard,
	})
	makeLabel({
		Text = "Blocks the friend's M1, then fires the counter.",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(82, 42),
		Size = UDim2.fromOffset(360, 13),
		ZIndex = 4,
		Parent = W.masterCard,
	})
	makeLabel({
		Text = "Starts OFF each session. Switch or keybind to arm.",
		Font = FONT_BODY,
		TextSize = 9,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(82, 58),
		Size = UDim2.fromOffset(360, 12),
		ZIndex = 4,
		Parent = W.masterCard,
	})
	W.autoStateLabel = makeLabel({
		Text = "OFF",
		Font = FONT_HEAD,
		TextSize = 22,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(462, 26),
		Size = UDim2.fromOffset(58, 26),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 4,
		Parent = W.masterCard,
	})
	W.autoSwitch = makeButton({
		Text = "",
		BackgroundColor3 = COLORS.SurfaceHi,
		Position = UDim2.fromOffset(548, 24),
		Size = UDim2.fromOffset(68, 32),
		ZIndex = 5,
		Parent = W.masterCard,
	})
	rounded(W.autoSwitch, 16)
	W.autoSwitchStroke = stroked(W.autoSwitch, COLORS.Stroke, 1)
	attachPress(W.autoSwitch)
	W.autoKnob = makeInstance("Frame", {
		BackgroundColor3 = COLORS.Muted,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(3, 3),
		Size = UDim2.fromOffset(26, 26),
		ZIndex = 6,
		Parent = W.autoSwitch,
	})
	rounded(W.autoKnob, 13)
	makeGradient(W.autoKnob, Color3.fromRGB(255, 255, 255), Color3.fromRGB(206, 208, 216), 90)
	W.autoSwitch.MouseEnter:Connect(function()
		if W.autoSwitch:GetAttribute("On") == true then
			playTween(W.autoSwitch, 0.14, {BackgroundColor3 = COLORS.AccentHover})
			playTween(W.autoSwitchStroke, 0.14, {Color = COLORS.Text})
		else
			playTween(W.autoSwitch, 0.14, {BackgroundColor3 = COLORS.SurfaceTop})
			playTween(W.autoSwitchStroke, 0.14, {Color = COLORS.Muted})
		end
	end)
	W.autoSwitch.MouseLeave:Connect(function()
		if W.autoSwitch:GetAttribute("On") == true then
			playTween(W.autoSwitch, 0.18, {BackgroundColor3 = COLORS.Accent})
			playTween(W.autoSwitchStroke, 0.18, {Color = COLORS.AccentHover})
		else
			playTween(W.autoSwitch, 0.18, {BackgroundColor3 = COLORS.SurfaceHi})
			playTween(W.autoSwitchStroke, 0.18, {Color = COLORS.Stroke})
		end
	end)
	W.autoSwitch.MouseButton1Click:Connect(function()
		setAutoEnabled(not autoEnabled)
	end)
	makeInstance("Frame", {
		BackgroundColor3 = COLORS.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 88),
		Size = UDim2.fromOffset(608, 1),
		ZIndex = 2,
		Parent = W.masterCard,
	})
	makeLabel({
		Text = "TOGGLE KEY",
		Font = FONT_BOLD,
		TextSize = 9,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(18, 100),
		Size = UDim2.fromOffset(120, 12),
		ZIndex = 3,
		Parent = W.masterCard,
	})
	makeLabel({
		Text = "Click the keycap, then press a key.",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(18, 113),
		Size = UDim2.fromOffset(280, 13),
		ZIndex = 3,
		Parent = W.masterCard,
	})
	W.keycapButton, W.keycapStroke, W.keycapLabel = makeKeycap(W.masterCard, 516, 96, 108, 40, 16)

	W.autoBlockCard = makePanel(W.mainPage, 24, 244, 640, 150, false, 8)
	W.autoBlockIcon = makeInstance("Frame", {
		BackgroundColor3 = COLORS.AccentTint,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(18, 22),
		Size = UDim2.fromOffset(48, 48),
		ZIndex = 4,
		Parent = W.autoBlockCard,
	})
	rounded(W.autoBlockIcon, 8)
	stroked(W.autoBlockIcon, COLORS.AccentDeep, 1)
	makeGradient(W.autoBlockIcon, Color3.fromRGB(58, 18, 26), COLORS.BaseDeep, 90)
	makeLabel({
		Text = "AB",
		Font = FONT_HEAD,
		TextSize = 20,
		TextColor3 = COLORS.AccentSoft,
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 5,
		Parent = W.autoBlockIcon,
	})
	W.autoBlockButton = makeButton({
		Text = "AUTO BLOCK",
		Font = FONT_HEAD,
		TextSize = 23,
		TextColor3 = COLORS.Text,
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(82, 10),
		Size = UDim2.fromOffset(300, 30),
		ZIndex = 5,
		Parent = W.autoBlockCard,
	})
	attachPress(W.autoBlockButton)
	W.autoBlockButton.MouseEnter:Connect(function()
		playTween(W.autoBlockButton, 0.14, {TextColor3 = COLORS.AccentSoft})
	end)
	W.autoBlockButton.MouseLeave:Connect(function()
		playTween(W.autoBlockButton, 0.18, {TextColor3 = COLORS.Text})
	end)
	W.autoBlockButton.MouseButton1Click:Connect(function()
		setAutoBlockEnabled(not autoBlockEnabled)
	end)
	makeLabel({
		Text = "Tracks threats from any side and holds guard.",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(82, 42),
		Size = UDim2.fromOffset(370, 13),
		ZIndex = 4,
		Parent = W.autoBlockCard,
	})
	makeLabel({
		Text = "Smooth turn, no aimlock. Yields to chain camera.",
		Font = FONT_BODY,
		TextSize = 9,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(82, 58),
		Size = UDim2.fromOffset(370, 12),
		ZIndex = 4,
		Parent = W.autoBlockCard,
	})
	W.autoBlockStateLabel = makeLabel({
		Text = "OFF",
		Font = FONT_HEAD,
		TextSize = 22,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(462, 26),
		Size = UDim2.fromOffset(58, 26),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 4,
		Parent = W.autoBlockCard,
	})
	W.autoBlockSwitch = makeButton({
		Text = "",
		BackgroundColor3 = COLORS.SurfaceHi,
		Position = UDim2.fromOffset(548, 24),
		Size = UDim2.fromOffset(68, 32),
		ZIndex = 5,
		Parent = W.autoBlockCard,
	})
	rounded(W.autoBlockSwitch, 16)
	W.autoBlockSwitchStroke = stroked(W.autoBlockSwitch, COLORS.Stroke, 1)
	attachPress(W.autoBlockSwitch)
	W.autoBlockKnob = makeInstance("Frame", {
		BackgroundColor3 = COLORS.Muted,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(3, 3),
		Size = UDim2.fromOffset(26, 26),
		ZIndex = 6,
		Parent = W.autoBlockSwitch,
	})
	rounded(W.autoBlockKnob, 13)
	makeGradient(W.autoBlockKnob, Color3.fromRGB(255, 255, 255), Color3.fromRGB(206, 208, 216), 90)
	W.autoBlockSwitch.MouseEnter:Connect(function()
		if W.autoBlockSwitch:GetAttribute("On") == true then
			playTween(W.autoBlockSwitch, 0.14, {BackgroundColor3 = COLORS.AccentHover})
			playTween(W.autoBlockSwitchStroke, 0.14, {Color = COLORS.Text})
		else
			playTween(W.autoBlockSwitch, 0.14, {BackgroundColor3 = COLORS.SurfaceTop})
			playTween(W.autoBlockSwitchStroke, 0.14, {Color = COLORS.Muted})
		end
	end)
	W.autoBlockSwitch.MouseLeave:Connect(function()
		if W.autoBlockSwitch:GetAttribute("On") == true then
			playTween(W.autoBlockSwitch, 0.18, {BackgroundColor3 = COLORS.Accent})
			playTween(W.autoBlockSwitchStroke, 0.18, {Color = COLORS.AccentHover})
		else
			playTween(W.autoBlockSwitch, 0.18, {BackgroundColor3 = COLORS.SurfaceHi})
			playTween(W.autoBlockSwitchStroke, 0.18, {Color = COLORS.Stroke})
		end
	end)
	W.autoBlockSwitch.MouseButton1Click:Connect(function()
		setAutoBlockEnabled(not autoBlockEnabled)
	end)
	makeInstance("Frame", {
		BackgroundColor3 = COLORS.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 88),
		Size = UDim2.fromOffset(608, 1),
		ZIndex = 2,
		Parent = W.autoBlockCard,
	})
	makeLabel({
		Text = "TRIGGER KEY",
		Font = FONT_BOLD,
		TextSize = 9,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(18, 100),
		Size = UDim2.fromOffset(120, 12),
		ZIndex = 3,
		Parent = W.autoBlockCard,
	})
	makeLabel({
		Text = "Toggle guard. Key or mouse button 2 / 3.",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(18, 113),
		Size = UDim2.fromOffset(320, 13),
		ZIndex = 3,
		Parent = W.autoBlockCard,
	})
	W.autoBlockKeyButton, W.autoBlockKeyStroke, W.autoBlockKeyLabel = makeKeycap(W.autoBlockCard, 516, 96, 108, 40, 16)
	W.autoBlockKeyButton.MouseEnter:Connect(function()
		if not (keybindChanging and keybindTarget == "autoblock") and W.autoBlockKeyButton:GetAttribute("Active") ~= true then
			playTween(W.autoBlockKeyButton, 0.16, {BackgroundColor3 = COLORS.RaisedHover})
			playTween(W.autoBlockKeyStroke, 0.16, {Color = COLORS.AccentSoft})
		end
	end)
	W.autoBlockKeyButton.MouseLeave:Connect(function()
		if not (keybindChanging and keybindTarget == "autoblock") and W.autoBlockKeyButton:GetAttribute("Active") ~= true then
			playTween(W.autoBlockKeyButton, 0.18, {BackgroundColor3 = COLORS.Raised})
			playTween(W.autoBlockKeyStroke, 0.18, {Color = COLORS.Stroke})
		end
	end)
	W.autoBlockKeyButton.MouseButton1Click:Connect(function()
		if keybindChanging and keybindTarget == "autoblock" then
			keybindChanging = false
			keybindTarget = nil
		else
			keybindChanging = true
			keybindTarget = "autoblock"
		end
		W.refreshers.keycap()
	end)

	W.displayCard = makePanel(W.mainPage, 24, 406, 640, 124, false, 8)
	makeLabel({
		Text = "03",
		Font = FONT_HEAD,
		TextSize = 12,
		TextColor3 = COLORS.AccentSoft,
		Position = UDim2.fromOffset(16, 12),
		Size = UDim2.fromOffset(20, 16),
		ZIndex = 3,
		Parent = W.displayCard,
	})
	makeLabel({
		Text = "DISPLAY",
		Font = FONT_HEAD,
		TextSize = 17,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(38, 9),
		Size = UDim2.fromOffset(220, 22),
		ZIndex = 3,
		Parent = W.displayCard,
	})
	makeLabel({
		Text = "HUD",
		Font = FONT_BOLD,
		TextSize = 9,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(430, 15),
		Size = UDim2.fromOffset(92, 12),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
		Parent = W.displayCard,
	})
	W.hudStateLabel = makeLabel({
		Text = "OFF",
		Font = FONT_BOLD,
		TextSize = 9,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(538, 15),
		Size = UDim2.fromOffset(32, 12),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
		Parent = W.displayCard,
	})
	W.hudSwitch = makeButton({
		Text = "",
		BackgroundColor3 = COLORS.SurfaceHi,
		Position = UDim2.fromOffset(576, 11),
		Size = UDim2.fromOffset(48, 24),
		ZIndex = 4,
		Parent = W.displayCard,
	})
	rounded(W.hudSwitch, 12)
	W.hudSwitchStroke = stroked(W.hudSwitch, COLORS.Stroke, 1)
	attachPress(W.hudSwitch)
	W.hudKnob = makeInstance("Frame", {
		BackgroundColor3 = COLORS.Muted,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(3, 3),
		Size = UDim2.fromOffset(18, 18),
		ZIndex = 5,
		Parent = W.hudSwitch,
	})
	rounded(W.hudKnob, 9)
	makeGradient(W.hudKnob, Color3.fromRGB(255, 255, 255), Color3.fromRGB(206, 208, 216), 90)
	W.hudSwitch.MouseEnter:Connect(function()
		if W.hudSwitch:GetAttribute("On") == true then
			playTween(W.hudSwitch, 0.14, {BackgroundColor3 = COLORS.AccentHover})
			playTween(W.hudSwitchStroke, 0.14, {Color = COLORS.Text})
		else
			playTween(W.hudSwitch, 0.14, {BackgroundColor3 = COLORS.SurfaceTop})
			playTween(W.hudSwitchStroke, 0.14, {Color = COLORS.Muted})
		end
	end)
	W.hudSwitch.MouseLeave:Connect(function()
		if W.hudSwitch:GetAttribute("On") == true then
			playTween(W.hudSwitch, 0.18, {BackgroundColor3 = COLORS.Accent})
			playTween(W.hudSwitchStroke, 0.18, {Color = COLORS.AccentHover})
		else
			playTween(W.hudSwitch, 0.18, {BackgroundColor3 = COLORS.SurfaceHi})
			playTween(W.hudSwitchStroke, 0.18, {Color = COLORS.Stroke})
		end
	end)
	W.hudSwitch.MouseButton1Click:Connect(function()
		W.setHudEnabled(not W.hudEnabled)
	end)
	makeInstance("Frame", {
		BackgroundColor3 = COLORS.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 38),
		Size = UDim2.fromOffset(608, 1),
		ZIndex = 2,
		Parent = W.displayCard,
	})
	for optionIndex, value in ipairs({"Silent", "Camera"}) do
		local tileX = optionIndex == 1 and 16 or 328
		local optionButton = makeButton({
			Text = "",
			BackgroundColor3 = COLORS.SurfaceHi,
			Position = UDim2.fromOffset(tileX, 52),
			Size = UDim2.fromOffset(296, 56),
			ZIndex = 4,
			Parent = W.displayCard,
		})
		rounded(optionButton, 6)
		local optionGradient = makeGradient(optionButton, Color3.fromRGB(30, 34, 44), Color3.fromRGB(12, 14, 19), 90)
		addSheen(optionButton, 3, 6)
		local optionStroke = stroked(optionButton, COLORS.Stroke, 1)
		makeInstance("Frame", {
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0.86,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(1, 0),
			Size = UDim2.new(1, -2, 0, 1),
			ZIndex = 5,
			Parent = optionButton,
		})
		attachPress(optionButton)
		local optionDot = makeInstance("Frame", {
			BackgroundColor3 = COLORS.Dim,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(14, 20),
			Size = UDim2.fromOffset(7, 7),
			ZIndex = 5,
			Parent = optionButton,
		})
		rounded(optionDot, 4)
		local optionLabel = makeLabel({
			Text = value,
			Font = FONT_HEAD,
			TextSize = 16,
			TextColor3 = COLORS.Muted,
			Position = UDim2.fromOffset(30, 9),
			Size = UDim2.fromOffset(200, 21),
			ZIndex = 5,
			Parent = optionButton,
		})
		local optionSub = makeLabel({
			Text = value == "Silent" and "camera stays put" or "turns toward target",
			Font = FONT_BODY,
			TextSize = 9,
			TextColor3 = COLORS.Dim,
			Position = UDim2.fromOffset(30, 32),
			Size = UDim2.fromOffset(240, 12),
			ZIndex = 5,
			Parent = optionButton,
		})
		W.modeButtons[value] = {button = optionButton, stroke = optionStroke, dot = optionDot, label = optionLabel, sub = optionSub, gradient = optionGradient}
		optionButton.MouseEnter:Connect(function()
			if optionButton:GetAttribute("Active") ~= true then
				optionGradient.Color = ColorSequence.new(Color3.fromRGB(38, 42, 54), Color3.fromRGB(16, 18, 25))
				playTween(optionStroke, 0.16, {Color = COLORS.Muted})
				playTween(optionLabel, 0.16, {TextColor3 = COLORS.Text})
			end
		end)
		optionButton.MouseLeave:Connect(function()
			if optionButton:GetAttribute("Active") ~= true then
				optionGradient.Color = ColorSequence.new(Color3.fromRGB(30, 34, 44), Color3.fromRGB(12, 14, 19))
				playTween(optionStroke, 0.18, {Color = COLORS.Stroke})
				playTween(optionLabel, 0.18, {TextColor3 = COLORS.Muted})
			end
		end)
		optionButton.MouseButton1Click:Connect(function()
			setMode(value)
		end)
	end


	W.keycapButton.MouseEnter:Connect(function()
		if not (keybindChanging and keybindTarget == "toggle") and W.keycapButton:GetAttribute("Active") ~= true then
			playTween(W.keycapButton, 0.16, {BackgroundColor3 = COLORS.RaisedHover})
			playTween(W.keycapStroke, 0.16, {Color = COLORS.AccentSoft})
		end
	end)
	W.keycapButton.MouseLeave:Connect(function()
		if not (keybindChanging and keybindTarget == "toggle") and W.keycapButton:GetAttribute("Active") ~= true then
			playTween(W.keycapButton, 0.18, {BackgroundColor3 = COLORS.Raised})
			playTween(W.keycapStroke, 0.18, {Color = COLORS.Stroke})
		end
	end)
	W.keycapButton.MouseButton1Click:Connect(function()
		if keybindChanging and keybindTarget == "toggle" then
			keybindChanging = false
			keybindTarget = nil
		else
			keybindChanging = true
			keybindTarget = "toggle"
		end
		W.refreshers.keycap()
	end)

	W.extraPage = makePage("extra")
	pageHeader(W.extraPage, "03", "EXTRA", "TOOLS AND WATCHERS")
	do
		local headCard = makePanel(W.extraPage, 24, 82, 640, 150, true, 9)
		W.extraHero = headCard
		local headRail = makeInstance("Frame", {
			BackgroundColor3 = COLORS.Accent,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(3, 150),
			ZIndex = 2,
			Parent = headCard,
		})
		makeGradient(headRail, COLORS.AccentHover, COLORS.AccentDeep, 90)
		local headIcon = makeInstance("Frame", {
			BackgroundColor3 = COLORS.Accent,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(18, 22),
			Size = UDim2.fromOffset(48, 48),
			ZIndex = 4,
			Parent = headCard,
		})
		rounded(headIcon, 8)
		stroked(headIcon, COLORS.AccentHover, 1)
		makeLabel({
			Text = "AH",
			Font = FONT_HEAD,
			TextSize = 20,
			TextColor3 = COLORS.Text,
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			ZIndex = 5,
			Parent = headIcon,
		})
		makeLabel({
			Text = "ANTI HEADLESS",
			Font = FONT_HEAD,
			TextSize = 23,
			TextColor3 = COLORS.Text,
			Position = UDim2.fromOffset(82, 10),
			Size = UDim2.fromOffset(340, 30),
			ZIndex = 4,
			Parent = headCard,
		})
		makeLabel({
			Text = "Restores heads, nametags and health bars for Headless users.",
			Font = FONT_BODY,
			TextSize = 10,
			TextColor3 = COLORS.Muted,
			Position = UDim2.fromOffset(82, 42),
			Size = UDim2.fromOffset(380, 13),
			ZIndex = 4,
			Parent = headCard,
		})
		makeLabel({
			Text = "Head mesh, overhead name and health bar always restore together.",
			Font = FONT_BODY,
			TextSize = 9,
			TextColor3 = COLORS.Dim,
			Position = UDim2.fromOffset(82, 58),
			Size = UDim2.fromOffset(380, 12),
			ZIndex = 4,
			Parent = headCard,
		})
		W.extraStateLabel = makeLabel({
			Text = "ON",
			Font = FONT_HEAD,
			TextSize = 22,
			TextColor3 = COLORS.AccentSoft,
			Position = UDim2.fromOffset(462, 26),
			Size = UDim2.fromOffset(58, 26),
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 4,
			Parent = headCard,
		})
		W.extraSwitch = makeButton({
			Text = "",
			BackgroundColor3 = COLORS.Accent,
			Position = UDim2.fromOffset(548, 24),
			Size = UDim2.fromOffset(68, 32),
			ZIndex = 5,
			Parent = headCard,
		})
		rounded(W.extraSwitch, 16)
		W.extraSwitchStroke = stroked(W.extraSwitch, COLORS.AccentHover, 1)
		attachPress(W.extraSwitch)
		W.extraKnob = makeInstance("Frame", {
			BackgroundColor3 = COLORS.Text,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(39, 3),
			Size = UDim2.fromOffset(26, 26),
			ZIndex = 6,
			Parent = W.extraSwitch,
		})
		rounded(W.extraKnob, 13)
		makeGradient(W.extraKnob, Color3.fromRGB(255, 255, 255), Color3.fromRGB(206, 208, 216), 90)
		W.extraSwitch:SetAttribute("On", true)
		W.extraSwitch.MouseEnter:Connect(function()
			if W.extraSwitch:GetAttribute("On") ~= false then
				playTween(W.extraSwitch, 0.14, {BackgroundColor3 = COLORS.AccentHover})
				playTween(W.extraSwitchStroke, 0.14, {Color = COLORS.Text})
			else
				playTween(W.extraSwitch, 0.14, {BackgroundColor3 = COLORS.SurfaceTop})
				playTween(W.extraSwitchStroke, 0.14, {Color = COLORS.Muted})
			end
		end)
		W.extraSwitch.MouseLeave:Connect(function()
			if W.extraSwitch:GetAttribute("On") ~= false then
				playTween(W.extraSwitch, 0.18, {BackgroundColor3 = COLORS.Accent})
				playTween(W.extraSwitchStroke, 0.18, {Color = COLORS.AccentHover})
			else
				playTween(W.extraSwitch, 0.18, {BackgroundColor3 = COLORS.SurfaceHi})
				playTween(W.extraSwitchStroke, 0.18, {Color = COLORS.Stroke})
			end
		end)
		W.extraSwitch.MouseButton1Click:Connect(function()
			pcall(function()
				EXTRA.setEnabled(not EXTRA.enabled)
			end)
		end)
		makeInstance("Frame", {
			BackgroundColor3 = COLORS.StrokeSoft,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(16, 88),
			Size = UDim2.fromOffset(608, 1),
			ZIndex = 2,
			Parent = headCard,
		})
		local headChips = {
			{label = "HEAD MESH", x = 16, width = 96},
			{label = "OVERHEAD NAME", x = 118, width = 124},
			{label = "HEALTH BAR", x = 248, width = 102},
		}
		for _, info in ipairs(headChips) do
			local chip = makeInstance("Frame", {
				BackgroundColor3 = COLORS.AccentTint,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(info.x, 100),
				Size = UDim2.fromOffset(info.width, 22),
				ZIndex = 4,
				Parent = headCard,
			})
			rounded(chip, 5)
			stroked(chip, COLORS.AccentDeep, 1)
			local dot = makeInstance("Frame", {
				BackgroundColor3 = COLORS.Accent,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(9, 8),
				Size = UDim2.fromOffset(6, 6),
				ZIndex = 5,
				Parent = chip,
			})
			rounded(dot, 3)
			makeLabel({
				Text = info.label,
				Font = FONT_BOLD,
				TextSize = 8,
				TextColor3 = COLORS.AccentSoft,
				Position = UDim2.fromOffset(21, 5),
				Size = UDim2.fromOffset(info.width - 26, 12),
				ZIndex = 5,
				Parent = chip,
			})
		end
		makeLabel({
			Text = "All three restores are always active while this switch is on.",
			Font = FONT_BODY,
			TextSize = 9,
			TextColor3 = COLORS.Dim,
			Position = UDim2.fromOffset(16, 130),
			Size = UDim2.fromOffset(470, 12),
			ZIndex = 4,
			Parent = headCard,
		})

		local invisCard = makePanel(W.extraPage, 24, 244, 640, 150, true, 9)
		W.invisHero = invisCard
		local invisRail = makeInstance("Frame", {
			BackgroundColor3 = COLORS.Accent,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(3, 150),
			ZIndex = 2,
			Parent = invisCard,
		})
		makeGradient(invisRail, COLORS.AccentHover, COLORS.AccentDeep, 90)
		local invisIcon = makeInstance("Frame", {
			BackgroundColor3 = COLORS.Accent,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(18, 22),
			Size = UDim2.fromOffset(48, 48),
			ZIndex = 4,
			Parent = invisCard,
		})
		rounded(invisIcon, 8)
		stroked(invisIcon, COLORS.AccentHover, 1)
		makeLabel({
			Text = "IV",
			Font = FONT_HEAD,
			TextSize = 20,
			TextColor3 = COLORS.Text,
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			ZIndex = 5,
			Parent = invisIcon,
		})
		makeLabel({
			Text = "ANTI INVISIBILITY",
			Font = FONT_HEAD,
			TextSize = 23,
			TextColor3 = COLORS.Text,
			Position = UDim2.fromOffset(82, 10),
			Size = UDim2.fromOffset(380, 30),
			ZIndex = 4,
			Parent = invisCard,
		})
		makeLabel({
			Text = "Reveals players hidden by game bugs or invisibility tricks.",
			Font = FONT_BODY,
			TextSize = 10,
			TextColor3 = COLORS.Muted,
			Position = UDim2.fromOffset(82, 42),
			Size = UDim2.fromOffset(380, 13),
			ZIndex = 4,
			Parent = invisCard,
		})
		makeLabel({
			Text = "Full avatar, nametag, health bar, outline and edge tracker.",
			Font = FONT_BODY,
			TextSize = 9,
			TextColor3 = COLORS.Dim,
			Position = UDim2.fromOffset(82, 58),
			Size = UDim2.fromOffset(380, 12),
			ZIndex = 4,
			Parent = invisCard,
		})
		W.invisStateLabel = makeLabel({
			Text = "ON",
			Font = FONT_HEAD,
			TextSize = 22,
			TextColor3 = COLORS.AccentSoft,
			Position = UDim2.fromOffset(462, 26),
			Size = UDim2.fromOffset(58, 26),
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 4,
			Parent = invisCard,
		})
		W.invisSwitch = makeButton({
			Text = "",
			BackgroundColor3 = COLORS.Accent,
			Position = UDim2.fromOffset(548, 24),
			Size = UDim2.fromOffset(68, 32),
			ZIndex = 5,
			Parent = invisCard,
		})
		rounded(W.invisSwitch, 16)
		W.invisSwitchStroke = stroked(W.invisSwitch, COLORS.AccentHover, 1)
		attachPress(W.invisSwitch)
		W.invisKnob = makeInstance("Frame", {
			BackgroundColor3 = COLORS.Text,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(39, 3),
			Size = UDim2.fromOffset(26, 26),
			ZIndex = 6,
			Parent = W.invisSwitch,
		})
		rounded(W.invisKnob, 13)
		makeGradient(W.invisKnob, Color3.fromRGB(255, 255, 255), Color3.fromRGB(206, 208, 216), 90)
		W.invisSwitch:SetAttribute("On", true)
		W.invisSwitch.MouseEnter:Connect(function()
			if W.invisSwitch:GetAttribute("On") ~= false then
				playTween(W.invisSwitch, 0.14, {BackgroundColor3 = COLORS.AccentHover})
				playTween(W.invisSwitchStroke, 0.14, {Color = COLORS.Text})
			else
				playTween(W.invisSwitch, 0.14, {BackgroundColor3 = COLORS.SurfaceTop})
				playTween(W.invisSwitchStroke, 0.14, {Color = COLORS.Muted})
			end
		end)
		W.invisSwitch.MouseLeave:Connect(function()
			if W.invisSwitch:GetAttribute("On") ~= false then
				playTween(W.invisSwitch, 0.18, {BackgroundColor3 = COLORS.Accent})
				playTween(W.invisSwitchStroke, 0.18, {Color = COLORS.AccentHover})
			else
				playTween(W.invisSwitch, 0.18, {BackgroundColor3 = COLORS.SurfaceHi})
				playTween(W.invisSwitchStroke, 0.18, {Color = COLORS.Stroke})
			end
		end)
		W.invisSwitch.MouseButton1Click:Connect(function()
			pcall(function()
				EXTRA.setInvisEnabled(not EXTRA.invisEnabled)
			end)
		end)
		makeInstance("Frame", {
			BackgroundColor3 = COLORS.StrokeSoft,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(16, 88),
			Size = UDim2.fromOffset(608, 1),
			ZIndex = 2,
			Parent = invisCard,
		})
		makeLabel({
			Text = "Forces body parts visible and outlines the model through walls.",
			Font = FONT_BODY,
			TextSize = 9,
			TextColor3 = COLORS.Dim,
			Position = UDim2.fromOffset(16, 100),
			Size = UDim2.fromOffset(560, 12),
			ZIndex = 4,
			Parent = invisCard,
		})
		makeLabel({
			Text = "Screen-edge tracker points to hidden, buried or phased players.",
			Font = FONT_BODY,
			TextSize = 9,
			TextColor3 = COLORS.Dim,
			Position = UDim2.fromOffset(16, 116),
			Size = UDim2.fromOffset(560, 12),
			ZIndex = 4,
			Parent = invisCard,
		})
		makeLabel({
			Text = "Local view only. No movement or game state is changed.",
			Font = FONT_BODY,
			TextSize = 9,
			TextColor3 = COLORS.Dim,
			Position = UDim2.fromOffset(16, 132),
			Size = UDim2.fromOffset(560, 12),
			ZIndex = 4,
			Parent = invisCard,
		})
		local guardCard = makePanel(W.extraPage, 24, 406, 640, 132, true, 9)
		W.guardHero = guardCard
		local guardRail = makeInstance("Frame", {
			BackgroundColor3 = COLORS.Accent,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(3, 132),
			ZIndex = 2,
			Parent = guardCard,
		})
		makeGradient(guardRail, COLORS.AccentHover, COLORS.AccentDeep, 90)
		local guardIcon = makeInstance("Frame", {
			BackgroundColor3 = COLORS.Accent,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(18, 16),
			Size = UDim2.fromOffset(44, 44),
			ZIndex = 4,
			Parent = guardCard,
		})
		rounded(guardIcon, 8)
		stroked(guardIcon, COLORS.AccentHover, 1)
		makeLabel({
			Text = "AG",
			Font = FONT_HEAD,
			TextSize = 18,
			TextColor3 = COLORS.Text,
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			ZIndex = 5,
			Parent = guardIcon,
		})
		makeLabel({
			Text = "ATTACH GUARD",
			Font = FONT_HEAD,
			TextSize = 21,
			TextColor3 = COLORS.Text,
			Position = UDim2.fromOffset(82, 6),
			Size = UDim2.fromOffset(380, 26),
			ZIndex = 4,
			Parent = guardCard,
		})
		makeLabel({
			Text = "Predictive guard against 0-ping attach, fling and forced states.",
			Font = FONT_BODY,
			TextSize = 9,
			TextColor3 = COLORS.Muted,
			Position = UDim2.fromOffset(82, 32),
			Size = UDim2.fromOffset(380, 12),
			ZIndex = 4,
			Parent = guardCard,
		})
		makeLabel({
			Text = "Swing read, joint cut, ownership reclaim and kill deny.",
			Font = FONT_BODY,
			TextSize = 9,
			TextColor3 = COLORS.Dim,
			Position = UDim2.fromOffset(82, 46),
			Size = UDim2.fromOffset(380, 12),
			ZIndex = 4,
			Parent = guardCard,
		})
		W.guardStateLabel = makeLabel({
			Text = "ON",
			Font = FONT_HEAD,
			TextSize = 22,
			TextColor3 = COLORS.AccentSoft,
			Position = UDim2.fromOffset(462, 22),
			Size = UDim2.fromOffset(58, 26),
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 4,
			Parent = guardCard,
		})
		W.guardSwitch = makeButton({
			Text = "",
			BackgroundColor3 = COLORS.Accent,
			Position = UDim2.fromOffset(548, 20),
			Size = UDim2.fromOffset(68, 32),
			ZIndex = 5,
			Parent = guardCard,
		})
		rounded(W.guardSwitch, 16)
		W.guardSwitchStroke = stroked(W.guardSwitch, COLORS.AccentHover, 1)
		attachPress(W.guardSwitch)
		W.guardKnob = makeInstance("Frame", {
			BackgroundColor3 = COLORS.Text,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(39, 3),
			Size = UDim2.fromOffset(26, 26),
			ZIndex = 6,
			Parent = W.guardSwitch,
		})
		rounded(W.guardKnob, 13)
		makeGradient(W.guardKnob, Color3.fromRGB(255, 255, 255), Color3.fromRGB(206, 208, 216), 90)
		W.guardSwitch:SetAttribute("On", true)
		W.guardSwitch.MouseEnter:Connect(function()
			if W.guardSwitch:GetAttribute("On") ~= false then
				playTween(W.guardSwitch, 0.14, {BackgroundColor3 = COLORS.AccentHover})
				playTween(W.guardSwitchStroke, 0.14, {Color = COLORS.Text})
			else
				playTween(W.guardSwitch, 0.14, {BackgroundColor3 = COLORS.SurfaceTop})
				playTween(W.guardSwitchStroke, 0.14, {Color = COLORS.Muted})
			end
		end)
		W.guardSwitch.MouseLeave:Connect(function()
			if W.guardSwitch:GetAttribute("On") ~= false then
				playTween(W.guardSwitch, 0.18, {BackgroundColor3 = COLORS.Accent})
				playTween(W.guardSwitchStroke, 0.18, {Color = COLORS.AccentHover})
			else
				playTween(W.guardSwitch, 0.18, {BackgroundColor3 = COLORS.SurfaceHi})
				playTween(W.guardSwitchStroke, 0.18, {Color = COLORS.Stroke})
			end
		end)
		W.guardSwitch.MouseButton1Click:Connect(function()
			pcall(function()
				EXTRA.setGuardEnabled(not EXTRA.guardEnabled)
			end)
		end)
		makeInstance("Frame", {
			BackgroundColor3 = COLORS.StrokeSoft,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(16, 66),
			Size = UDim2.fromOffset(608, 1),
			ZIndex = 2,
			Parent = guardCard,
		})
		makeLabel({
			Text = "Enemy swings and tool equips arm the deny before damage lands.",
			Font = FONT_BODY,
			TextSize = 9,
			TextColor3 = COLORS.Dim,
			Position = UDim2.fromOffset(16, 76),
			Size = UDim2.fromOffset(580, 12),
			ZIndex = 4,
			Parent = guardCard,
		})
		makeLabel({
			Text = "Foreign joints, movers and tools get cut on the spot.",
			Font = FONT_BODY,
			TextSize = 9,
			TextColor3 = COLORS.Dim,
			Position = UDim2.fromOffset(16, 92),
			Size = UDim2.fromOffset(580, 12),
			ZIndex = 4,
			Parent = guardCard,
		})
		makeLabel({
			Text = "Tampered speed, anchor, ragdoll and void falls get corrected.",
			Font = FONT_BODY,
			TextSize = 9,
			TextColor3 = COLORS.Dim,
			Position = UDim2.fromOffset(16, 108),
			Size = UDim2.fromOffset(580, 12),
			ZIndex = 4,
			Parent = guardCard,
		})
	end

	W.settingsPage = makePage("settings")
	pageHeader(W.settingsPage, "04", "SETTINGS", "INPUTS AND INTERFACE")
	W.buildTag = makeInstance("Frame", {
		BackgroundColor3 = COLORS.AccentTint,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(520, 24),
		Size = UDim2.fromOffset(76, 22),
		ZIndex = 3,
		Parent = W.settingsPage,
	})
	rounded(W.buildTag, 4)
	stroked(W.buildTag, COLORS.AccentDeep, 1)
	makeLabel({
		Text = "BUILD 3.5",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = COLORS.AccentSoft,
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
		Parent = W.buildTag,
	})
	W.tsbTag = makeInstance("Frame", {
		BackgroundColor3 = COLORS.SurfaceHi,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(604, 24),
		Size = UDim2.fromOffset(60, 22),
		ZIndex = 3,
		Parent = W.settingsPage,
	})
	rounded(W.tsbTag, 4)
	stroked(W.tsbTag, COLORS.Stroke, 1)
	makeLabel({
		Text = "TSB",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = COLORS.Muted,
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
		Parent = W.tsbTag,
	})

	W.guiKeyCard = makePanel(W.settingsPage, 24, 82, 640, 128, false, 8)
	makeLabel({
		Text = "01",
		Font = FONT_HEAD,
		TextSize = 12,
		TextColor3 = COLORS.AccentSoft,
		Position = UDim2.fromOffset(16, 12),
		Size = UDim2.fromOffset(20, 16),
		ZIndex = 3,
		Parent = W.guiKeyCard,
	})
	makeLabel({
		Text = "GUI VISIBILITY KEYBIND",
		Font = FONT_HEAD,
		TextSize = 17,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(38, 9),
		Size = UDim2.fromOffset(320, 22),
		ZIndex = 3,
		Parent = W.guiKeyCard,
	})
	makeInstance("Frame", {
		BackgroundColor3 = COLORS.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 36),
		Size = UDim2.fromOffset(608, 1),
		ZIndex = 2,
		Parent = W.guiKeyCard,
	})
	makeLabel({
		Text = "Click the keycap, then press a key to show or hide this menu.",
		Font = FONT_BODY,
		TextSize = 11,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(16, 50),
		Size = UDim2.fromOffset(440, 15),
		ZIndex = 3,
		Parent = W.guiKeyCard,
	})
	makeLabel({
		Text = "The bind is saved across sessions. Esc cancels capture.",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(16, 70),
		Size = UDim2.fromOffset(400, 13),
		ZIndex = 3,
		Parent = W.guiKeyCard,
	})
	W.guiEscBadge = makeInstance("Frame", {
		BackgroundColor3 = COLORS.BaseDeep,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 92),
		Size = UDim2.fromOffset(104, 22),
		ZIndex = 3,
		Parent = W.guiKeyCard,
	})
	rounded(W.guiEscBadge, 4)
	stroked(W.guiEscBadge, COLORS.StrokeSoft, 1)
	makeLabel({
		Text = "ESC = CANCEL",
		Font = FONT_BOLD,
		TextSize = 9,
		TextColor3 = COLORS.Dim,
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
		Parent = W.guiEscBadge,
	})
	W.guiKeyButton, W.guiKeyStroke, W.guiKeyLabel = makeKeycap(W.guiKeyCard, 496, 42, 118, 50, 18)
	W.guiKeyButton.MouseEnter:Connect(function()
		if not (keybindChanging and keybindTarget == "gui") then
			playTween(W.guiKeyButton, 0.16, {BackgroundColor3 = COLORS.RaisedHover})
			playTween(W.guiKeyStroke, 0.16, {Color = COLORS.AccentSoft})
		end
	end)
	W.guiKeyButton.MouseLeave:Connect(function()
		if not (keybindChanging and keybindTarget == "gui") then
			playTween(W.guiKeyButton, 0.18, {BackgroundColor3 = COLORS.Raised})
			playTween(W.guiKeyStroke, 0.18, {Color = COLORS.Stroke})
		end
	end)
	W.guiKeyButton.MouseButton1Click:Connect(function()
		if keybindChanging and keybindTarget == "gui" then
			keybindChanging = false
			keybindTarget = nil
		else
			keybindChanging = true
			keybindTarget = "gui"
		end
		W.refreshers.keycap()
	end)

	W.aboutCard = makePanel(W.settingsPage, 24, 224, 388, 146, false, 8)
	makeLabel({
		Text = "02",
		Font = FONT_HEAD,
		TextSize = 12,
		TextColor3 = COLORS.AccentSoft,
		Position = UDim2.fromOffset(16, 12),
		Size = UDim2.fromOffset(20, 16),
		ZIndex = 3,
		Parent = W.aboutCard,
	})
	makeLabel({
		Text = "ABOUT",
		Font = FONT_HEAD,
		TextSize = 17,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(38, 9),
		Size = UDim2.fromOffset(200, 22),
		ZIndex = 3,
		Parent = W.aboutCard,
	})
	makeInstance("Frame", {
		BackgroundColor3 = COLORS.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 36),
		Size = UDim2.fromOffset(356, 1),
		ZIndex = 2,
		Parent = W.aboutCard,
	})
	makeLabel({
		Text = "<font color=\"#ff4453\">SKIBIDI</font> AND <font color=\"#ff4453\">SIGMA</font>",
		RichText = true,
		Font = FONT_HEAD,
		TextSize = 23,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(16, 45),
		Size = UDim2.fromOffset(300, 30),
		ZIndex = 3,
		Parent = W.aboutCard,
	})
	makeLabel({
		Text = "Auto Black Flash for The Strongest Battlegrounds.",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(16, 80),
		Size = UDim2.fromOffset(350, 14),
		ZIndex = 3,
		Parent = W.aboutCard,
	})
	makeLabel({
		Text = "M1 block logic by Ayer (@aristooey). MIT licensed.",
		Font = FONT_BODY,
		TextSize = 9,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(16, 97),
		Size = UDim2.fromOffset(350, 13),
		ZIndex = 3,
		Parent = W.aboutCard,
	})
	W.aboutChipA = makeInstance("Frame", {
		BackgroundColor3 = COLORS.AccentTint,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 118),
		Size = UDim2.fromOffset(60, 18),
		ZIndex = 3,
		Parent = W.aboutCard,
	})
	rounded(W.aboutChipA, 3)
	stroked(W.aboutChipA, COLORS.AccentDeep, 1)
	makeLabel({
		Text = "v3.5",
		Font = FONT_BOLD,
		TextSize = 9,
		TextColor3 = COLORS.AccentSoft,
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
		Parent = W.aboutChipA,
	})
	W.aboutChipB = makeInstance("Frame", {
		BackgroundColor3 = COLORS.SurfaceHi,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(82, 118),
		Size = UDim2.fromOffset(88, 18),
		ZIndex = 3,
		Parent = W.aboutCard,
	})
	rounded(W.aboutChipB, 3)
	stroked(W.aboutChipB, COLORS.StrokeSoft, 1)
	makeLabel({
		Text = "TSB NATIVE",
		Font = FONT_BOLD,
		TextSize = 9,
		TextColor3 = COLORS.Muted,
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
		Parent = W.aboutChipB,
	})

	W.sessionCard = makePanel(W.settingsPage, 424, 224, 240, 146, false, 8)
	makeLabel({
		Text = "03",
		Font = FONT_HEAD,
		TextSize = 12,
		TextColor3 = COLORS.AccentSoft,
		Position = UDim2.fromOffset(16, 12),
		Size = UDim2.fromOffset(20, 16),
		ZIndex = 3,
		Parent = W.sessionCard,
	})
	makeLabel({
		Text = "SESSION",
		Font = FONT_HEAD,
		TextSize = 17,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(38, 9),
		Size = UDim2.fromOffset(160, 22),
		ZIndex = 3,
		Parent = W.sessionCard,
	})
	makeInstance("Frame", {
		BackgroundColor3 = COLORS.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 36),
		Size = UDim2.fromOffset(208, 1),
		ZIndex = 2,
		Parent = W.sessionCard,
	})
	makeLabel({
		Text = "Closes the menu and restores original input state.",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(16, 50),
		Size = UDim2.fromOffset(208, 30),
		TextWrapped = true,
		ZIndex = 3,
		Parent = W.sessionCard,
	})
	W.unloadButton = makeButton({
		Text = "UNLOAD SCRIPT",
		Font = FONT_BOLD,
		TextSize = 10,
		TextColor3 = COLORS.AccentSoft,
		BackgroundColor3 = COLORS.AccentTint,
		Position = UDim2.fromOffset(16, 98),
		Size = UDim2.fromOffset(208, 34),
		ZIndex = 4,
		Parent = W.sessionCard,
	})
	rounded(W.unloadButton, 6)
	W.unloadStroke = stroked(W.unloadButton, COLORS.AccentDeep, 1)
	attachPress(W.unloadButton)
	W.unloadButton.MouseEnter:Connect(function()
		playTween(W.unloadButton, 0.18, {BackgroundColor3 = COLORS.AccentDeep})
		playTween(W.unloadStroke, 0.18, {Color = COLORS.Accent})
		playTween(W.unloadButton, 0.18, {TextColor3 = COLORS.Text})
	end)
	W.unloadButton.MouseLeave:Connect(function()
		playTween(W.unloadButton, 0.2, {BackgroundColor3 = COLORS.AccentTint})
		playTween(W.unloadStroke, 0.2, {Color = COLORS.AccentDeep})
		playTween(W.unloadButton, 0.2, {TextColor3 = COLORS.AccentSoft})
	end)
	W.unloadButton.MouseButton1Click:Connect(function()
		pcall(unload)
	end)

	W.hotkeyCard = makePanel(W.settingsPage, 24, 384, 640, 144, false, 8)
	makeLabel({
		Text = "04",
		Font = FONT_HEAD,
		TextSize = 12,
		TextColor3 = COLORS.AccentSoft,
		Position = UDim2.fromOffset(16, 12),
		Size = UDim2.fromOffset(20, 16),
		ZIndex = 3,
		Parent = W.hotkeyCard,
	})
	makeLabel({
		Text = "HOTKEYS",
		Font = FONT_HEAD,
		TextSize = 17,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(38, 9),
		Size = UDim2.fromOffset(220, 22),
		ZIndex = 3,
		Parent = W.hotkeyCard,
	})
	makeLabel({
		Text = "SAVED AUTOMATICALLY",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(400, 15),
		Size = UDim2.fromOffset(224, 11),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
		Parent = W.hotkeyCard,
	})
	makeInstance("Frame", {
		BackgroundColor3 = COLORS.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 36),
		Size = UDim2.fromOffset(608, 1),
		ZIndex = 2,
		Parent = W.hotkeyCard,
	})
	local function makeHotkeyEntry(x: any, y: any, keyText: any, titleText: any, subText: any)
		local badge = makeInstance("Frame", {
			BackgroundColor3 = COLORS.BaseDeep,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(60, 26),
			ZIndex = 4,
			Parent = W.hotkeyCard,
		})
		rounded(badge, 5)
		stroked(badge, COLORS.Stroke, 1)
		local keyLabelObj = makeLabel({
			Text = keyText,
			Font = FONT_HEAD,
			TextSize = 14,
			TextColor3 = COLORS.Text,
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			ZIndex = 5,
			Parent = badge,
		})
		makeLabel({
			Text = titleText,
			Font = FONT_BOLD,
			TextSize = 10,
			TextColor3 = COLORS.Text,
			Position = UDim2.fromOffset(x + 72, y),
			Size = UDim2.fromOffset(210, 13),
			ZIndex = 4,
			Parent = W.hotkeyCard,
		})
		makeLabel({
			Text = subText,
			Font = FONT_BODY,
			TextSize = 9,
			TextColor3 = COLORS.Dim,
			Position = UDim2.fromOffset(x + 72, y + 14),
			Size = UDim2.fromOffset(210, 12),
			ZIndex = 4,
			Parent = W.hotkeyCard,
		})
		return keyLabelObj
	end
	W.hotkeyToggleLabel = makeHotkeyEntry(16, 52, keyLabel(ToggleKey), "TOGGLE ENGINE", "Arm or disarm")
	W.hotkeyGuiLabel = makeHotkeyEntry(328, 52, keyLabel(GuiToggleKey), "SHOW / HIDE GUI", "Toggle the menu")
	W.hotkeyAutoLabel = makeHotkeyEntry(16, 100, keyLabel(AutoBlockKey), "AUTO BLOCK", "Toggle guard mode")
	W._escLabel = makeHotkeyEntry(328, 100, "ESC", "CANCEL CAPTURE", "Stop listening for a key")

	do
	W.creditsCard = makePanel(W.homePage, 24, 386, 640, 146, false, 8)
	makeLabel({
		Text = "03",
		Font = FONT_HEAD,
		TextSize = 12,
		TextColor3 = COLORS.AccentSoft,
		Position = UDim2.fromOffset(16, 12),
		Size = UDim2.fromOffset(20, 16),
		ZIndex = 3,
		Parent = W.creditsCard,
	})
	makeLabel({
		Text = "CREDITS",
		Font = FONT_HEAD,
		TextSize = 17,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(38, 9),
		Size = UDim2.fromOffset(180, 22),
		ZIndex = 3,
		Parent = W.creditsCard,
	})
	makeLabel({
		Text = "CONTRIBUTORS",
		Font = FONT_BOLD,
		TextSize = 9,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(400, 15),
		Size = UDim2.fromOffset(224, 12),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
		Parent = W.creditsCard,
	})
	makeInstance("Frame", {
		BackgroundColor3 = COLORS.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 36),
		Size = UDim2.fromOffset(608, 1),
		ZIndex = 2,
		Parent = W.creditsCard,
	})

	W.ownerUri = loadEmbeddedAsset("owner_v2_png", "sigmaandskibidi_owner_v2.png", AVATAR_OWNER_B64)
	W.testerUri = loadEmbeddedAsset("tester_v2_png", "sigmaandskibidi_tester_v2.png", AVATAR_TESTER_B64)
	W.helperUri = loadEmbeddedAsset("helper_v2_png", "sigmaandskibidi_helper_v2.png", AVATAR_HELPER_B64)
	W.mitUri = loadEmbeddedAsset("mit_v2_png", "sigmaandskibidi_mit_v2.png", AVATAR_MIT_B64)
	W.credits = {
		{
			role = "OWNER",
			name = "@amysteryman765",
			sub = "Creator",
			initial = "A",
			tint = Color3.fromRGB(255, 70, 86),
			image = W.ownerUri,
		},
		{
			role = "HELPER",
			name = "DeepSeek V4.1",
			sub = "Script helper",
			initial = "D",
			tint = Color3.fromRGB(108, 132, 244),
			image = W.helperUri,
		},
		{
			role = "TESTER",
			name = "@drunkborne",
			sub = "Testing",
			initial = "T",
			tint = Color3.fromRGB(224, 158, 82),
			image = W.testerUri,
		},
		{
			role = "MIT",
			name = "Ayer @aristooey",
			sub = "M1 block logic",
			initial = "M",
			tint = Color3.fromRGB(70, 184, 154),
			image = W.mitUri,
		},
	}

	for creditIndex, info in ipairs(W.credits) do
		local column = (creditIndex - 1) % 2
		local row = math.floor((creditIndex - 1) / 2)
		local x = 16 + column * 308
		local y = 44 + row * 46
		if info.image then
			makeInstance("ImageLabel", {
				Name = "Avatar",
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Image = info.image,
				ScaleType = Enum.ScaleType.Fit,
				Position = UDim2.fromOffset(x - 3, y - 3),
				Size = UDim2.fromOffset(44, 44),
				ZIndex = 5,
				Parent = W.creditsCard,
			})
		else
			local fallback = makeInstance("Frame", {
				BackgroundColor3 = COLORS.SurfaceHi,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(38, 38),
				ZIndex = 4,
				Parent = W.creditsCard,
			})
			rounded(fallback, 19)
			stroked(fallback, info.tint, 1.5)
			makeLabel({
				Text = info.initial,
				Font = FONT_HEAD,
				TextSize = 17,
				TextColor3 = COLORS.Text,
				Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Center,
				ZIndex = 6,
				Parent = fallback,
			})
		end
		makeLabel({
			Text = info.role,
			Font = FONT_BOLD,
			TextSize = 9,
			TextColor3 = COLORS.AccentSoft,
			Position = UDim2.fromOffset(x + 46, y - 3),
			Size = UDim2.fromOffset(200, 11),
			ZIndex = 4,
			Parent = W.creditsCard,
		})
		makeLabel({
			Text = info.name,
			Font = FONT_BOLD,
			TextSize = 13,
			TextColor3 = COLORS.Text,
			Position = UDim2.fromOffset(x + 46, y + 9),
			Size = UDim2.fromOffset(240, 17),
			ZIndex = 4,
			Parent = W.creditsCard,
		})
		makeLabel({
			Text = info.sub,
			Font = FONT_BODY,
			TextSize = 9,
			TextColor3 = COLORS.Dim,
			Position = UDim2.fromOffset(x + 46, y + 27),
			Size = UDim2.fromOffset(220, 12),
			ZIndex = 4,
			Parent = W.creditsCard,
		})
	end
	end

	W.hudGui = makeInstance("ScreenGui", {
		Name = "SigmaAndSkibidiHud",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 1000000,
		Enabled = false,
		Parent = PlayerGui,
	})
	W.hudShadow = makeInstance("TextLabel", {
		Name = "Shadow",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 1, 0, 11),
		Size = UDim2.fromOffset(0, 28),
		Font = FONT_BOLD,
		TextSize = 11,
		TextColor3 = Color3.fromRGB(0, 0, 0),
		TextTransparency = 0.45,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		RichText = true,
		Text = "",
		ZIndex = 1,
		Parent = W.hudGui,
	})
	makeInstance("UIPadding", {
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
		Parent = W.hudShadow,
	})
	W.hudPill = makeInstance("Frame", {
		Name = "Pill",
		BackgroundColor3 = COLORS.Panel,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 4),
		Size = UDim2.fromOffset(0, 28),
		ZIndex = 2,
		Parent = W.hudGui,
	})
	rounded(W.hudPill, 6)
	W.hudStroke = stroked(W.hudPill, Color3.fromRGB(78, 20, 30), 1)
	makeGradient(W.hudPill, Color3.fromRGB(26, 29, 38), COLORS.BaseDeep, 90)
	makeInstance("Frame", {
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.85,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(1, 0),
		Size = UDim2.new(1, -2, 0, 1),
		ZIndex = 4,
		Parent = W.hudPill,
	})
	makeInstance("UIPadding", {
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
		Parent = W.hudPill,
	})
	W.hudLabel = makeInstance("TextLabel", {
		Name = "Text",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(0, 28),
		Font = FONT_BOLD,
		TextSize = 11,
		TextColor3 = COLORS.Text,
		RichText = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		Text = "",
		ZIndex = 3,
		Parent = W.hudPill,
	})

	W.hudText = ""
	W.hudDot = string.char(226, 128, 162)
	W.pingMs = 0
	local function paintHud(text: any)
		W.hudText = tostring(text or "")
		local pingPart = ""
		if W.pingMs and W.pingMs > 0 then
			pingPart = "  <font color=\"#ff8288\">|  " .. tostring(W.pingMs) .. " ms</font>"
		end
		local markup = "<font color=\"#ff3b4b\">" .. W.hudDot .. "</font>  " .. W.hudText .. pingPart
		if not W.hudEnabled or W.hudMarkup == markup then
			return
		end
		W.hudMarkup = markup
		W.hudLabel.Text = markup
		W.hudShadow.Text = markup
	end

	local function pingColor(ms: any)
		if ms <= 65 then
			return COLORS.Success
		elseif ms <= 130 then
			return COLORS.Ember
		end
		return COLORS.Accent
	end

	local function refreshPing()
		local ms = math.max(0, math.floor(pingMilliseconds() + 0.5))
		local color = pingColor(ms)
		local text = tostring(ms) .. " ms"
		local changed = W.pingMs ~= ms or W.pingShownColor ~= color or W.pingShownText ~= text
		W.pingMs = ms
		if not changed then
			return
		end
		W.pingShownColor = color
		W.pingShownText = text
		W.pingChipLabel.Text = text
		W.pingChipLabel.TextColor3 = color
		W.pingDot.BackgroundColor3 = color
		W.sidePingLabel.Text = text
		W.sidePingLabel.TextColor3 = color
		W.profilePingLabel.Text = text
		W.profilePingLabel.TextColor3 = color
		if W.hudEnabled then
			paintHud(W.hudText)
		end
	end

	local function paintHomeStatus(text: any)
		local raw = tostring(text or "Ready")
		if W.homeStatusRaw == raw then
			return
		end
		W.homeStatusRaw = raw
		local splitAt = string.find(raw, " | ", 1, true)
		local head = raw
		local tail = raw == "Ready" and "chain idle" or "standing by"
		if splitAt then
			head = string.sub(raw, 1, splitAt - 1)
			tail = string.sub(raw, splitAt + 3)
		elseif raw == "Watching" then
			tail = "monitoring"
		elseif raw == "Armed" then
			tail = "friend M1"
		end
		W.liveStatusLabel.Text = head
		W.homeHudEcho.Text = tail
	end

	local function refreshHudToggle()
		local on = W.hudEnabled == true
		W.hudSwitch:SetAttribute("On", on)
		playTween(W.hudSwitch, 0.18, {BackgroundColor3 = on and COLORS.Accent or COLORS.SurfaceHi})
		playTween(W.hudSwitchStroke, 0.18, {Color = on and COLORS.AccentHover or COLORS.Stroke})
		playTween(W.hudStroke, 0.18, {Color = on and Color3.fromRGB(138, 30, 44) or Color3.fromRGB(78, 20, 30)})
		playTween(W.hudKnob, 0.2, {Position = UDim2.fromOffset(on and 27 or 3, 3), BackgroundColor3 = on and COLORS.Text or COLORS.Muted})
		W.hudStateLabel.Text = on and "ON" or "OFF"
		playTween(W.hudStateLabel, 0.18, {TextColor3 = on and COLORS.AccentSoft or COLORS.Muted})
	end

	W.setHudEnabled = function(enabled: any)
		W.hudEnabled = enabled == true
		getgenv().sigmaandskibidi_hud = W.hudEnabled
		W.hudGui.Enabled = W.hudEnabled
		refreshHudToggle()
		if W.hudEnabled then
			paintHud(W.hudText)
		end
	end

	task.spawn(function()
		while not unloaded do
			pcall(function()
				playTween(W.statusRingStroke, 0.9, {Transparency = 0.82})
				playTween(W.liveRingStroke, 0.9, {Transparency = 0.82})
			end)
			task.wait(1.05)
			if unloaded then
				break
			end
			pcall(function()
				playTween(W.statusRingStroke, 1.1, {Transparency = 0.35})
				playTween(W.liveRingStroke, 1.1, {Transparency = 0.35})
			end)
			task.wait(1.15)
		end
	end)

	task.spawn(function()
		while not unloaded do
			pcall(function()
				W.titleSweep.Position = UDim2.fromOffset(-180, 51)
				playTween(W.titleGlow, 1.8, {ImageTransparency = 0.62})
				playTween(W.heroGlow, 2.2, {ImageTransparency = 0.58})
				local sweep = playTween(W.titleSweep, 3.4, {Position = UDim2.fromOffset(920, 51)})
				sweep.Completed:Wait()
				playTween(W.titleGlow, 1.8, {ImageTransparency = 0.42})
				playTween(W.heroGlow, 2.2, {ImageTransparency = 0.44})
			end)
			task.wait(1.8)
		end
	end)

	guiCallbacks.refreshHud = function(text: any)
		paintHud(text)
		paintHomeStatus(text)
	end

	W.windowScale = makeInstance("UIScale", {Scale = 1, Parent = W.window})
	W.windowShade = makeInstance("Frame", {
		Name = "Shade",
		BackgroundColor3 = COLORS.BaseDeep,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 60,
		Parent = W.window,
	})
	W.restoreScale = makeInstance("UIScale", {Scale = 1, Parent = W.restoreChip})
	W.guiOpen = true
	W.closing = false
	W.guiTransition = 0

	local function placeRestoreChip()
		local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		local saved = getgenv().sigmaandskibidi_restore_pos
		local x, y = 18, 148
		if type(saved) == "table" and type(saved.X) == "number" and type(saved.Y) == "number" then
			x = saved.X
			y = saved.Y
		end
		W.restoreChip.Position = UDim2.fromOffset(
			math.clamp(x, 8, math.max(viewport.X - 70, 8)),
			math.clamp(y, 8, math.max(viewport.Y - 42, 8))
		)
	end

	local function closeWindow()
		if not W.guiOpen or W.closing then
			return
		end
		W.closing = true
		W.guiOpen = false
		W.guiTransition = W.guiTransition + 1
		local token = W.guiTransition
		placeRestoreChip()
		W.restoreChip.Visible = true
		W.restoreChip.BackgroundTransparency = 1
		W.restoreChip.TextTransparency = 1
		W.restoreChipStroke.Transparency = 1
		W.restoreScale.Scale = 0.78
		playTween(W.restoreChip, 0.34, {BackgroundTransparency = 0, TextTransparency = 0})
		playTween(W.restoreChipStroke, 0.34, {Transparency = 0})
		playTween(W.restoreScale, 0.34, {Scale = 1})
		W.windowShade.Visible = true
		W.windowShade.BackgroundTransparency = 1
		playTween(W.windowScale, 0.34, {Scale = 0.94})
		local fade = playTween(W.windowShade, 0.28, {BackgroundTransparency = 0})
		fade.Completed:Connect(function()
			if token ~= W.guiTransition then
				return
			end
			if not W.guiOpen then
				W.window.Visible = false
				W.windowShade.Visible = false
				W.windowShade.BackgroundTransparency = 1
			end
			W.closing = false
		end)
	end

	local function openWindow()
		if W.guiOpen then
			return
		end
		W.guiOpen = true
		W.closing = false
		W.guiTransition = W.guiTransition + 1
		local token = W.guiTransition
		W.window.Visible = true
		W.windowScale.Scale = 0.94
		W.windowShade.Visible = true
		W.windowShade.BackgroundTransparency = 0
		playTween(W.windowScale, 0.38, {Scale = 1})
		local fade = playTween(W.windowShade, 0.34, {BackgroundTransparency = 1})
		fade.Completed:Connect(function()
			if token == W.guiTransition and W.guiOpen then
				W.windowShade.Visible = false
				W.windowShade.BackgroundTransparency = 1
			end
		end)
		playTween(W.restoreChip, 0.28, {BackgroundTransparency = 1, TextTransparency = 1})
		playTween(W.restoreChipStroke, 0.28, {Transparency = 1})
		playTween(W.restoreScale, 0.28, {Scale = 0.8})
		task.delay(0.3, function()
			if token == W.guiTransition and W.guiOpen then
				W.restoreChip.Visible = false
				W.restoreChip.BackgroundTransparency = 0
				W.restoreChip.TextTransparency = 0
				W.restoreChipStroke.Transparency = 0
				W.restoreScale.Scale = 1
			end
		end)
	end

	W.hideButton.MouseEnter:Connect(function()
		playTween(W.hideButton, 0.16, {BackgroundColor3 = COLORS.RaisedHover, TextColor3 = COLORS.Text})
		playTween(W.hideStroke, 0.16, {Color = COLORS.Stroke})
	end)
	W.hideButton.MouseLeave:Connect(function()
		playTween(W.hideButton, 0.18, {BackgroundColor3 = COLORS.SurfaceHi, TextColor3 = COLORS.Muted})
		playTween(W.hideStroke, 0.18, {Color = COLORS.Stroke})
	end)
	W.hideButton.MouseButton1Click:Connect(function()
		closeWindow()
	end)

	do
	W.chipDragging = false
	W.chipMoved = false
	W.chipStartMouse = Vector2.zero
	W.chipStartPos = Vector2.zero
	local function clampChipPosition(x: any, y: any)
		local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		return math.clamp(x, 8, math.max(viewport.X - 70, 8)), math.clamp(y, 8, math.max(viewport.Y - 42, 8))
	end
	W.restoreChip.InputBegan:Connect(function(input: any)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			W.chipDragging = true
			W.chipMoved = false
			W.chipStartMouse = Vector2.new(input.Position.X, input.Position.Y)
			W.chipStartPos = Vector2.new(W.restoreChip.Position.X.Offset, W.restoreChip.Position.Y.Offset)
		end
	end)
	table.insert(W.guiExternalConnections, UserInputService.InputChanged:Connect(function(input: any)
		if not W.chipDragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		local delta = Vector2.new(input.Position.X, input.Position.Y) - W.chipStartMouse
		if delta.Magnitude > 3 then
			W.chipMoved = true
		end
		local x, y = clampChipPosition(W.chipStartPos.X + delta.X, W.chipStartPos.Y + delta.Y)
		W.restoreChip.Position = UDim2.fromOffset(x, y)
	end))
	table.insert(W.guiExternalConnections, UserInputService.InputEnded:Connect(function(input: any)
		if not W.chipDragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		W.chipDragging = false
		if W.chipMoved then
			getgenv().sigmaandskibidi_restore_pos = {
				X = W.restoreChip.Position.X.Offset,
				Y = W.restoreChip.Position.Y.Offset,
			}
		else
			openWindow()
		end
	end))
	W.restoreChip.MouseEnter:Connect(function()
		playTween(W.restoreChip, 0.18, {Size = UDim2.fromOffset(66, 36), BackgroundColor3 = COLORS.RaisedHover})
		playTween(W.restoreChipStroke, 0.18, {Color = COLORS.AccentSoft})
	end)
	W.restoreChip.MouseLeave:Connect(function()
		playTween(W.restoreChip, 0.22, {Size = UDim2.fromOffset(62, 34), BackgroundColor3 = COLORS.SurfaceHi})
		playTween(W.restoreChipStroke, 0.22, {Color = COLORS.AccentDeep})
	end)
	end

	do
	W.dragging = false
	W.dragStartMouse = Vector2.zero
	W.dragStartPosition = Vector2.zero
	local function clampWindowCenter(x: any, y: any): (number, number)
		local viewport = Vector2.new(1280, 720)
		pcall(function()
			local screenSize = W.screenGui.AbsoluteSize
			if screenSize.X > 0 and screenSize.Y > 0 then
				viewport = Vector2.new(screenSize.X, screenSize.Y)
				return
			end
			local camera = workspace.CurrentCamera
			if camera then
				viewport = camera.ViewportSize
			end
		end)
		local windowSize = Vector2.new(W.window.AbsoluteSize.X, W.window.AbsoluteSize.Y)
		if windowSize.X <= 0 or windowSize.Y <= 0 then
			windowSize = Vector2.new(920, 600)
		end
		local margin = 8
		local halfX = windowSize.X / 2
		local halfY = windowSize.Y / 2
		local minX, maxX, minY, maxY
		if viewport.X >= windowSize.X + margin * 2 then
			minX = halfX + margin
			maxX = viewport.X - halfX - margin
		else
			minX = viewport.X / 2
			maxX = minX
		end
		if viewport.Y >= windowSize.Y + margin * 2 then
			minY = halfY + margin
			maxY = viewport.Y - halfY - margin
		else
			minY = viewport.Y / 2
			maxY = minY
		end
		return math.clamp(x, minX, maxX), math.clamp(y, minY, maxY)
	end
	W.dragBar.InputBegan:Connect(function(input: any)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			W.dragging = true
			W.dragStartMouse = Vector2.new(input.Position.X, input.Position.Y)
			local originX, originY = 0, 0
			pcall(function()
				originX = W.screenGui.AbsolutePosition.X
				originY = W.screenGui.AbsolutePosition.Y
			end)
			W.dragStartPosition = Vector2.new(
				W.window.AbsolutePosition.X - originX + W.window.AbsoluteSize.X / 2,
				W.window.AbsolutePosition.Y - originY + W.window.AbsoluteSize.Y / 2
			)
		end
	end)
	table.insert(W.guiExternalConnections, UserInputService.InputChanged:Connect(function(input: any)
		if not W.dragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local delta = Vector2.new(input.Position.X, input.Position.Y) - W.dragStartMouse
			local nextX, nextY = clampWindowCenter(W.dragStartPosition.X + delta.X, W.dragStartPosition.Y + delta.Y)
			W.window.Position = UDim2.fromOffset(nextX, nextY)
		end
	end))
	table.insert(W.guiExternalConnections, UserInputService.InputEnded:Connect(function(input: any)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			W.dragging = false
		end
	end))
	end

	do
	W.maxPlayers = Players.MaxPlayers > 0 and Players.MaxPlayers or 15
	local function updatePlayerCount()
		local current = #Players:GetPlayers()
		W.playerCountLabel.Text = string.format("<font color=\"rgb(242,239,235)\">%d</font><font color=\"rgb(118,122,138)\"> / %d</font>", current, W.maxPlayers)
	end
	updatePlayerCount()
	table.insert(W.guiConnections, Players.PlayerAdded:Connect(function()
		updatePlayerCount()
	end))
	table.insert(W.guiConnections, Players.PlayerRemoving:Connect(function()
		task.defer(updatePlayerCount)
	end))
	end

	W.pageAnimations = {}
	W.pageOrder = {home = 1, main = 2, extra = 3, settings = 4}
	W.pageY = {home = 42, main = 102, extra = 162, settings = 222}
	local function cancelPageTweens(pageId: any)
		local animations = W.pageAnimations[pageId]
		if not animations then
			return
		end
		for _, anim in ipairs(animations) do
			pcall(function()
				anim:Cancel()
			end)
		end
		W.pageAnimations[pageId] = nil
	end

	W.showPage = function(id: any)
		if W.currentPage == id then
			return
		end
		local previous = W.currentPage
		local fromRight = true
		if previous and W.pageOrder[previous] and W.pageOrder[id] then
			fromRight = W.pageOrder[id] > W.pageOrder[previous]
		end
		W.currentPage = id
		for pageId, page in pairs(W.pages) do
			cancelPageTweens(pageId)
			if pageId == id then
				page.Visible = true
				page.Position = UDim2.fromOffset(fromRight and 14 or -14, 0)
				local info = TweenInfo.new(0.22, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out)
				local enter = TweenService:Create(page, info, {Position = UDim2.fromOffset(0, 0)})
				enter:Play()
				W.pageAnimations[pageId] = {enter}
			else
				page.Visible = false
				page.Position = UDim2.fromOffset(0, 0)
			end
		end
		if W.pageY[id] then
			playTween(W.navIndicator, 0.24, {Position = UDim2.fromOffset(14, W.pageY[id] + 12)})
		end
		for navId in pairs(W.navButtons) do
			paintNav(navId, navId == id)
		end
		if id == "extra" then
			pcall(function()
				W.refreshers.extra(EXTRA.stats())
			end)
		end
	end

	W.refreshers.mode = function(mode: any)
		for value, entry in pairs(W.modeButtons) do
			local active = value == mode
			entry.button:SetAttribute("Active", active)
			if entry.gradient then
				entry.gradient.Color = active and ColorSequence.new(Color3.fromRGB(58, 18, 27), Color3.fromRGB(18, 10, 13)) or ColorSequence.new(Color3.fromRGB(30, 34, 44), Color3.fromRGB(12, 14, 19))
			end
			playTween(entry.stroke, 0.2, {Color = active and COLORS.Accent or COLORS.Stroke})
			playTween(entry.dot, 0.2, {BackgroundColor3 = active and COLORS.Accent or COLORS.Dim})
			playTween(entry.label, 0.2, {TextColor3 = active and COLORS.Text or COLORS.Muted})
			playTween(entry.sub, 0.2, {TextColor3 = active and COLORS.AccentSoft or COLORS.Dim})
		end
	end
	guiCallbacks.refreshMode = W.refreshers.mode

	W.refreshers.keycap = function()
		local capturingToggle = keybindChanging and keybindTarget == "toggle"
		local capturingGui = keybindChanging and keybindTarget == "gui"
		local capturingAuto = keybindChanging and keybindTarget == "autoblock"
		local engineOn = autoEnabled == true
		W.keycapLabel.Text = capturingToggle and "..." or keyLabel(ToggleKey)
		W.keycapButton:SetAttribute("Active", engineOn or capturingToggle)
		if capturingToggle then
			playTween(W.keycapButton, 0.16, {BackgroundColor3 = COLORS.SurfaceHi})
			playTween(W.keycapStroke, 0.16, {Color = COLORS.Accent})
			playTween(W.keycapLabel, 0.16, {TextColor3 = COLORS.AccentSoft})
		elseif engineOn then
			playTween(W.keycapButton, 0.18, {BackgroundColor3 = COLORS.AccentTint})
			playTween(W.keycapStroke, 0.18, {Color = COLORS.AccentDeep})
			playTween(W.keycapLabel, 0.18, {TextColor3 = COLORS.AccentSoft})
		else
			playTween(W.keycapButton, 0.18, {BackgroundColor3 = COLORS.Raised})
			playTween(W.keycapStroke, 0.18, {Color = COLORS.Stroke})
			playTween(W.keycapLabel, 0.18, {TextColor3 = COLORS.Text})
		end
		W.guiKeyLabel.Text = capturingGui and "..." or keyLabel(GuiToggleKey)
		W.guiKeyButton:SetAttribute("Active", capturingGui)
		if capturingGui then
			playTween(W.guiKeyButton, 0.16, {BackgroundColor3 = COLORS.SurfaceHi})
			playTween(W.guiKeyStroke, 0.16, {Color = COLORS.Accent})
			playTween(W.guiKeyLabel, 0.16, {TextColor3 = COLORS.AccentSoft})
		else
			playTween(W.guiKeyButton, 0.18, {BackgroundColor3 = COLORS.Raised})
			playTween(W.guiKeyStroke, 0.18, {Color = COLORS.Stroke})
			playTween(W.guiKeyLabel, 0.18, {TextColor3 = COLORS.Text})
		end
		W.autoBlockKeyLabel.Text = capturingAuto and "..." or keyLabel(AutoBlockKey)
		W.autoBlockKeyButton:SetAttribute("Active", capturingAuto)
		if capturingAuto then
			playTween(W.autoBlockKeyButton, 0.16, {BackgroundColor3 = COLORS.SurfaceHi})
			playTween(W.autoBlockKeyStroke, 0.16, {Color = COLORS.Accent})
			playTween(W.autoBlockKeyLabel, 0.16, {TextColor3 = COLORS.AccentSoft})
		else
			playTween(W.autoBlockKeyButton, 0.18, {BackgroundColor3 = COLORS.Raised})
			playTween(W.autoBlockKeyStroke, 0.18, {Color = COLORS.Stroke})
			playTween(W.autoBlockKeyLabel, 0.18, {TextColor3 = COLORS.Text})
		end
		W.titleKeyLabel.Text = keyLabel(ToggleKey)
		W.sideKeyLabel.Text = keyLabel(ToggleKey)
		W.hotkeyToggleLabel.Text = keyLabel(ToggleKey)
		W.hotkeyGuiLabel.Text = keyLabel(GuiToggleKey)
		W.hotkeyAutoLabel.Text = keyLabel(AutoBlockKey)
	end
	guiCallbacks.refreshKeycap = W.refreshers.keycap

	W.refreshers.autoBlock = function(enabled: any)
		local on = enabled == true
		W.autoBlockSwitch:SetAttribute("On", on)
		playTween(W.autoBlockSwitch, 0.2, {BackgroundColor3 = on and COLORS.Accent or COLORS.SurfaceHi})
		playTween(W.autoBlockSwitchStroke, 0.2, {Color = on and COLORS.AccentHover or COLORS.Stroke})
		playTween(W.autoBlockKnob, 0.22, {Position = UDim2.fromOffset(on and 39 or 3, 3), BackgroundColor3 = on and COLORS.Text or COLORS.Muted})
		W.autoBlockStateLabel.Text = on and "ON" or "OFF"
		playTween(W.autoBlockStateLabel, 0.2, {TextColor3 = on and COLORS.AccentSoft or COLORS.Muted})
	end
	guiCallbacks.refreshAutoBlock = W.refreshers.autoBlock

	W.refreshers.extra = function(state: any)
		local data = state or EXTRA.stats()
		local headOn = data.enabled == true
		W.extraSwitch:SetAttribute("On", headOn)
		playTween(W.extraSwitch, 0.2, {BackgroundColor3 = headOn and COLORS.Accent or COLORS.SurfaceHi})
		playTween(W.extraSwitchStroke, 0.2, {Color = headOn and COLORS.AccentHover or COLORS.Stroke})
		playTween(W.extraKnob, 0.22, {Position = UDim2.fromOffset(headOn and 39 or 3, 3), BackgroundColor3 = headOn and COLORS.Text or COLORS.Muted})
		W.extraStateLabel.Text = headOn and "ON" or "OFF"
		playTween(W.extraStateLabel, 0.2, {TextColor3 = headOn and COLORS.AccentSoft or COLORS.Muted})
		local invisOn = data.invisEnabled == true
		W.invisSwitch:SetAttribute("On", invisOn)
		playTween(W.invisSwitch, 0.2, {BackgroundColor3 = invisOn and COLORS.Accent or COLORS.SurfaceHi})
		playTween(W.invisSwitchStroke, 0.2, {Color = invisOn and COLORS.AccentHover or COLORS.Stroke})
		playTween(W.invisKnob, 0.22, {Position = UDim2.fromOffset(invisOn and 39 or 3, 3), BackgroundColor3 = invisOn and COLORS.Text or COLORS.Muted})
		W.invisStateLabel.Text = invisOn and "ON" or "OFF"
		playTween(W.invisStateLabel, 0.2, {TextColor3 = invisOn and COLORS.AccentSoft or COLORS.Muted})
		local guardOn = data.guardEnabled == true
		W.guardSwitch:SetAttribute("On", guardOn)
		playTween(W.guardSwitch, 0.2, {BackgroundColor3 = guardOn and COLORS.Accent or COLORS.SurfaceHi})
		playTween(W.guardSwitchStroke, 0.2, {Color = guardOn and COLORS.AccentHover or COLORS.Stroke})
		playTween(W.guardKnob, 0.22, {Position = UDim2.fromOffset(guardOn and 39 or 3, 3), BackgroundColor3 = guardOn and COLORS.Text or COLORS.Muted})
		W.guardStateLabel.Text = guardOn and "ON" or "OFF"
		playTween(W.guardStateLabel, 0.2, {TextColor3 = guardOn and COLORS.AccentSoft or COLORS.Muted})
	end
	EXTRA.refresh = W.refreshers.extra

	local function syncStatusVisuals(armedFlag: any)
		local armed = armedFlag == true
		local enabled = autoEnabled == true
		local dotColor = armed and COLORS.Accent or (enabled and COLORS.Success or COLORS.Dim)
		playTween(W.statusDot, 0.2, {BackgroundColor3 = dotColor})
		playTween(W.liveDot, 0.2, {BackgroundColor3 = dotColor})
		playTween(guiStatusLabel, 0.2, {TextColor3 = armed and COLORS.AccentSoft or (enabled and COLORS.Text or COLORS.Muted)})
		local linkText = "OFFLINE"
		local linkColor = COLORS.Dim
		if armed then
			linkText = "ARMED"
			linkColor = COLORS.AccentSoft
		elseif enabled then
			linkText = "ONLINE"
			linkColor = COLORS.Success
		end
		W.mainLinkLabel.Text = linkText
		playTween(W.mainLinkLabel, 0.2, {TextColor3 = linkColor})
	end

	W.refreshers.enabled = function(enabled: any)
		local on = enabled == true
		W.autoSwitch:SetAttribute("On", on)
		playTween(W.autoSwitch, 0.2, {BackgroundColor3 = on and COLORS.Accent or COLORS.SurfaceHi})
		playTween(W.autoSwitchStroke, 0.2, {Color = on and COLORS.AccentHover or COLORS.Stroke})
		playTween(W.autoKnob, 0.22, {Position = UDim2.fromOffset(on and 39 or 3, 3), BackgroundColor3 = on and COLORS.Text or COLORS.Muted})
		W.autoStateLabel.Text = on and "ON" or "OFF"
		playTween(W.autoStateLabel, 0.2, {TextColor3 = on and COLORS.AccentSoft or COLORS.Muted})
		W.homeStateLabel.Text = on and "AUTO BLACK FLASH : ON" or "AUTO BLACK FLASH : OFF"
		playTween(W.homeStateLabel, 0.2, {TextColor3 = on and COLORS.Text or COLORS.Muted})
		playTween(W.homeStateDot, 0.2, {BackgroundColor3 = on and COLORS.Accent or COLORS.Dim})
		playTween(W.homeStateStroke, 0.2, {Color = on and Color3.fromRGB(120, 34, 46) or COLORS.StrokeSoft})
		W.refreshers.keycap()
		syncStatusVisuals(chainArmed)
		refreshStatus()
	end
	guiCallbacks.refreshEnabled = W.refreshers.enabled

	guiCallbacks.onArmed = function(armed: any)
		syncStatusVisuals(armed == true)
	end

	guiCallbacks.toggleGui = function()
		if W.guiOpen then
			closeWindow()
		else
			openWindow()
		end
	end

	guiCallbacks.destroy = function()
		for _, connection in ipairs(W.guiConnections) do
			pcall(function()
				connection:Disconnect()
			end)
		end
		table.clear(W.guiConnections)
		for _, connection in ipairs(W.guiExternalConnections) do
			pcall(function()
				connection:Disconnect()
			end)
		end
		table.clear(W.guiExternalConnections)
		for pageId in pairs(W.pageAnimations) do
			cancelPageTweens(pageId)
		end
		W.dragging = false
		W.chipDragging = false
		pcall(function()
			W.hudGui:Destroy()
		end)
		pcall(function()
			W.screenGui:Destroy()
		end)
	end

	W.showPage("home")
	W.refreshers.mode(CONFIG.Mode)
	W.refreshers.enabled(autoEnabled)
	W.refreshers.autoBlock(autoBlockEnabled)
	W.refreshers.keycap()
	W.refreshers.extra(EXTRA.stats())
	W.setHudEnabled(W.hudEnabled)
	refreshStatus()
	refreshPing()
	task.spawn(function()
		while not unloaded do
			pcall(refreshPing)
			task.wait(0.5)
		end
	end)
	task.spawn(function()
		while not unloaded do
			if W.guiOpen then
				local clock = os.clock()
				for index, gradient in ipairs(COLORS.Sheens) do
					local phase = (clock * 0.115 + index * 0.173) % 1
					gradient.Offset = Vector2.new(-0.9 + phase * 1.8, 0)
				end
			end
			RunService.Heartbeat:Wait()
		end
	end)
end

local guiOk, guiErr = pcall(buildGui)
if not guiOk then
	warn("SigmaAndSkibidi GUI error: " .. tostring(guiErr))
end

(function()
	local scanInterval = 0.25
	local records: any = {}
	local localPlayer = Players.LocalPlayer
	local lastState = ""
	local underMapY = -25
	local renderConnection: any = nil
	local trackerGui: any = nil
	local trackerMarkers: any = {}
	local trackerLimit = 12
	local trackerRetryAt = 0

	local function collectPlayers(): any
		local ok, list = pcall(function()
			return Players:GetPlayers()
		end)
		if ok and type(list) == "table" then
			return list
		end
		return {}
	end

	local function isBasePart(value: any): boolean
		if not value then
			return false
		end
		local ok, result = pcall(function()
			return value:IsA("BasePart")
		end)
		return ok and result == true
	end

	local function destroyInstance(value: any)
		if value then
			pcall(function()
				value:Destroy()
			end)
		end
	end

	local function playerNames(player: any): (string, string)
		local ok, displayName, userName = pcall(function()
			return player.DisplayName, player.Name
		end)
		local display = ""
		local user = ""
		if ok then
			display = tostring(displayName or "")
			user = tostring(userName or "")
		end
		if display:match("^%s*$") ~= nil then
			display = user
		end
		return display, user
	end

	local function aliveHumanoid(character: any): any
		local ok, humanoid = pcall(function()
			return character:FindFirstChildOfClass("Humanoid")
		end)
		if not ok or not humanoid then
			return nil
		end
		local okHealth, health = pcall(function()
			return humanoid.Health
		end)
		if okHealth and (tonumber(health) or 0) <= 0 then
			return nil
		end
		return humanoid
	end

	local function headIsVisible(part: any): boolean
		if not isBasePart(part) then
			return false
		end
		local ok, transparency, modifier = pcall(function()
			return part.Transparency, part.LocalTransparencyModifier
		end)
		if not ok then
			return false
		end
		return (tonumber(transparency) or 0) < 0.95 and (tonumber(modifier) or 0) < 0.95
	end

	local function findRealHead(character: any, record: any): any
		local ok, children = pcall(function()
			return character:GetChildren()
		end)
		if not ok or type(children) ~= "table" then
			return nil
		end
		for _, child in ipairs(children) do
			if child.Name == "Head" and isBasePart(child) then
				local skip = false
				if record and record.fakeHead == child then
					skip = true
				end
				if not skip then
					local okAttr, fake = pcall(function()
						return child:GetAttribute("SigmaExtraFake")
					end)
					if okAttr and fake == true then
						skip = true
					end
				end
				if not skip then
					return child
				end
			end
		end
		return nil
	end

	local function nameLooksHidden(humanoid: any): boolean
		local ok, distance, displayName = pcall(function()
			return humanoid.NameDisplayDistance, humanoid.DisplayName
		end)
		if not ok then
			return false
		end
		local dist = tonumber(distance) or 0
		local text = tostring(displayName or "")
		if dist <= 0 then
			return true
		end
		return text:match("^%s*$") ~= nil
	end

	local function collectBodyParts(character: any): any
		local parts: any = {}
		local ok, descendants = pcall(function()
			return character:GetDescendants()
		end)
		if not ok or type(descendants) ~= "table" then
			return parts
		end
		for _, value in ipairs(descendants) do
			if isBasePart(value) then
				local skip = false
				local ancestor: any = value.Parent
				while ancestor and ancestor ~= character do
					local okKind, isExtra = pcall(function()
						return ancestor:IsA("Accessory") or ancestor:IsA("Tool")
					end)
					if okKind and isExtra then
						skip = true
						break
					end
					ancestor = ancestor.Parent
				end
				if not skip then
					table.insert(parts, value)
				end
			end
		end
		return parts
	end

	local function bodyInvisible(character: any): boolean
		local parts = collectBodyParts(character)
		if #parts == 0 then
			return true
		end
		local visible = 0
		local coreVisible = false
		for _, part in ipairs(parts) do
			local visiblePart = headIsVisible(part)
			if visiblePart then
				visible = visible + 1
				local name = part.Name
				if name == "Head" or name == "Torso" or name == "UpperTorso" or name == "HumanoidRootPart" then
					coreVisible = true
				end
			end
		end
		if visible == 0 then
			return true
		end
		return not coreVisible
	end

	local function belongsToCharacter(part: any): boolean
		local current: any = part
		while current and current ~= workspace do
			local ok, player = pcall(function()
				return Players:GetPlayerFromCharacter(current)
			end)
			if ok and player then
				return true
			end
			current = current.Parent
		end
		return false
	end

	local function rootInSolid(character: any, root: any): boolean
		local okPos, position = pcall(function()
			return root.Position
		end)
		if not okPos or not position then
			return false
		end
		local okParts, parts = pcall(function()
			local params = OverlapParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = {character}
			params.MaxParts = 24
			return workspace:GetPartBoundsInRadius(position, 0.7, params)
		end)
		if not okParts or type(parts) ~= "table" then
			return false
		end
		for _, part in ipairs(parts) do
			if isBasePart(part) and not belongsToCharacter(part) then
				local okT, transparency = pcall(function()
					return part.Transparency
				end)
				if okT and (tonumber(transparency) or 0) < 0.95 then
					return true
				end
			end
		end
		return false
	end

	local function rootInTerrain(root: any): boolean
		local okPos, position = pcall(function()
			return root.Position
		end)
		if not okPos or not position then
			return false
		end
		local okVoxels, materials, occupancies = pcall(function()
			local region = Region3.new(position - Vector3.new(2, 2, 2), position + Vector3.new(2, 2, 2))
			return workspace.Terrain:ReadVoxels(region, 4)
		end)
		if not okVoxels or type(materials) ~= "table" or type(occupancies) ~= "table" then
			return false
		end
		for x, plane in ipairs(materials) do
			if type(plane) == "table" then
				for y, row in ipairs(plane) do
					if type(row) == "table" then
						for z, material in ipairs(row) do
							local occupancy = 0
							local occPlane = occupancies[x]
							if type(occPlane) == "table" then
								local occRow = occPlane[y]
								if type(occRow) == "table" then
									occupancy = tonumber(occRow[z]) or 0
								end
							end
							if occupancy > 0.5 and material ~= Enum.Material.Air and material ~= Enum.Material.Water then
								return true
							end
						end
					end
				end
			end
		end
		return false
	end

	local function characterOccluded(character: any): boolean
		local okRoot, root = pcall(function()
			return character:FindFirstChild("HumanoidRootPart")
		end)
		if not okRoot or not isBasePart(root) then
			return false
		end
		local okPos, position = pcall(function()
			return root.Position
		end)
		if not okPos or not position then
			return false
		end
		if (tonumber(position.Y) or 0) < underMapY then
			local okHit, hit = pcall(function()
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = {character}
				return workspace:Raycast(position, Vector3.new(0, 400, 0), params)
			end)
			if okHit and hit ~= nil then
				return true
			end
		end
		if rootInSolid(character, root) then
			return true
		end
		return rootInTerrain(root)
	end

	local function addTextStroke(label: any, thickness: number)
		local ok, stroke = pcall(function()
			return makeInstance("UIStroke", {
				Color = Color3.fromRGB(0, 0, 0),
				Thickness = thickness,
				Transparency = 0,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
				Parent = label,
			})
		end)
		if ok and stroke then
			pcall(function()
				stroke.LineJoinMode = Enum.LineJoinMode.Round
			end)
		end
	end

	local function ensureTrackerMarkers(): boolean
		if #trackerMarkers > 0 then
			return true
		end
		if os.clock() < trackerRetryAt then
			return false
		end
		local created = false
		pcall(function()
			local parent = localPlayer:FindFirstChildOfClass("PlayerGui")
			if not parent then
				parent = game:GetService("CoreGui")
			end
			if not parent then
				return
			end
			if not trackerGui or trackerGui.Parent == nil then
				local gui = Instance.new("ScreenGui")
				gui.Name = "SigmaExtraTracker"
				gui.ResetOnSpawn = false
				gui.IgnoreGuiInset = true
				gui.DisplayOrder = 80
				gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
				gui.Parent = parent
				trackerGui = gui
			end
			created = true
		end)
		if not created or not trackerGui then
			trackerRetryAt = os.clock() + 5
			return false
		end
		for index = 1, trackerLimit do
			local okMarker, marker = pcall(function()
				local frame = makeInstance("Frame", {
					Name = "Marker" .. tostring(index),
					BackgroundColor3 = Color3.fromRGB(255, 45, 63),
					BackgroundTransparency = 0.05,
					BorderSizePixel = 0,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Size = UDim2.fromOffset(10, 10),
					Rotation = 45,
					Visible = false,
					ZIndex = 5,
					Parent = trackerGui,
				})
				rounded(frame, 2)
				stroked(frame, Color3.fromRGB(255, 255, 255), 1.2)
				return frame
			end)
			if not okMarker or not marker then
				break
			end
			local arrow = makeLabel({
				Name = "Arrow",
				Text = ">",
				Font = FONT_BOLD,
				TextSize = 18,
				TextColor3 = Color3.fromRGB(255, 82, 92),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(0, 0),
				Size = UDim2.fromOffset(24, 24),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Center,
				Rotation = 0,
				Visible = false,
				ZIndex = 6,
				Parent = trackerGui,
			})
			addTextStroke(arrow, 1.6)
			local label = makeLabel({
				Name = "Label",
				Text = "",
				Font = FONT_BOLD,
				TextSize = 11,
				TextColor3 = Color3.fromRGB(255, 255, 255),
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromOffset(0, 0),
				Size = UDim2.fromOffset(180, 16),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Center,
				Visible = false,
				ZIndex = 6,
				Parent = trackerGui,
			})
			addTextStroke(label, 1.8)
			table.insert(trackerMarkers, {marker = marker, arrow = arrow, label = label})
		end
		return #trackerMarkers > 0
	end

	local function updateTrackers()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		if #trackerMarkers == 0 and not ensureTrackerMarkers() then
			return
		end
		local viewport = camera.ViewportSize
		local width = tonumber(viewport.X) or 0
		local height = tonumber(viewport.Y) or 0
		if width <= 0 or height <= 0 then
			return
		end
		local centerX = width * 0.5
		local centerY = height * 0.5
		local okCamPos, cameraPosition = pcall(function()
			return camera.CFrame.Position
		end)
		if not okCamPos then
			cameraPosition = Vector3.new(0, 0, 0)
		end
		local used = 0
		for _, record in pairs(records) do
			if record.bodyHidden == true or record.hiddenSpot == true then
				local character = record.character
				local position: any = nil
				if character then
					local okRoot, root = pcall(function()
						return character:FindFirstChild("HumanoidRootPart")
					end)
					if okRoot and isBasePart(root) then
						local okPos, rootPosition = pcall(function()
							return root.Position
						end)
						if okPos and rootPosition then
							position = rootPosition
						end
					end
					if not position then
						local okPivot, pivot = pcall(function()
							return character:GetPivot().Position
						end)
						if okPivot and pivot then
							position = pivot
						end
					end
				end
				if position then
					used = used + 1
					if used <= #trackerMarkers then
						local slot = trackerMarkers[used]
						local worldPos = position + Vector3.new(0, 1.5, 0)
						local okProj, screenPos, onScreen, behind = pcall(function()
							return camera:WorldToViewportPoint(worldPos)
						end)
						if okProj and screenPos then
							local sx = tonumber(screenPos.X) or 0
							local sy = tonumber(screenPos.Y) or 0
							if behind == true then
								sx = width - sx
								sy = height - sy
							end
							local dx = sx - centerX
							local dy = sy - centerY
							local onScreenNow = onScreen == true and behind ~= true and sx >= 0 and sx <= width and sy >= 0 and sy <= height
							local display = record.displayName
							if type(display) ~= "string" or #display == 0 then
								display = record.userName
							end
							if type(display) ~= "string" or #display == 0 then
								display = "Hidden"
							end
							local distance = 0
							pcall(function()
								distance = math.floor((position - cameraPosition).Magnitude + 0.5)
							end)
							local label = slot.label
							label.Text = display .. "   " .. tostring(distance) .. " studs"
							label.Visible = true
							local marker = slot.marker
							marker.Visible = true
							local arrow = slot.arrow
							if onScreenNow then
								marker.Position = UDim2.fromOffset(sx, sy)
								label.Position = UDim2.fromOffset(sx, sy + 14)
								arrow.Visible = false
							else
								if dx == 0 and dy == 0 then
									dy = -1
								end
								local limitX = math.max(24, centerX - 40)
								local limitY = math.max(24, centerY - 44)
								local scaleX = math.huge
								local scaleY = math.huge
								if dx ~= 0 then
									scaleX = limitX / math.abs(dx)
								end
								if dy ~= 0 then
									scaleY = limitY / math.abs(dy)
								end
								local edgeScale = math.min(scaleX, scaleY)
								local px = centerX + dx * edgeScale
								local py = centerY + dy * edgeScale
								local length = math.sqrt(dx * dx + dy * dy)
								local nx = 0
								local ny = -1
								if length > 0 then
									nx = dx / length
									ny = dy / length
								end
								marker.Position = UDim2.fromOffset(px, py)
								label.Position = UDim2.fromOffset(px, py + 14)
								arrow.Visible = true
								arrow.Position = UDim2.fromOffset(px + nx * 18, py + ny * 18)
								arrow.Rotation = math.deg(math.atan2(dy, dx))
							end
						end
					end
				end
			end
		end
		for index = used + 1, #trackerMarkers do
			local slot = trackerMarkers[index]
			if slot then
				slot.marker.Visible = false
				slot.arrow.Visible = false
				slot.label.Visible = false
			end
		end
	end

	local function billboardOffsetY(adornee: any): number
		local ok, sizeY, name = pcall(function()
			return adornee.Size.Y, adornee.Name
		end)
		local half = 0.6
		if ok then
			half = (tonumber(sizeY) or 1.2) * 0.5
		end
		if ok and name == "Head" then
			return half + 1.05
		end
		if ok and (name == "UpperTorso" or name == "Torso") then
			return half + 1.2
		end
		return 3
	end

	local function createBillboard(record: any, player: any, adornee: any, alwaysOnTop: boolean): any
		if not adornee then
			return nil
		end
		local gui = Instance.new("BillboardGui")
		gui.Name = "SigmaExtraNameTag"
		gui.Size = UDim2.fromOffset(240, 46)
		gui.AlwaysOnTop = alwaysOnTop == true
		gui.LightInfluence = 0
		gui.ClipsDescendants = false
		gui.ResetOnSpawn = false
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		gui.StudsOffset = Vector3.new(0, billboardOffsetY(adornee), 0)
		pcall(function()
			gui.MaxDistance = 120
		end)
		local holder = makeInstance("Frame", {
			Name = "Body",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			Size = UDim2.fromOffset(240, 44),
			Parent = gui,
		})
		local nameLabel = makeLabel({
			Name = "DisplayName",
			Text = "",
			Font = FONT_BOLD,
			TextSize = 17,
			TextColor3 = Color3.fromRGB(255, 255, 255),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(240, 22),
			ZIndex = 2,
			Parent = holder,
		})
		addTextStroke(nameLabel, 2)
		local handleLabel = makeLabel({
			Name = "UserName",
			Text = "",
			Font = FONT_BODY,
			TextSize = 12,
			TextColor3 = Color3.fromRGB(235, 235, 235),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(0, 19),
			Size = UDim2.fromOffset(240, 15),
			ZIndex = 2,
			Parent = holder,
		})
		addTextStroke(handleLabel, 1.6)
		local barBack = makeInstance("Frame", {
			Name = "HealthBack",
			BackgroundColor3 = Color3.fromRGB(12, 12, 12),
			BackgroundTransparency = 0.25,
			BorderSizePixel = 0,
			Position = UDim2.new(0.5, -62, 0, 36),
			Size = UDim2.fromOffset(124, 7),
			ZIndex = 2,
			Parent = holder,
		})
		rounded(barBack, 2)
		local barFill = makeInstance("Frame", {
			Name = "HealthFill",
			BackgroundColor3 = Color3.fromRGB(64, 214, 104),
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(1, 1),
			Size = UDim2.fromOffset(122, 5),
			ZIndex = 3,
			Parent = barBack,
		})
		rounded(barFill, 1)
		local okParent, parented = pcall(function()
			gui.Parent = adornee
			return gui.Parent == adornee
		end)
		if not okParent or parented ~= true then
			destroyInstance(gui)
			return nil
		end
		record.ui = {name = nameLabel, handle = handleLabel, barBack = barBack, barFill = barFill, holder = holder}
		record.billboard = gui
		return gui
	end

	local function updateBillboard(record: any, player: any, humanoid: any, alwaysOnTop: boolean)
		local ui = record.ui
		if not ui then
			return
		end
		if record.billboard then
			pcall(function()
				record.billboard.AlwaysOnTop = alwaysOnTop == true
			end)
		end
		local display, userName = playerNames(player)
		local hasHandle = userName ~= "" and display ~= userName
		ui.name.Text = display
		ui.handle.Text = hasHandle and ("@" .. userName) or ""
		ui.handle.Visible = hasHandle
		if hasHandle then
			ui.name.Position = UDim2.fromOffset(0, 0)
			ui.handle.Position = UDim2.fromOffset(0, 19)
			ui.barBack.Position = UDim2.new(0.5, -62, 0, 36)
		else
			ui.name.Position = UDim2.fromOffset(0, 5)
			ui.barBack.Position = UDim2.new(0.5, -62, 0, 28)
		end
		local ok, health, maxHealth = pcall(function()
			return humanoid.Health, humanoid.MaxHealth
		end)
		local h = ok and (tonumber(health) or 0) or 0
		local m = ok and (tonumber(maxHealth) or 100) or 100
		local ratio = 0
		if m > 0 then
			ratio = math.clamp(h / m, 0, 1)
		end
		ui.barFill.Size = UDim2.fromOffset(math.floor(ratio * 122 + 0.5), 5)
	end

	local function findHeadTemplate(): any
		local localCharacter = localPlayer and localPlayer.Character or nil
		local ordered: any = {}
		if localCharacter then
			table.insert(ordered, localCharacter)
		end
		for _, player in ipairs(collectPlayers()) do
			local character = player.Character
			if character and character ~= localCharacter then
				table.insert(ordered, character)
			end
		end
		for _, character in ipairs(ordered) do
			local ok, head = pcall(function()
				return character:FindFirstChild("Head")
			end)
			if ok and isBasePart(head) and headIsVisible(head) then
				local okAttr, fake = pcall(function()
					return head:GetAttribute("SigmaExtraFake")
				end)
				if not (okAttr and fake == true) then
					return head
				end
			end
		end
		return nil
	end

	local function headColor(character: any, humanoid: any): any
		local okColors, bodyColors = pcall(function()
			return character:FindFirstChild("BodyColors")
		end)
		if okColors and bodyColors then
			local okColor, color = pcall(function()
				return bodyColors.HeadColor3
			end)
			if okColor and color ~= nil then
				return color
			end
		end
		if humanoid then
			local okDesc, color = pcall(function()
				local description = humanoid:GetAppliedDescription()
				return description and description.HeadColor
			end)
			if okDesc and color ~= nil then
				return color
			end
		end
		return Color3.fromRGB(234, 184, 146)
	end

	local function stripAttributes(head: any)
		local ok, attributes = pcall(function()
			return head:GetAttributes()
		end)
		if ok and type(attributes) == "table" then
			for key in pairs(attributes) do
				pcall(function()
					head:SetAttribute(key, nil)
				end)
			end
		end
	end

	local function buildFakeHead(character: any, record: any, humanoid: any): any
		local head: any = nil
		local template = findHeadTemplate()
		if template then
			local okClone, clone = pcall(function()
				return template:Clone()
			end)
			if okClone and clone then
				head = clone
			end
		end
		if not head then
			local okPart, part = pcall(function()
				local created = Instance.new("Part")
				created.Size = Vector3.new(1.2, 1.2, 1.2)
				created.Material = Enum.Material.SmoothPlastic
				created.TopSurface = Enum.SurfaceType.Smooth
				created.BottomSurface = Enum.SurfaceType.Smooth
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Head
				mesh.Scale = Vector3.new(1, 1, 1)
				mesh.Parent = created
				return created
			end)
			if okPart and part then
				head = part
			end
		end
		if not head then
			return nil
		end
		stripAttributes(head)
		local setupOk = pcall(function()
			head.Name = "Head"
			head.Transparency = 0
			head.LocalTransparencyModifier = 0
			head.Anchored = false
			head.CanCollide = false
			head.CanTouch = false
			head.Massless = true
			head.CanQuery = false
			head.Color = headColor(character, humanoid)
		end)
		if not setupOk then
			destroyInstance(head)
			return nil
		end
		pcall(function()
			head:SetAttribute("SigmaExtraFake", true)
		end)
		local attachOk, attachResult = pcall(function()
			local root = character:FindFirstChild("HumanoidRootPart")
			local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
			local neck = character:FindFirstChild("Neck", true)
			local neckMotor: any = nil
			if neck then
				local okMotor, isMotor = pcall(function()
					return neck:IsA("Motor6D")
				end)
				if okMotor and isMotor and neck.Part0 then
					neckMotor = neck
				end
			end
			local anchor = torso or root
			if not anchor and not neckMotor then
				return false
			end
			local target: any = nil
			if neckMotor then
				local part0 = neckMotor.Part0
				local okJoint, jointCF = pcall(function()
					return part0.CFrame * neckMotor.C0 * neckMotor.C1:Inverse()
				end)
				if okJoint and jointCF then
					local okRel, relative = pcall(function()
						return part0.CFrame:PointToObjectSpace(jointCF.Position)
					end)
					if okRel and relative and relative.Y > 0.25 then
						target = jointCF
					end
				end
			end
			if not target and anchor then
				local okTarget, computed = pcall(function()
					return anchor.CFrame * CFrame.new(0, anchor.Size.Y / 2 + head.Size.Y / 2 + 0.05, 0)
				end)
				if okTarget and computed then
					target = computed
				end
			end
			if not target then
				return false
			end
			head.CFrame = target
			local linked = false
			if neckMotor then
				local okLink = pcall(function()
					neckMotor.Part1 = head
				end)
				if okLink and neckMotor.Part1 == head then
					record.neck = neckMotor
					linked = true
				end
			end
			if not linked and anchor then
				local okWeld, weld = pcall(function()
					local joint = Instance.new("WeldConstraint")
					joint.Name = "SigmaExtraHeadWeld"
					joint.Part0 = head
					joint.Part1 = anchor
					joint.Parent = head
					return joint
				end)
				if okWeld and weld then
					record.weld = weld
					linked = true
				end
			end
			if not linked then
				head.Anchored = true
			end
			head.Parent = character
			return head.Parent == character
		end)
		if not attachOk or attachResult ~= true then
			destroyInstance(head)
			record.neck = nil
			record.weld = nil
			return nil
		end
		if record.billboard then
			pcall(function()
				record.billboard.Parent = head
				record.billboard.StudsOffset = Vector3.new(0, billboardOffsetY(head), 0)
			end)
		end
		return head
	end

	local function undoHead(record: any, writeBack: boolean)
		if record.neck and record.fakeHead then
			local neck = record.neck
			local fake = record.fakeHead
			pcall(function()
				if neck.Part1 == fake then
					neck.Part1 = nil
				end
			end)
		end
		if record.fakeHead then
			destroyInstance(record.fakeHead)
			record.fakeHead = nil
		end
		record.neck = nil
		record.weld = nil
		if writeBack and record.originalHead and record.originalTransparency ~= nil then
			local headPart = record.originalHead
			local originalTransparency = record.originalTransparency
			local originalModifier = record.originalModifier
			pcall(function()
				headPart.Transparency = originalTransparency
			end)
			if originalModifier ~= nil then
				pcall(function()
					headPart.LocalTransparencyModifier = originalModifier
				end)
			end
		end
		record.originalHead = nil
		record.originalTransparency = nil
		record.originalModifier = nil
		record.headRestored = false
	end

	local function ensureHead(character: any, record: any, humanoid: any, realHead: any, headVisible: boolean)
		if record.fakeHead and record.fakeHead.Parent ~= character then
			record.fakeHead = nil
			record.neck = nil
			record.weld = nil
			record.headRestored = false
		end
		if record.originalHead and record.originalHead.Parent ~= character then
			record.originalHead = nil
			record.originalTransparency = nil
			record.originalModifier = nil
			record.headRestored = false
		end
		if not record.headRestored then
			if realHead then
				if not headVisible then
					local okT, transparency = pcall(function()
						return realHead.Transparency
					end)
					local okM, modifier = pcall(function()
						return realHead.LocalTransparencyModifier
					end)
					record.originalHead = realHead
					record.originalTransparency = okT and transparency or 1
					record.originalModifier = okM and modifier or 0
					pcall(function()
						realHead.Transparency = 0
						realHead.LocalTransparencyModifier = 0
					end)
					record.headRestored = true
				end
			else
				local fake = buildFakeHead(character, record, humanoid)
				if fake then
					record.fakeHead = fake
					record.headRestored = true
				end
			end
		elseif record.originalHead then
			local originalHead = record.originalHead
			pcall(function()
				if (tonumber(originalHead.Transparency) or 0) > 0 then
					originalHead.Transparency = 0
				end
				if (tonumber(originalHead.LocalTransparencyModifier) or 0) > 0 then
					originalHead.LocalTransparencyModifier = 0
				end
			end)
		end
	end

	local function undoName(record: any, revert: boolean)
		if record.billboard then
			destroyInstance(record.billboard)
			record.billboard = nil
		end
		record.ui = nil
		if record.suppressed then
			local humanoid = record.humanoid
			if humanoid then
				local savedName = record.originalNameDistance
				local savedHealth = record.originalHealthDistance
				pcall(function()
					if revert then
						if savedName ~= nil then
							humanoid.NameDisplayDistance = savedName
						end
						if savedHealth ~= nil then
							humanoid.HealthDisplayDistance = savedHealth
						end
					else
						if savedName ~= nil and (tonumber(savedName) or 0) > 0 then
							humanoid.NameDisplayDistance = savedName
						elseif (tonumber(humanoid.NameDisplayDistance) or 0) <= 0 then
							humanoid.NameDisplayDistance = 100
						end
						if savedHealth ~= nil and (tonumber(savedHealth) or 0) > 0 then
							humanoid.HealthDisplayDistance = savedHealth
						elseif (tonumber(humanoid.HealthDisplayDistance) or 0) <= 0 then
							humanoid.HealthDisplayDistance = 100
						end
					end
				end)
			end
			record.suppressed = false
			record.originalNameDistance = nil
			record.originalHealthDistance = nil
		end
		record.nameRestored = false
	end

	local function ensureName(character: any, player: any, record: any, humanoid: any, realHead: any, alwaysOnTop: boolean)
		if record.billboard and record.billboard.Parent == nil then
			record.billboard = nil
			record.ui = nil
			record.nameRestored = false
		end
		local adornee: any = record.fakeHead
		if not adornee and record.originalHead and record.originalHead.Parent == character then
			adornee = record.originalHead
		end
		if not adornee and realHead and realHead.Parent == character then
			adornee = realHead
		end
		if not adornee then
			adornee = character:FindFirstChild("Head") or character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso") or character:FindFirstChild("HumanoidRootPart")
		end
		if not adornee then
			record.nameRestored = false
			return
		end
		if not record.billboard then
			local gui = createBillboard(record, player, adornee, alwaysOnTop)
			if gui then
				if not record.suppressed then
					record.originalNameDistance = humanoid.NameDisplayDistance
					record.originalHealthDistance = humanoid.HealthDisplayDistance
					record.suppressed = true
				end
				record.nameRestored = true
			end
		elseif record.billboard.Parent ~= adornee then
			pcall(function()
				record.billboard.Parent = adornee
				record.billboard.StudsOffset = Vector3.new(0, billboardOffsetY(adornee), 0)
			end)
		end
		if record.billboard then
			if record.suppressed then
				pcall(function()
					if (tonumber(humanoid.NameDisplayDistance) or 0) > 0 then
						humanoid.NameDisplayDistance = 0
					end
					if (tonumber(humanoid.HealthDisplayDistance) or 0) > 0 then
						humanoid.HealthDisplayDistance = 0
					end
				end)
			end
			updateBillboard(record, player, humanoid, alwaysOnTop)
		else
			record.nameRestored = false
		end
	end

	local function revealParts(character: any, record: any)
		if type(record.invisParts) ~= "table" then
			record.invisParts = {}
		end
		local ok, descendants = pcall(function()
			return character:GetDescendants()
		end)
		if not ok or type(descendants) ~= "table" then
			return
		end
		for _, value in ipairs(descendants) do
			if isBasePart(value) then
				local okT, transparency = pcall(function()
					return value.Transparency
				end)
				local okM, modifier = pcall(function()
					return value.LocalTransparencyModifier
				end)
				local t = okT and (tonumber(transparency) or 0) or 0
				local m = okM and (tonumber(modifier) or 0) or 0
				if t > 0 or m > 0 then
					if record.invisParts[value] == nil then
						record.invisParts[value] = {transparency = t, modifier = m}
					end
					pcall(function()
						value.Transparency = 0
						value.LocalTransparencyModifier = 0
					end)
				end
			end
		end
	end

	local function ensureHighlight(character: any, record: any)
		if record.highlight and record.highlight.Parent ~= nil then
			pcall(function()
				record.highlight.Adornee = character
			end)
			return
		end
		local ok, highlight = pcall(function()
			local created = Instance.new("Highlight")
			created.Name = "SigmaExtraOutline"
			created.Adornee = character
			created.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			created.FillColor = Color3.fromRGB(255, 45, 63)
			created.FillTransparency = 0.82
			created.OutlineColor = Color3.fromRGB(255, 92, 102)
			created.OutlineTransparency = 0.05
			created.Parent = character
			return created
		end)
		if ok and highlight then
			record.highlight = highlight
		end
	end

	local function undoInvis(record: any, restore: boolean)
		if type(record.invisParts) == "table" then
			for part in pairs(record.invisParts) do
				local saved = record.invisParts[part]
				if restore and saved and part.Parent ~= nil then
					pcall(function()
						part.Transparency = saved.transparency
						part.LocalTransparencyModifier = saved.modifier
					end)
				end
			end
		end
		record.invisParts = nil
		record.bodyHidden = false
		record.hiddenSpot = false
		if record.highlight then
			destroyInstance(record.highlight)
			record.highlight = nil
		end
	end

	local function ensureInvis(character: any, record: any, bodyFlag: boolean, spotFlag: boolean)
		if bodyFlag then
			record.bodyHidden = true
		end
		record.hiddenSpot = spotFlag == true
		if record.bodyHidden ~= true and record.hiddenSpot ~= true then
			undoInvis(record, true)
			return
		end
		if record.bodyHidden == true then
			revealParts(character, record)
		end
		ensureHighlight(character, record)
	end

	local function applyReveal(record: any)
		if type(record.invisParts) ~= "table" then
			return
		end
		for part in pairs(record.invisParts) do
			if part.Parent ~= nil then
				pcall(function()
					if (tonumber(part.Transparency) or 0) > 0 then
						part.Transparency = 0
					end
					if (tonumber(part.LocalTransparencyModifier) or 0) > 0 then
						part.LocalTransparencyModifier = 0
					end
				end)
			end
		end
	end

	local function pruneRecord(character: any, record: any)
		if record.fakeHead and record.fakeHead.Parent ~= character then
			record.fakeHead = nil
			record.neck = nil
			record.weld = nil
			record.headRestored = false
		end
		if record.originalHead and record.originalHead.Parent ~= character then
			record.originalHead = nil
			record.originalTransparency = nil
			record.originalModifier = nil
			record.headRestored = false
		end
		if record.billboard and record.billboard.Parent == nil then
			record.billboard = nil
			record.ui = nil
			record.nameRestored = false
		end
		if record.highlight and record.highlight.Parent == nil then
			record.highlight = nil
		end
	end

	local function dropRecord(character: any, revert: boolean)
		local record = records[character]
		if not record then
			return
		end
		records[character] = nil
		undoName(record, revert)
		undoHead(record, revert)
		undoInvis(record, revert)
	end

	local function cleanupAll(revert: boolean)
		for character in pairs(records) do
			dropRecord(character, revert)
		end
	end

	local function publish(force: boolean)
		local signature = (EXTRA.enabled == true and "1" or "0") .. "|" .. (EXTRA.invisEnabled == true and "1" or "0")
		if force or signature ~= lastState then
			lastState = signature
			pcall(function()
				EXTRA.refresh(EXTRA.stats())
			end)
		end
	end

	local function scanOnce()
		if unloaded then
			return
		end
		local playerList = collectPlayers()
		local seen: any = {}
		for _, player in ipairs(playerList) do
			local okCharacter, character = pcall(function()
				return player.Character
			end)
			if okCharacter and character and player ~= localPlayer and character ~= (localPlayer and localPlayer.Character) then
				local humanoid = aliveHumanoid(character)
				if humanoid then
					local record = records[character]
					if record and record.humanoid ~= humanoid then
						dropRecord(character, false)
						record = nil
					end
					if record then
						pruneRecord(character, record)
					end
					local realHead = findRealHead(character, record)
					local headVisible = headIsVisible(realHead)
					local nameHidden = nameLooksHidden(humanoid)
					if record and record.suppressed and record.bodyHidden ~= true and record.hiddenSpot ~= true then
						local okDist, distance = pcall(function()
							return humanoid.NameDisplayDistance
						end)
						if okDist and (tonumber(distance) or 0) > 0 then
							dropRecord(character, false)
							record = nil
							realHead = findRealHead(character, nil)
							headVisible = headIsVisible(realHead)
							nameHidden = nameLooksHidden(humanoid)
						end
					end
					local headFlag = false
					if EXTRA.enabled == true then
						headFlag = realHead == nil or (not headVisible and nameHidden)
						if record and record.headRestored then
							if record.fakeHead and record.fakeHead.Parent == character then
								headFlag = true
							elseif record.originalHead and record.originalHead.Parent == character and headIsVisible(record.originalHead) then
								headFlag = true
							end
						end
					end
					local invisFlag = false
					local spotFlag = false
					if EXTRA.invisEnabled == true then
						if bodyInvisible(character) then
							invisFlag = true
						end
					end
					if record and record.bodyHidden == true then
						invisFlag = true
					end
					if EXTRA.invisEnabled == true and invisFlag ~= true and not (record and record.bodyHidden == true) then
						spotFlag = characterOccluded(character)
					end
					local needed = headFlag or invisFlag or spotFlag
					if record and not needed then
						dropRecord(character, false)
						record = nil
					end
					if needed and not record then
						local display, userName = playerNames(player)
						record = {character = character, humanoid = humanoid, player = player, displayName = display, userName = userName}
						records[character] = record
					elseif record then
						local display, userName = playerNames(player)
						record.displayName = display
						record.userName = userName
					end
					if record then
						if headFlag and EXTRA.enabled == true then
							ensureHead(character, record, humanoid, realHead, headVisible)
						elseif record.headRestored then
							undoHead(record, true)
						end
						if EXTRA.invisEnabled == true and (invisFlag or spotFlag) then
							ensureInvis(character, record, invisFlag, spotFlag)
						elseif record.bodyHidden or record.hiddenSpot or record.highlight or record.invisParts then
							undoInvis(record, true)
						end
						local alwaysOnTop = record.bodyHidden == true or record.hiddenSpot == true
						if record.headRestored or record.bodyHidden or record.hiddenSpot or headFlag then
							ensureName(character, player, record, humanoid, realHead, alwaysOnTop)
						elseif record.billboard or record.suppressed then
							undoName(record, true)
						end
					end
					seen[character] = true
				end
			end
		end
		for character in pairs(records) do
			if not seen[character] then
				dropRecord(character, false)
			end
		end
		publish(false)
	end

	local okRender, renderSignal = pcall(function()
		return RunService.RenderStepped:Connect(function()
			if unloaded then
				return
			end
			for _, record in pairs(records) do
				if record.bodyHidden == true then
					applyReveal(record)
				end
			end
			pcall(updateTrackers)
		end)
	end)
	if okRender and renderSignal then
		renderConnection = renderSignal
	end

	EXTRA.setEnabled = function(enabled: any)
		EXTRA.enabled = enabled == true
		if unloaded then
			return
		end
		pcall(scanOnce)
		publish(true)
	end
	EXTRA.setInvisEnabled = function(enabled: any)
		EXTRA.invisEnabled = enabled == true
		if unloaded then
			return
		end
		pcall(scanOnce)
		publish(true)
	end
	EXTRA.scanNow = function()
		if unloaded then
			return
		end
		pcall(scanOnce)
		publish(true)
	end

	local function shutdownExtras()
		pcall(function()
			cleanupAll(true)
		end)
		if renderConnection then
			pcall(function()
				renderConnection:Disconnect()
			end)
			renderConnection = nil
		end
		if trackerGui then
			destroyInstance(trackerGui)
			trackerGui = nil
		end
		trackerMarkers = {}
	end

	local previousDestroy = guiCallbacks.destroy
	guiCallbacks.destroy = function()
		shutdownExtras()
		if type(previousDestroy) == "function" then
			pcall(previousDestroy)
		end
	end

	task.spawn(function()
		while not unloaded do
			pcall(scanOnce)
			task.wait(scanInterval)
		end
		shutdownExtras()
	end)
end)()

;(function()
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local VirtualInputManager = game:GetService("VirtualInputManager")
	local localPlayer = Players.LocalPlayer
	local scanRadius = 32
	local glueRadius = 3.5
	local glueHold = 0.4
	local attachWindow = 1.5
	local pushSpeed = 90
	local burstWindow = 1.0
	local burstFraction = 0.45
	local lowFraction = 0.12
	local teleportJump = 10
	local teleportRange = 6
	local jointInterval = 0.1
	local constraintInterval = 0.3
	local ownerInterval = 0.2
	local safeInterval = 1.0
	local graceTime = 1.0
	local spawnThreatRadius = 10
	local voidLimit = -100
	local flingLimit = 60
	local attackRange = 16
	local shortAnimTime = 2.5
	local ghosted: any = {}
	local watchedCharacter: any = nil
	local characterConnections: any = {}
	local blockSent = false
	local guardStopped = false
	local guardRender: any = nil
	local denyActive = false
	local denyCooldown = 0
	local attachUntil = 0
	local closeTimers: any = {}
	local damageEvents: any = {}
	local lastPositions: any = {}
	local lastJointScan = 0
	local lastConstraintScan = 0
	local lastOwnerClaim = 0
	local lastSafeScan = 0
	local safePosition: any = nil
	local ownParts: any = {}
	local bindTime = 0
	local baseWalkSpeed: any = nil
	local baseJumpPower: any = nil
	local baseJumpHeight: any = nil
	local playerWatch: any = {}
	local playerAddedSignal: any = nil
	local playerRemovedSignal: any = nil

	local function sendKey(keyCode: any, pressed: boolean)
		pcall(function()
			VirtualInputManager:SendKeyEvent(pressed, keyCode, false, game)
		end)
	end

	local function releaseBlock()
		if blockSent then
			blockSent = false
			sendKey(Enum.KeyCode.F, false)
		end
	end

	local function isBasePart(value: any): boolean
		if not value then
			return false
		end
		local ok, result = pcall(function()
			return value:IsA("BasePart")
		end)
		return ok and result == true
	end

	local function underAccessory(value: any): boolean
		local node: any = value
		while node do
			local ok, isAcc = pcall(function()
				return node:IsA("Accessory")
			end)
			if ok and isAcc then
				return true
			end
			node = node.Parent
		end
		return false
	end

	local function underTool(character: any, part: any): boolean
		local node: any = part.Parent
		while node and node ~= character do
			local ok, isTool = pcall(function()
				return node:IsA("Tool")
			end)
			if ok and isTool then
				return true
			end
			node = node.Parent
		end
		return false
	end

	local function ghostCharacter(character: any)
		if not character then
			return
		end
		local ok, descendants = pcall(function()
			return character:GetDescendants()
		end)
		if not ok or type(descendants) ~= "table" then
			return
		end
		for part in pairs(ghosted) do
			if part.Parent == nil then
				ghosted[part] = nil
			end
		end
		for _, part in ipairs(descendants) do
			if isBasePart(part) and not underTool(character, part) then
				if ghosted[part] == nil then
					ghosted[part] = {query = part.CanQuery ~= false, touch = part.CanTouch ~= false}
				end
				if part.CanTouch ~= false then
					pcall(function()
						part.CanTouch = false
					end)
				end
				if part.CanQuery ~= false then
					pcall(function()
						part.CanQuery = false
					end)
				end
			end
		end
	end

	local function unghostAll()
		for part, saved in pairs(ghosted) do
			pcall(function()
				if part.Parent ~= nil then
					part.CanTouch = saved.touch
					part.CanQuery = saved.query
				end
			end)
		end
		ghosted = {}
	end

	local function cutForeignJoints(character: any, now: number)
		if now - lastJointScan < jointInterval then
			return
		end
		lastJointScan = now
		local mine: any = {}
		local okDesc, descendants = pcall(function()
			return character:GetDescendants()
		end)
		if not okDesc or type(descendants) ~= "table" then
			return
		end
		for _, descendant in ipairs(descendants) do
			if isBasePart(descendant) then
				mine[descendant] = true
			end
		end
		for part in pairs(mine) do
			local okConn, connected = pcall(function()
				return part:GetConnectedParts(false)
			end)
			if okConn and connected then
				for _, other in ipairs(connected) do
					if not mine[other] then
						local okJ, joints = pcall(function()
							return part:GetJoints()
						end)
						if okJ and joints then
							for _, joint in ipairs(joints) do
								pcall(function()
									joint:Destroy()
								end)
							end
						end
					end
				end
			end
		end
	end

	local function cutForeignConstraints(character: any, now: number)
		if now - lastConstraintScan < constraintInterval then
			return
		end
		lastConstraintScan = now
		local okDesc, descendants = pcall(function()
			return character:GetDescendants()
		end)
		if not okDesc or type(descendants) ~= "table" then
			return
		end
		local mine: any = {}
		for _, descendant in ipairs(descendants) do
			if isBasePart(descendant) then
				mine[descendant] = true
			end
		end
		local roots = {character, workspace}
		for _, root in ipairs(roots) do
			local okList, list = pcall(function()
				return root:GetDescendants()
			end)
			if okList and type(list) == "table" then
				for _, item in ipairs(list) do
					local okC, isConstraint = pcall(function()
						return item:IsA("Constraint") or item:IsA("BodyMover")
					end)
					if okC and isConstraint then
						local att0 = item.Attachment0
						local att1 = item.Attachment1
						local part0 = att0 and att0.Parent
						local part1 = att1 and att1.Parent
						local inside0 = part0 and mine[part0] == true
						local inside1 = part1 and mine[part1] == true
						if inside0 ~= inside1 then
							pcall(function()
								item:Destroy()
							end)
						end
					end
				end
			end
		end
	end

	local function onDescendantAdded(descendant: any)
		if guardStopped or unloaded then
			return
		end
		if EXTRA.guardEnabled ~= true then
			return
		end
		if os.clock() - bindTime < graceTime then
			return
		end
		local ok, isForeign = pcall(function()
			if descendant:IsA("JointInstance") then
				return true
			end
			if descendant:IsA("Constraint") then
				return true
			end
			if descendant:IsA("BodyMover") then
				return true
			end
			if descendant:IsA("Tool") then
				return true
			end
			if descendant:IsA("BasePart") and not underAccessory(descendant) then
				return ownParts[descendant] ~= true
			end
			return false
		end)
		if ok and isForeign then
			pcall(function()
				descendant:Destroy()
			end)
		end
	end

	local function updateTeleport(myPos: any, now: number)
		local okList, list = pcall(function()
			return Players:GetPlayers()
		end)
		if not okList or type(list) ~= "table" then
			return
		end
		for _, other in ipairs(list) do
			if other ~= localPlayer then
				local oc = other.Character
				local oroot = oc and oc:FindFirstChild("HumanoidRootPart")
				if isBasePart(oroot) then
					local okP, pos = pcall(function()
						return oroot.Position
					end)
					if okP and pos then
						local previous = lastPositions[other]
						lastPositions[other] = {pos = pos, time = now}
						if previous and now - previous.time < 0.35 then
							local jump = (pos - previous.pos).Magnitude
							if jump > teleportJump and (pos - myPos).Magnitude < teleportRange then
								attachUntil = now + attachWindow
							end
						end
					end
				end
			end
		end
	end

	local function claimOwnership(root: any, now: number)
		if now - lastOwnerClaim < ownerInterval then
			return
		end
		lastOwnerClaim = now
		pcall(function()
			if not root.Anchored then
				root:SetNetworkOwner(localPlayer)
			end
		end)
	end

	local function releaseAnchor(root: any)
		pcall(function()
			if root.Anchored then
				root.Anchored = false
			end
		end)
	end

	local function clearForcedStates(humanoid: any)
		pcall(function()
			if humanoid.PlatformStand then
				humanoid.PlatformStand = false
			end
		end)
		pcall(function()
			if humanoid.Sit then
				humanoid.Sit = false
			end
		end)
	end

	local function killFling(root: any)
		pcall(function()
			local angular = root.AssemblyAngularVelocity
			if angular.Magnitude > flingLimit then
				root.AssemblyAngularVelocity = Vector3.zero
			end
		end)
	end

	local function trackSafePosition(root: any, now: number)
		if now - lastSafeScan < safeInterval then
			return
		end
		lastSafeScan = now
		pcall(function()
			local position = root.Position
			if position.Y > voidLimit then
				safePosition = position
			end
		end)
	end

	local function rescueFromVoid(root: any)
		if not safePosition then
			return
		end
		pcall(function()
			if root.Position.Y < voidLimit then
				root.CFrame = CFrame.new(safePosition)
			end
		end)
	end

	local function restoreMovement(humanoid: any)
		pcall(function()
			if baseWalkSpeed and humanoid.WalkSpeed ~= baseWalkSpeed then
				humanoid.WalkSpeed = baseWalkSpeed
			end
		end)
		pcall(function()
			if baseJumpPower and humanoid.JumpPower ~= baseJumpPower then
				humanoid.JumpPower = baseJumpPower
			end
		end)
		pcall(function()
			if baseJumpHeight and humanoid.JumpHeight ~= baseJumpHeight then
				humanoid.JumpHeight = baseJumpHeight
			end
		end)
	end

	local function forceGetUp(humanoid: any)
		pcall(function()
			local state = humanoid:GetState()
			if state == Enum.HumanoidStateType.FallingDown or state == Enum.HumanoidStateType.Ragdoll then
				humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
			end
		end)
	end

	local function preArmSpawn(character: any)
		local root = character:FindFirstChild("HumanoidRootPart")
		if not isBasePart(root) then
			return
		end
		local okP, myPos = pcall(function()
			return root.Position
		end)
		if not okP or not myPos then
			return
		end
		local okList, list = pcall(function()
			return Players:GetPlayers()
		end)
		if not okList or type(list) ~= "table" then
			return
		end
		for _, other in ipairs(list) do
			if other ~= localPlayer then
				local oc = other.Character
				local oroot = oc and oc:FindFirstChild("HumanoidRootPart")
				if isBasePart(oroot) then
					local okO, otherPos = pcall(function()
						return oroot.Position
					end)
					if okO and otherPos and (otherPos - myPos).Magnitude < spawnThreatRadius then
						attachUntil = os.clock() + attachWindow
						return
					end
				end
			end
		end
	end

	local function myPlayingAnimations(): any
		local set: any = {}
		local character = localPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
		if not animator then
			return set
		end
		local ok, tracks = pcall(function()
			return animator:GetPlayingAnimationTracks()
		end)
		if not ok or type(tracks) ~= "table" then
			return set
		end
		for _, track in ipairs(tracks) do
			local okA, anim = pcall(function()
				return track.Animation
			end)
			if okA and anim then
				set[anim.AnimationId] = true
			end
		end
		return set
	end

	local function armFrom(other: any, push: boolean)
		if guardStopped or unloaded then
			return
		end
		if EXTRA.guardEnabled ~= true then
			return
		end
		local character = localPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local oc = other.Character
		local oroot = oc and oc:FindFirstChild("HumanoidRootPart")
		if not isBasePart(root) or not isBasePart(oroot) then
			return
		end
		local okP, myPos = pcall(function()
			return root.Position
		end)
		local okO, otherPos = pcall(function()
			return oroot.Position
		end)
		if not okP or not okO then
			return
		end
		local delta = otherPos - myPos
		local distance = delta.Magnitude
		if distance > attackRange then
			return
		end
		attachUntil = os.clock() + attachWindow
		if not push then
			return
		end
		local flat = Vector3.new(delta.X, 0, delta.Z)
		if flat.Magnitude > 0.05 then
			local dir = -flat.Unit
			pcall(function()
				if root.Anchored then
					return
				end
				root.AssemblyLinearVelocity = Vector3.new(dir.X * pushSpeed, 0, dir.Z * pushSpeed)
			end)
		end
		if not blockSent then
			blockSent = true
			sendKey(Enum.KeyCode.F, true)
		end
	end

	local function unwatchPlayer(other: any)
		local connections = playerWatch[other]
		if not connections then
			return
		end
		for _, connection in ipairs(connections) do
			pcall(function()
				connection:Disconnect()
			end)
		end
		playerWatch[other] = nil
	end

	local function watchPlayer(other: any)
		unwatchPlayer(other)
		local connections: any = {}
		local function bindCharacter(character: any)
			if guardStopped or unloaded then
				return
			end
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if not humanoid then
				return
			end
			local animator = humanoid:FindFirstChildOfClass("Animator")
			if animator then
				local okAnim, animSignal = pcall(function()
					return animator.AnimationPlayed:Connect(function(track: any)
						if guardStopped or unloaded or EXTRA.guardEnabled ~= true then
							return
						end
						local okA, anim = pcall(function()
							return track.Animation
						end)
						if not okA or not anim then
							return
						end
						local okL, length = pcall(function()
							return anim.Length
						end)
						if okL and tonumber(length) and tonumber(length) > shortAnimTime then
							return
						end
						local mine = myPlayingAnimations()
						if mine[anim.AnimationId] then
							return
						end
						armFrom(other, false)
					end)
				end)
				if okAnim and animSignal then
					table.insert(connections, animSignal)
				end
			else
				task.delay(0.5, function()
					if guardStopped or unloaded then
						return
					end
					local retryAnimator = humanoid:FindFirstChildOfClass("Animator")
					if retryAnimator then
						local okRetry, retrySignal = pcall(function()
							return retryAnimator.AnimationPlayed:Connect(function(track: any)
								if guardStopped or unloaded or EXTRA.guardEnabled ~= true then
									return
								end
								local okA, anim = pcall(function()
									return track.Animation
								end)
								if not okA or not anim then
									return
								end
								local okL, length = pcall(function()
									return anim.Length
								end)
								if okL and tonumber(length) and tonumber(length) > shortAnimTime then
									return
								end
								local mine = myPlayingAnimations()
								if mine[anim.AnimationId] then
									return
								end
								armFrom(other, false)
							end)
						end)
						if okRetry and retrySignal then
							table.insert(connections, retrySignal)
						end
					end
				end)
			end
			local okTool, toolSignal = pcall(function()
				return character.ChildAdded:Connect(function(child: any)
					if guardStopped or unloaded or EXTRA.guardEnabled ~= true then
						return
					end
					local okIsTool, isTool = pcall(function()
						return child:IsA("Tool")
					end)
					if okIsTool and isTool then
						armFrom(other, true)
					end
				end)
			end)
			if okTool and toolSignal then
				table.insert(connections, toolSignal)
			end
		end
		local character = other.Character
		if character then
			bindCharacter(character)
		end
		local okChar, charSignal = pcall(function()
			return other.CharacterAdded:Connect(function(character: any)
				task.wait(0.2)
				bindCharacter(character)
			end)
		end)
		if okChar and charSignal then
			table.insert(connections, charSignal)
		end
		playerWatch[other] = connections
	end

	local function unwatchAll()
		for other in pairs(playerWatch) do
			unwatchPlayer(other)
		end
		playerWatch = {}
	end

	local function watchAll()
		local okList, list = pcall(function()
			return Players:GetPlayers()
		end)
		if okList and type(list) == "table" then
			for _, other in ipairs(list) do
				if other ~= localPlayer then
					watchPlayer(other)
				end
			end
		end
		local okAdded, addedSignal = pcall(function()
			return Players.PlayerAdded:Connect(function(other: any)
				if other ~= localPlayer then
					watchPlayer(other)
				end
			end)
		end)
		if okAdded and addedSignal then
			playerAddedSignal = addedSignal
		end
		local okRemoved, removedSignal = pcall(function()
			return Players.PlayerRemoving:Connect(function(other: any)
				unwatchPlayer(other)
			end)
		end)
		if okRemoved and removedSignal then
			playerRemovedSignal = removedSignal
		end
	end

	local function denyKill(humanoid: any)
		if denyActive then
			return
		end
		local now = os.clock()
		if now - denyCooldown < 0.6 then
			return
		end
		denyCooldown = now
		denyActive = true
		pcall(function()
			humanoid.Health = 0
		end)
		task.delay(0.6, function()
			denyActive = false
		end)
	end

	local function bindCharacter(character: any)
		for _, connection in ipairs(characterConnections) do
			pcall(function()
				connection:Disconnect()
			end)
		end
		characterConnections = {}
		denyActive = false
		denyCooldown = 0
		attachUntil = 0
		closeTimers = {}
		damageEvents = {}
		lastPositions = {}
		lastJointScan = 0
		lastConstraintScan = 0
		lastOwnerClaim = 0
		lastSafeScan = 0
		safePosition = nil
		ownParts = {}
		baseWalkSpeed = nil
		baseJumpPower = nil
		baseJumpHeight = nil
		bindTime = os.clock()
		if not character then
			return
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return
		end
		baseWalkSpeed = humanoid.WalkSpeed
		baseJumpPower = humanoid.JumpPower
		baseJumpHeight = humanoid.JumpHeight
		local okDesc, descendants = pcall(function()
			return character:GetDescendants()
		end)
		if okDesc and type(descendants) == "table" then
			for _, descendant in ipairs(descendants) do
				if isBasePart(descendant) then
					ownParts[descendant] = true
				end
			end
		end
		local okAdded, addedSignal = pcall(function()
			return character.DescendantAdded:Connect(onDescendantAdded)
		end)
		if okAdded and addedSignal then
			table.insert(characterConnections, addedSignal)
		end
		preArmSpawn(character)
		local previous = tonumber(humanoid.Health) or 100
		local ok, connection = pcall(function()
			return humanoid.HealthChanged:Connect(function(health: number)
				if guardStopped or unloaded then
					return
				end
				local delta = previous - health
				previous = health
				if EXTRA.guardEnabled ~= true then
					return
				end
				if delta <= 0.05 then
					return
				end
				local now = os.clock()
				table.insert(damageEvents, {time = now, amount = delta})
				for index = #damageEvents, 1, -1 do
					if now - damageEvents[index].time > burstWindow then
						table.remove(damageEvents, index)
					end
				end
				local total = 0
				for _, event in ipairs(damageEvents) do
					total = total + event.amount
				end
				local maxHealth = tonumber(humanoid.MaxHealth) or 100
				local glued = now < attachUntil
				local burst = total >= maxHealth * burstFraction
				local danger = health <= maxHealth * lowFraction
				if glued or burst or danger then
					denyKill(humanoid)
				end
			end)
		end)
		if ok and connection then
			table.insert(characterConnections, connection)
		end
	end

	local function scanThreat(character: any, myPos: any): any
		local best: any = nil
		local bestDistance = math.huge
		local okList, list = pcall(function()
			return Players:GetPlayers()
		end)
		if not okList or type(list) ~= "table" then
			return nil
		end
		for _, other in ipairs(list) do
			if other ~= localPlayer then
				local oc = other.Character
				if oc and oc ~= character then
					local oroot = oc:FindFirstChild("HumanoidRootPart")
					local ohum = oc:FindFirstChildOfClass("Humanoid")
					if isBasePart(oroot) and ohum then
						local okH, health = pcall(function()
							return ohum.Health
						end)
						if okH and (tonumber(health) or 0) > 0 then
							local okP, otherPos = pcall(function()
								return oroot.Position
							end)
							if okP and otherPos then
								local delta = otherPos - myPos
								local total = delta.Magnitude
								if total < scanRadius and total < bestDistance then
									bestDistance = total
									best = {
										player = other,
										position = otherPos,
										distance = total,
										dy = delta.Y,
										flat = Vector3.new(delta.X, 0, delta.Z),
									}
								end
							end
						end
					end
				end
			end
		end
		return best
	end

	local function updateGlue(threat: any, now: number)
		for player in pairs(closeTimers) do
			if not threat or threat.player ~= player or threat.distance > glueRadius then
				closeTimers[player] = nil
			end
		end
		if threat and threat.distance <= glueRadius then
			local first = closeTimers[threat.player]
			if not first then
				closeTimers[threat.player] = now
			elseif now - first >= glueHold then
				attachUntil = now + attachWindow
			end
		end
	end

	local function shouldPush(threat: any, now: number): boolean
		if threat.distance < 2.5 then
			return true
		end
		local first = closeTimers[threat.player]
		if first and now - first >= 0.3 then
			return true
		end
		return false
	end

	local function pushAway(threat: any, root: any)
		local dir = -threat.flat
		if dir.Magnitude < 0.05 then
			dir = Vector3.new(1, 0, 0)
		end
		dir = dir.Unit
		pcall(function()
			if root.Anchored then
				return
			end
			local velocity = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(dir.X * pushSpeed, math.max(velocity.Y, 0), dir.Z * pushSpeed)
		end)
	end

	local function faceThreat(threat: any, root: any, myPos: any)
		pcall(function()
			root.CFrame = CFrame.lookAt(myPos, Vector3.new(threat.position.X, myPos.Y, threat.position.Z))
		end)
	end

	local function stopGuard()
		releaseBlock()
		unghostAll()
		for _, connection in ipairs(characterConnections) do
			pcall(function()
				connection:Disconnect()
			end)
		end
		characterConnections = {}
		denyActive = false
		attachUntil = 0
		closeTimers = {}
		damageEvents = {}
		lastPositions = {}
		ownParts = {}
		safePosition = nil
		unwatchAll()
		if playerAddedSignal then
			pcall(function()
				playerAddedSignal:Disconnect()
			end)
			playerAddedSignal = nil
		end
		if playerRemovedSignal then
			pcall(function()
				playerRemovedSignal:Disconnect()
			end)
			playerRemovedSignal = nil
		end
	end

	local okRender, renderSignal = pcall(function()
		return RunService.Heartbeat:Connect(function()
			if guardStopped or unloaded then
				return
			end
			if EXTRA.guardEnabled ~= true then
				releaseBlock()
				return
			end
			local character = localPlayer.Character
			if character ~= watchedCharacter then
				unghostAll()
				watchedCharacter = character
				bindCharacter(character)
				releaseBlock()
			end
			if not character then
				releaseBlock()
				return
			end
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			local root = character:FindFirstChild("HumanoidRootPart")
			if not isBasePart(root) or not humanoid then
				releaseBlock()
				return
			end
			local okHealth, health = pcall(function()
				return humanoid.Health
			end)
			if not okHealth or (tonumber(health) or 0) <= 0 then
				releaseBlock()
				return
			end
			local now = os.clock()
			pcall(ghostCharacter, character)
			pcall(cutForeignJoints, character, now)
			pcall(cutForeignConstraints, character, now)
			pcall(claimOwnership, root, now)
			pcall(releaseAnchor, root)
			pcall(clearForcedStates, humanoid)
			pcall(killFling, root)
			pcall(trackSafePosition, root, now)
			pcall(rescueFromVoid, root)
			pcall(restoreMovement, humanoid)
			pcall(forceGetUp, humanoid)
			local okPos, myPos = pcall(function()
				return root.Position
			end)
			if not okPos or not myPos then
				releaseBlock()
				return
			end
			updateTeleport(myPos, now)
			local threat = scanThreat(character, myPos)
			updateGlue(threat, now)
			if not threat then
				releaseBlock()
				return
			end
			if shouldPush(threat, now) then
				pushAway(threat, root)
			end
			if threat.distance < attackRange then
				faceThreat(threat, root, myPos)
				if not blockSent then
					blockSent = true
					sendKey(Enum.KeyCode.F, true)
				end
			else
				releaseBlock()
			end
		end)
	end)
	if okRender and renderSignal then
		guardRender = renderSignal
	end

	EXTRA.setGuardEnabled = function(enabled: any)
		EXTRA.guardEnabled = enabled == true
		if EXTRA.guardEnabled ~= true then
			stopGuard()
		else
			watchAll()
		end
		pcall(function()
			EXTRA.refresh(EXTRA.stats())
		end)
	end

	local function shutdownGuard()
		guardStopped = true
		stopGuard()
		if guardRender then
			pcall(function()
				guardRender:Disconnect()
			end)
			guardRender = nil
		end
	end

	local previousDestroy = guiCallbacks.destroy
	guiCallbacks.destroy = function()
		shutdownGuard()
		if type(previousDestroy) == "function" then
			pcall(previousDestroy)
		end
	end

	if EXTRA.guardEnabled == true then
		watchAll()
	end

	task.spawn(function()
		while not unloaded do
			task.wait(0.5)
		end
		shutdownGuard()
	end)
end)()
