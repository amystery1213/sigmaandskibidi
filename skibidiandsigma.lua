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
pcall(function()
	local statsService: any = Stats
	PingStat = statsService.PerformanceStats.Ping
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

local function pingMilliseconds()
	if not PingStat then
		return lastPing
	end
	local ok, value = pcall(function()
		return PingStat:GetValue()
	end)
	if ok and type(value) == "number" then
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
	CounterM1Delay = 0.62,
	CounterM1Jitter = 0.08,
	M1HoldTime = 0.12,
	CounterM1MinInterval = 1.1,
	GuyStunDuration = 1.15,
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
local keybindTarget: any = nil

local function keyLabel(key: any)
	if not key then
		return "E"
	end
	local name = tostring(key.Name or key)
	if name == "RightControl" then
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
	local ok = pcall(function()
		VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
	end)
	if ok then
		return true
	end
	if type(mouse1press) == "function" then
		local fallbackOk = pcall(mouse1press)
		if fallbackOk then
			return true
		end
	end
	return false
end

local function releaseMouse()
	local ok = pcall(function()
		VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0)
	end)
	if ok then
		return true
	end
	if type(mouse1release) == "function" then
		local fallbackOk = pcall(mouse1release)
		if fallbackOk then
			return true
		end
	end
	return false
end
local MOTION_WINDOW = 0.12
local MOTION_KEEP = 0.4
local MIN_SPAN = 0.03
local MAX_TURN_RATE = 8
local MAX_TURN = 1.5

local motion: any = {}
local dashAt: any = {}
local decisions: any = {}

local function frameYaw(frame: any)
	local look = frame.LookVector
	return math.atan2(-look.X, -look.Z)
end

local function wrapAngle(angle: any)
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

local function trackMotion()
	local now = os.clock()
	for _, model in ipairs(collectCharacters()) do
		local root = rootOf(model)
		if root then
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
local watchedCharacters: any = {}

local function connectThreat(signal: any, callback: any)
	if not threatHandlers then
		return
	end
	local connection: any = signal:Connect(callback)
	table.insert(threatConnections, connection)
end

local function isDashAttribute(name: any)
	return name == FORWARD_DASH_ATTRIBUTE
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
			connectThreat(player.CharacterAdded, watchCharacter)
		end
	end)
	connectThreat(workspace.ChildAdded, function(child: any)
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
local releaseAt = 0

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

local function canRetry(character: any)
	if not character then
		return false
	end
	if character:GetAttribute("Blocking") or userHoldsBlock() then
		return false
	end
	return canAct(character)
end

local function press(remote: any)
	pcall(function()
		remote:FireServer({Tick = 1, Goal = "KeyPress", Key = BLOCK_KEY, MousePos = Mouse.Hit})
	end)
end

local function releaseKey()
	pressed = false
	if userHoldsBlock() then
		return false
	end
	local remote: any = communicate()
	if remote then
		pcall(function()
			remote:FireServer({Goal = "KeyRelease", Key = BLOCK_KEY, Tick = 1})
		end)
	end
	return true
end

function block.hold(seconds: any)
	local character = LocalPlayer.Character
	local remote = communicate()
	if not remote or not character then
		return false
	end
	releaseAt = math.max(releaseAt, os.clock() + seconds)
	if pressed or character:GetAttribute("Blocking") or userHoldsBlock() then
		return true
	end
	if not canAct(character) then
		return false
	end
	pressed = true
	press(remote)
	return true
end

function block.release()
	if pressed then
		releaseKey()
	end
end

function block.cancel()
	if pressed then
		releaseKey()
	end
end

local blockConnection = RunService.Heartbeat:Connect(function()
	if not pressed then
		return
	end
	if os.clock() >= releaseAt then
		block.release()
		return
	end
	local remote = communicate()
	if remote and canRetry(LocalPlayer.Character) then
		press(remote)
	end
end)

function block.stop()
	blockConnection:Disconnect()
	if pressed then
		releaseKey()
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
	local startedAt = os.clock()
	local expected = track.Length / math.max(track.Speed, 0.01)
	track.Stopped:Once(function()
		holds[token] = nil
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
local lastCounterSentAt = 0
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
	destroy = function() end,
	toggleGui = function() end,
}
local chainReason: any = "Ready"
local statusHoldUntil = 0
local statusHoldText: any = nil
local unloaded = false
local HIT_ARM_WINDOW = 0.45

local function refreshStatus()
	local label = guiStatusLabel
	if not label or not label.Parent then
		return
	end
	local now = os.clock()
	if statusHoldText and now < statusHoldUntil then
		label.Text = statusHoldText
	else
		statusHoldText = nil
		statusHoldUntil = 0
		label.Text = chainReason
	end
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

local function sendCounterM1(attacker: any)
	if not autoEnabled or not chainArmed then
		return false
	end
	local now = os.clock()
	if now - lastCounterSentAt < CONFIG.CounterM1MinInterval then
		return false
	end
	if not isAlive(lockedGuy) then
		return false
	end
	lastCounterSentAt = now
	if not attacker or not isAlive(attacker) then
		attacker = currentFriend() or lockedGuy
	end
	if CONFIG.Mode == "Camera" and attacker then
		rotation.track(attacker, 0.5)
	end
	dispatchM1()
	return true
end

local function scheduleCounterM1(attacker: any)
	if not autoEnabled or not chainArmed then
		return
	end
	local jitter = CONFIG.CounterM1Jitter or 0
	local delay = math.max(CONFIG.CounterM1Delay or 0.62, 0) + math.random() * math.max(jitter, 0)
	counterToken = counterToken + 1
	local token = counterToken
	task.delay(delay, function()
		if token ~= counterToken then
			return
		end
		if not autoEnabled or not chainArmed then
			return
		end
		local target = attacker
		if not target or not isAlive(target) then
			target = currentFriend()
		end
		sendCounterM1(target)
	end)
end

local function handleReaction()
	local now = os.clock()
	if now - lastReactionHandled < 0.42 then
		return
	end
	lastReactionHandled = now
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
	scheduleCounterM1(attacker)
end
local function breakChain(reason: any)
	if not chainArmed then
		return
	end
	chainArmed = false
	local previousGuy = lockedGuy
	lockedGuy = nil
	lastBlockTarget = nil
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
	watchInterrupt(track, endsAt)
	if CONFIG.Mode == "Camera" then
		rotation.track(character, 0.5)
	end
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
		if now > guyStunUntil then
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

local function unload()
	if unloaded then
		return
	end
	unloaded = true
	chainArmed = false
	lockedGuy = nil
	table.clear(frontSet)
	table.clear(pendingGuyHit)
	table.clear(lastHealth)
	counterToken = counterToken + 1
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
end

keybindConnection = UserInputService.InputBegan:Connect(function(input: any, processed: any)
	if not input or unloaded then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end
	local key = input.KeyCode
	if keybindChanging then
		if key == Enum.KeyCode.Escape then
			keybindChanging = false
			keybindTarget = nil
			pcall(function()
				guiCallbacks.refreshKeycap()
			end)
			return
		end
		if not isAcceptableKey(key) then
			return
		end
		if keybindTarget == "gui" then
			GuiToggleKey = key
			getgenv().sigmaandskibidi_gui_keybind = key
		else
			ToggleKey = key
			getgenv().sigmaandskibidi_keybind = key
		end
		keybindChanging = false
		keybindTarget = nil
		pcall(function()
			guiCallbacks.refreshKeycap()
		end)
		return
	end
	if processed then
		return
	end
	if key == ToggleKey then
		setAutoEnabled(not autoEnabled)
	elseif key == GuiToggleKey then
		pcall(function()
			guiCallbacks.toggleGui()
		end)
	end
end)

getgenv().sigmaandskibidi_enabled = false
getgenv().sigmaandskibidi_keybind = ToggleKey
getgenv().sigmaandskibidi_gui_keybind = GuiToggleKey

rotation.setMode(CONFIG.Mode)

bindLocalCharacter(LocalPlayer.Character)
playerCharacterConnection = LocalPlayer.CharacterAdded:Connect(function(character: any)
	bindLocalCharacter(character)
	breakChain("respawned")
end)

threats.start({onThreat = onThreatHandler})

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
	isEnabled = function()
		return autoEnabled
	end,
	isArmed = function()
		return chainArmed
	end,
	unload = unload,
}
getgenv().sigmaandskibidi = api
local AVATAR_OWNER_B64 = [[iVBORw0KGgoAAAANSUhEUgAAAFAAAABQCAYAAACOEfKtAAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAACcDSURBVHherdznl2ZF1Tbw+ewHl/4D6lp+fFw+hmXOOWcRc0YwgYAiKphQEAmSlaAISs4IkmZgBmZgcmZgUs909/T0dLh7cgQ87/7te3b3maYHedZ6N6vm1F2nTlXtq669a1ed00zrdDo9W7duHRsZGR0bHNwytmXLllZ+eGx4eCTzyqQtW4bGRkc7Y0NDw2ObNw9mXh15ZeoODg5F3e5zyrttDUXePb/VHYlnR/P57dt3jG3dun1sbGxrXHfk7+3bt4/t2rUnf7u3c+fOsRhrtCt1xzc83B1Td3wjB/sYjHpj43l1jEs97Xf103cn8+7luKNu6Wh8w8N0H852XDdtGhgbGNgc+ZGsr48Yfs+0//znP7uakAMHnnJJOXDgwMFc08T9vD799NN5nSzt8qrblYn8oeUTsn///uwrBtjEwJtQsHnssXnNv/99T3PHHXc01157fXP33XdFurtZsmRps337tsO21S5vj/+ppyb0ao/1mWf++/hKnnnmmYO57phLdu/evXPajh07xqpw7969mUjM+PiDlTeYeCjL5IMlmd+zZ894ufy+ffvG86XArl05TzmAdevWBVCPNXfeeWdz9dVXN+ecc07zhz/8ofnlL3/ZHHfcj5qjjjqq+drXvtZ85Stfab785S83X/rSl5ovfOELzTe/+c3md7/7XXPzzTc3K1asyPaI/mp8+iTAKl1cC9T2+IypQN22rTs5UmCS7Xmmxq0eHAhd/Y66nWnR2JgfFDMAVx24KlemoSqTr7L6PTlVW5UMxsABd9999zU33nhjAvf3v/+9ueKKK5oLL7ywOf3005uf/vSnCeAxxxyTYBWIEgC/+MUvNJ/97GebT37yk81Xv/rVBH3BggXjgLTHW323x1w6tHXxjKsyV8m9SvW7rvSQB3T87jDhMZ23Z67NshqcsqlmVDmANKgNV89VXcJE58+f39xzzz1hnv9ubrvttgTxqquuai677LJk4K9//evmhBNOaL73ve813/rWt8ZB+/znP98ceeSRzec+97m8SlX26U9/Ouv8/ve/TyCNg+ibHqTG5Hfp2B6ffJUrK33lAVZ59UgxlYTunWnxz1h17IF6qDpu59uD8EwBrdMaULtj9YeGhppHH320mTVrVvPwww83DzzwQHPrrbc2//jHPxK8P/3pT82pp56a4DHdL37xi+Ms+9jHPtZ89KMfbT7xiU80n/rUpxIwefc+85nPNEccccQ4kNiqPf0R422DUQDItye/gC7z9Jy8q3pVXlZESr+o05kWlcaqssZ0pIKr31Ve4FZZ1an7kgErk7RJmTlz5jSLFi1KhvB7jzzySDN9+vRkIyCvv/765q9//WsC+Zvf/KY5/vjj03wBA8APfOADzXve857mHe94R17f/e535/VDH/pQ85GPfCTBAzrGeoYbWL58eSpIaeMrXdpjlndtp7o/VZ0qLx1J3O9Mi04SQLPh6mZ7Bop9nKl8zYSZrOeUSeWU5SNESOA4e2nJkiX5e+7cuQkqNgKSTyyzvummm5p//vOfzZVXXtlcfPHFuWD84he/aI499tjmG9/4RjLz/e9/f/P2t7+9ede73pVAfvjDH052Mmt+EZh86NKlS1NJ4zQe46KXPGDaeeOWVwYgetGxnYeFfC0wJMo708RbbhIN6bDyJZUHrgZIDYh4RieV5ycWL16coD3++OPJCHllmAhAJj1jxowEUJgibOEXr7nmmvSNl156afOXv/wlr9L555+fi8avfvWrNPevf/3racIf//jHk43Mmj9Uzpx/8IMfZH/E2ABV+dJRFFFsihgzr0BS7upeW/fKF9kiTSwi1ShgCgzAtmehBqGBAl25GVFHOVm5cmWzcOHCZB7wsIEyyjBv5syZme6///7m3nvvbe66667m9ttvH2cg4KTLL788rxdddFGauMXmj3/8Y67Yv/3tb3PhOemkk5qjjz46Qx2AYiAXAEhAFxONr3Qx9tIXMKVvmWfVLdbJw0X+WQyMHwlgPegmoPyWL5PUmOS3e5Vvl0kDAwO54mJeG0AMtJhgHfY99NBDyT6+8F//+te4CWOasIZfFOIA8ZJLLsnyc889tznzzDPTtPlL6bTTThtP/B/mWcmZ8Xe+851kbGxBUuHSkX4AlFdWYNKFrgWaen6rU1gUmAfrd6aFGY6pQMyECoR5aoigrrwHa7bki9I60rnrvHnzEqwCrsBjug8++OA4AwFZYY2AGgOZ7tlnn91ccMEFCRwQrax//vOfswwDAShswcACUVIG2AL3Zz/7WfOTn/yk+eEPf9j87W9/y/ERYJWOxl+6czsEUP/NhOlJos6hiwhRsXYYOq2Z8nDNlLrVCErXILAOy8pkJQsH0wUaAF2FMoCT+D8MtLsA3nnnnZfME2RTXAIiVjJjdYDIjCWAYd8ZZ5yRILbLJWYuTHriiSdyzAVMEYGOdFCONKVvMVBeXYSRr7ok6nemRWMJoEY15upBeQ/V73aqujpxNWtbt27NEAXTAObKlDFSwrZiH78HPCYsD0Q7E+AATmjjt4SFFhEMZMJ8ILCA1mac31jpNyABV6b985//PFf20qmtp1S6FGhALB1L33rOb/VgFvnOtKicABIPquA3lgFGXnmBWTMkb2bkpWXLlqVfE+tJwhVXjAQSEwXULbfckqxqLw4YgyWAOfHEEzMWZH4AKZPGzAIQKHyb+2XKACvQlMmXeWtb/Z6ennEgjNn46UFKF/dL97aOftOdFAaRJlbhMmGNV3hSs0Hcb+fdI2bDwiEMqcWBqWKXheHaa68dZ5GYDkB2HOI6sVuFIlZSgbCAWXrrW9+a8Z4kYBYoWySAgVFAAjy2FeOAVWV+F8CSZ1gBAUzpS4/St0yYuMKCcF8AJFWXRHlnWjSQW7liWCUPK3NPJ1UuXzPltyuG8WHFNCZoQbAQUAhr+C3M4tTrgABg9rgCZEk8JzgGWgH5lre8pXnDG97QvPa1r8067r/tbW/LmM+KCxisc5KDtWXWxVBXyeRZjADT1rGu5Y7a5ZVK1/Z9EuWdaUHRXIWBAhw35VEXePJmqxqr8vq9YcOG9FUVx2EcP1bhB7NkepQQl33/+9/PQFesZueAhbZj9rZ2FO973/sSMEC9973vza0bNgIS2K961auaV7ziFXl9zWtek/eBiZ0mB3hl4hgJ2FNOOSUB9Lu3tzfHTS9gAke+4juJvsphoY778uX7YEAi3zVhhUVpjdcqrGKV66AeRGON6QTzyvHbRQCzjqj4N4pgICWYLwCZr+SsDyiCX0DaTWAdJn7wgx/MfTAQMc7WDcCve93rxhNWSq9+9aubN7/5zQn6j370o3HmMWMASkz/xz/+cS5spB2elNnSj16VL6bRF0aVL4k6XQbWTWDVQzqoco0V6wpQYqUV4AIO85ywAFPYYYHgi04++eRUpOIyAGLft7/97dw9AM/xlTyA+MQ6jQEkAIHqYME++I1vfOO4iWMlcN/0pjc1r3/96xPUd77zndkWIIEoFYDHHXdcTnAJvYqN8q70LN3dU06KjaRAjjpdH+iHB4tVHiy/53eZtmvR2BVYVlPbLwOzulbwi31Yx2wBCEh5StghMGPss6BYQOQB7j4ALSwWD0wEikMDLASg38B0lZg4ICXgYq42mHQx0BiYuWC8bZYS3elWurdxqPt+V74AjLKpD1SL3jqqcszTCdGI3QXfBjTgWTTEWgAEKrPFOIPml/gg+1YMdLqCeZS07cJIYPOj2Kgc4yw68vwiINu+EbhAlACLja7qYrLntGXS9M2sawXfuHFjgkPoW4DQt3Rs52FA58qX5Coc/xyylYMymRRxZwPuqaNxJotlgMNE4BWA4jYDxgAzz3kDCIAAA6KFA/vkrcjOBgFvZQZO7X0ByZQB88pXvjJ/YyeQ5Jk6cAGoHFO1YYL4We3zfRUL+l0HDIhSutsI0FFClmJouSx5ehPPqRd1JsIYFYqyZgT6frvWw5Ky1atXZ2ArLCizBZ68RHEDFmZYhYHHB1KEb2KyfB2GYp/VGivOOuusZBRg7FQ8AxSLjZNoCTAAsvJWCARAZoyx8up4BgONAQsrdsR+MWqZZF3pTLfCoPQuDOpeYQPgyE/shatQpaKpMg8ob7PzjjvuTF9itS0AJXlgAAKb+D1+rcwXgPXOA8CYedxxxzZr166NWd2ZjKY8ds+ePTsB8duCYxK0hbUSPwp8vhQbMY8luAc85RioP32XGQOT1dCTXmXCbRIVHn7LI4568hipLglMuqcxbpK2n2tXbC/jmzdvDuZdNg6SeK8OPS+++JJg358yVNA5lhq48KWbTgilvp6K/f73ZwRbPhDhy5G56EjY5BgKoI7Crrjir3kyDRQ+FeOBChDtcREAwioxpfNFE8MlmCT9YCCmm0yMZgGsRahWbCJ+01cq9+WePKFPmXARLOpMnAeq4GFgerCoLW9WXDWKGZQX5wGQUpKw5Zxzzm3mzZufA3OcxXytgAZNSa8sMUrI8fKXvzx83cfCFL+UK+eLX/zi5kUvelHz0pe+NM3b6fRll12evtEi9Le/XRn9XZos4iLqPTK/hp2ufBvfCXBuAoDABpw66mPgpZdenm8KSZllAeZ3YUD/wsFVUlcdEnUmACyA3Cwnqawah77y6667LgdfgTJTxjRbNQqOjnbyCMvJCxPFQAB+97vfTXYxrU984pP5e2houNm2bUe2yddR2EnyZz97RPOyl70sTVRfp59+RrQ3p7nl5tuzv4oz9euKpSzBrohlMG/sZPrAMwYJC4VJ55xzXtPfvyn1Ag4d6UvHwqGdZ43Ak2eN8iRNOP7JReRgQT5E2mZbK9Ho6GgodGaaE0X4JIzwGwNuvPGmBGX27DkZktTgDbpWX8r9/OenNIODgznwFSsej8m4KFnsBAfDBwY2NwsXLo4AXXD+z/CvV0b9oeaBBx6MSfpz+kixJ7fhipHyzvxMBjPHtOqfWcsz5WOPPS4m4IrUidkWGLX7onOZKHCRhqhX5XWNulPHgcAjwKxyzHz00bkB2ulpmhhXUb68gTrtGBkZy3NBsSHmKS/wKHDMMUdnaPP0010zWLXqiXzOLub88y9Iti1fPvHZxrx5CwK4GdFuJycGUMy6AHQC5ESbzwTKqlWrkoUmtsve7uGqsWIgk9YXP1skKdLQ1aQSDAQg0W6ZbZtYUacbxihQWSVXCZCVL4bedNMtAVj3lAOIFeMZoME5WR4eHg2g5+T27oQTjs+ZN2isKJN2xlcDLTGGkZGRDGdciYEvX74yzPeRYMjOZv36nvSNM2ZMb2644Yb0wZgmpOHz7Mu90KqT7YpJ5csfn3TST2ICbm4ef3zVIX4QiFLprAwGhYNr1Ssw49oNpNsmrDIx+EK6/OCll14WO4uTcyBOPIBWB5h2HMKYffsOpHkyNWUAU18eU4HI9M1wtW1Wq9+2GOj27Tti17MsfGWsmnv3N7fddkczffqD4WcXpym+9a1va174whc2L3nJS5pX/M//NEce8bnmZyf/LONIIAurhFtczqmnnhLW8P1wFfOaNWvWNn19/Qd76m4cCD2LZfpvWyZMSI096kycxhzOhKuyQ9MzzzxrHEBAMFFXIFagql5/f3/kTxtf+dwHGmX4Ok5/zZo12a7J2727e+qjv5pMQgE+iF/dNLApj6IuuODiYOCDzZYtQwGuRe36bN+C9kCEMa951aub/33l/6Y/ZBFYyhow8Te/+XW6kkcemZN+lm50L2vQV+Xb5iwPF6JOjTHGPPF1lsEWfSUPK5M84Dj8zDPPTh/FdAEjXKiAGNP4OIMeHNyS9dxTl08644zTs55v/+655940yxpUCWWkkqeeejrflhlDZ6zTjIZ/HRzYEhM0kPf5u6uuurpZunhpvqwn8+fNyzNCq7K+brzx5jDtW3LSjOMXvzgl++90xrJdY5CAWeYpDwO/q0ySVy5PIt9dhTUAJKCp0GXFxDsR9/mW00//Q8z0eWG63bhKmIB5gPG78osXLQmm/SVBxTyx2VlnnZ3P3nvvfY2PKOfOXRD7zy44zyU1Nmnv7r3NzmDd7t0RdsS4KHT//Q80l1x0cSwK6zKE8g6Yr7wy4sabbro5F6C7774n2Y+FZ599TmzlHgj/NzIODh1LX/1hmSssiqXqYaK8chL5iVXYQ0TFqUzY2Z9Vbfr0GWnG2GV15cSBVyEDxnHYVj2J3xMzXnnlVem77rzzjjTfRYuWBoDbwwy3jQ/ov8n2iBmHBkdypW9/UeuzDGy8/robmuXLVjRrnlzb3HTjLWHeN2Q49NCDs8bjR358xoyH0qcSQJX7gkHpO9mc1SPtVThNOEBKH1jISioDz1UyMytXPp7msmzZ8tjTdve1GGj1s5gAkk8EoLiPeQMQmGb/+usps6i56667A8DVzaZNfKVgtntQ+3xk/4H9zdaxbcmeGnMpQ4REe4Kl993jhdYdmTBz/vwFaQneCF500SXpPkhbR8CVrvKuxgXEYmbVr/HGtftaUwUDUQGA8h6sBl17ejaEucxI8zjttNMTJIAJjPm+OvXg0LFR2FIxGNO5/fY7Yqu1PMMHqyABRM14SRuQtiRY/ourMZX4jSEYtWbNutRhcHBz+r1rrrku2DraPPnk6hwXc7788r/ml7Ke0zd9tYdZgKErc3Z1rw2mfuSVk8hPmHAt4x6szxw8XOV8y6xZDwcDtjYPz5qdoH3nO92TEaYMTFs15sy8hS38Yb2VE7wuXrykGYndzNy58zM8Ia5lKv9NEsRIk6UUNCH24ESg7AsIfnbBgkW5g5oV47766n9m/DeVy3ImeDhzLtDUqTFE/tAD1bbdyxuYytWoAHdsdGszOtzJI6EjIuZiwvadGOgEpI6O/Gba/CYGqnPuOedGLLcvQNueAXP7S/n/HwKY3/72d+PxnVBmx46duQGwHdy8eTBi1b8HSboMpmPpXsDQufyce9hI5NUnBWzUmfi0o6ipIhYyhXaZq99pLuH8rWynnvrL9IVY6HBAAhz2YSgAhTtiPwB+5MMfafo39mVbQLQ927//+S0gz0cWLVzSnHjiTzJw3rmzqywQ7akxHUNtDUlbV3nEca3f7pXeytrlrgfbmNqEi9IqF9pmAqjE9YknVqefsV1yMuzkxEkKMz766GMSTH7QuZ0YDKjAXbN6bTMUQTBpD+Zw4r5vbRxV1UeQhxNWwX2YUOMi+/fvCx/4ZOix5+C1C1QdHsiXvjAoC6RvO1/jVAeRSDzXNeG6CawCqehKNIClwC1AidCBXwOO1ddxlMGXOVtoMM8KKEbkB3fs2BW7gME0p+cj+rWzefjh2REC3ZWmVuJeCd/HdXAhJlLMacEjxu+wQcgElLabMomkvr6XAFrWVzjQXTukno+63Y/MJ5uqCq4SQJUrk9eQvDLPUYjJ2HsKnrEP8wCIld2D1ONSOQcBo6NjYUqjuWLammnv+Uhvb1+e8vj2mpSyBDMdGJgkLkM04OSGydqykU2bNucOxri5jbZ+Ep0m6y3Vb89JCORKov6ECXuYFNIG58EqL3Yqd3/fvvEvlDI0Of/8C5vVYZ5HHXVMsO7YZKEFRqrzOea1fv2GAH17rOrbEsSlS5elWf1fRJ8l/hLAeSDgWEHtvzGOOGT1EmzFipUJoNjTIkKv0rEWSWV0rLx7lQda6V6THvlnn8ZUA2y9BlqAFvuIxstvkvvvnx5hw/RYPE5K8IQ1zJdJW2jqjdxdd/07zGVHLiBjna3N6ifWNCtXPH6Iy3i+4vAVs7UrVKp9+tlnn5us3LVrd/jqJ/M1g90PHTZu7B3fheizBUZeCyRXoFU5jAroVt3OtGhgnIH1ELaVWQNU3nX37l3R+UQcRApQ4uOio476dgJXu5Hyi4Jrn8AJZFeuXJUs7MSWbNvY9magf3OzYP7C3MtOlnZfhBK+RXT64p2wN3BWe4cV3sl433FF9GGnYxeCcUDjLgg97Fj8YWPpS4cih9+VV7fyrnCAjTyJ8ol3Im5UgzUDGpDk9+3rAslMrb4cO4A9J++Y3VERkwWa4JoPBJ4DTwxcv359rsKzHnq46dvQlwCKKTudbc3g5qE899uwYeOzQCNWTWeAtoXewEm+RPCO2CGpA45bb72tueiCC5vrImx5InYf4lbA7dnTXfj8pnz+GcaiJc3uXd2dRRsc+sqbKMB1dZ/ahBPAKDjktWbZfa1KhKmqYyC7Y685Z86jeUDgZKP2vj7oEbr4QsDrSYABsL4SOP74E3LBMeihweFmU+9AMzI0mgBaWDphzlu2DIc/fSID4QotNm3alH+Qw1St4vq1yno51Q2Zjo6+TsxDAt9oD0T9LYOD6Vu9ggUG4acdeZWudlQrlz/e/OdgMD/V34kAs9yUfI2pCBZpYhGBPtFB+SMPVTl/YluE+gbnrO2Pfzx7XJHzzvtTfujzghe8IPfHwPR3bsr8dg7H9+2IABdQm4NxVmOLCfC6aVuwRNlY+rdvfvMbsdvpfnx50kk/zf69hfPbYuFLfwuUI3yHrnYcGOeAoifYHnCkLkIcIU2BWcLEMa3FqEyE3kWmIhDRHvBIxoEB0vhOpOzfFXjyyjWkrMpF9QJb3zx7fekU+oIwHezzHYsVlxn7UsDKK7wQwtQg+Lq+vk2hwPp8K2c1tkouXrw0/dO6dT3JJhPkvbFdTb0r6e50Ts4Y1NmiPS5rwVRfTHjWwYfzy+EAtbd3U+aJetzIggULkwgsYkOPLWVXR+OT6NjGovKFg/sk8od/J9JGuiirkWIk6f7eF/HZ7Obaa67L02hsO/bYH+a5oTNEDv6SSy4OH3lddkyJzZu35DkdZYUhFBHfMTmT4UQbE12t2g4FgGenISjv6+vN+9ddd2MA25fjxjKfh9AFg4UudksCdhbjtYE+TJLtXB1mCOrtoZlnEanysChrBBwcSF2jztRxoAERD1W5skJeozUT/JU6mIR53VeND6fJyN933/2Rpud5IN8pPqN8TdRkqQG3Rft9fX3NDTfcGG08lm1jJMC790UIE87duLwzseABx1nmE6uezGdnxgLWDr+Mw+sKRCgAiTZqjEhTbcNBPRJj7b4T8VCxCzDyNaAq15hGi6WSTv1mMrZZZt1vh65WzPnz52XIwkQxbcMGMdi2BKkG0Rb3asIOJ8DXvkWB3+MOjJkOxlfKat+RVv2Zl3YtUPPnLmhGYofSlm68aNWORW10NNnueTraMGhPH367Fojxe+KdiAKgqVQ0Vi5fYBog5ZVpSN5sdgHpDsZfJ1ntVqxYHia6Pk3Ss+o5vqKgAWII87Ky69Mq6HXoZDEui4LU/c1Eu0H4xvW9zfq1PTFB3Zfk+qGw8XlnImBeFcxzjzDbteE2LEaTBaOdlvujIBbU29ufY3UYYQz0NQnaBmD20T5QVUhUxATigWKEWaotl6Mi9chE2c78GxFfCjjx7c5S3kqx8zCQEu801AGk+nyYCXou0aeYsw4UvCe23zXBZdZdRbuLADExFg6uxmRJnmmPpcRuZXrsqOY+Ni+igEcTfM/titCr6tdkkMhP/MV6sUqSh76re8VKs2+WDz6cTKAQJ82/We0OZ4J2HlMNmmAkNwAYpi4U4Ze056ovoPBnOyJGa8uumMyhWByMD1hCk/Jxxk2M2c7ECq+tTZv6x/UwphqXsT9wzwPNqjD1lZF6YoX2ZYSdTBuHmpzIHxrGVAWig3qIiWKHhrxfMKNAu/vufzePPvpYgujk93DiWb6qBjpZvKNlvvyPlRKI3mtYJGzFuocOywPYvoNPHCoCX6cuQLaq+n/MeKYsqRRevToYNv3B9NV14FpijEKnlRFOGStT932iyeRz2/gUSRLAUCpNuMzH4M06hZzmipk07I2asMOKNmfO7JiZFenEa5aBwF9MJZxzhQ2ThfJWWP1imDadoDAnDASIsmXLVqR/7bqHiVCqxDiwzCRjtD6x0YQLqAm9Zs16JM3TImTimb3+7a8duPYPbGoGw62sX78xX4Rh80MPzRyf/GK335HvvpVDfQMGVCWDtYoZvLiNiXmXC0AsKaYSM8wP8S0cdPseAYzAtaQG4xnm1A05VmefDmh9BSZWwxiAbNjQk2Oh7PJYnIQjzKwmvWTPnn3NY4/NzUkhFq21wUQWZIz8mVOjZctWhh6xtQsgnTH6rI5VmRwLH7IAtNYFiyLrKLPn3kjo0ZkWD41B3iygKyaYPYySB6zZdyyE2tVIW7qrdNd3es7z/JnfPs/wu8yo2ED5devWJtP1jS1MFItmz34sr9wCllSf+hnbOpb72BUxJit9WQBx3w6pTAxg2jEOk2by7V6efHJN6gNIrsjkmDyg2eGIDibG2905Yax2lVefke9MiwEmA7FKgjR/Igjtno5syBWuPdDJQsFDGXkgARQKSPa+k8WgvR/u7os358AxjJOnnNAEcyeLdsuM1LUTMX7iOhCAkT17dieDd+yYWLw8q48aq8kwgRhL76o3lXgZbzy7o92qF0zsTIuZ938jS9DMlj0p/8ZkhSg641Oc5k7lxwDLRKYSzzJdSlIaG4lJYSZWOEftYkXsKcUAwXTtby0MRFxHDN5Ei/EczWM8ZvWs39Bsia1ftbEkmFg7FSZXrPSs/v8vQkeuwKSSch0xls60UGTMGRxlLBjMtmycUEwMqBEgmwWMk/ZHGWVHDzJgKhHvAQjIJqKvvy+/TXGQwNf51Iz5jo7yn2PRXzc2BIxyqYB4+pnuWd7mgS1N30bgdg86jW9NmKWjsacOfjPzZOwsjNfCxuzK9NTn7w7PtQkfTTyDBCZr86bBpjd2UzVJycBYpbp7ncMIMAtQD1IAIHzTtlCyJxzvU9HJ4YSZ1YdA6j08M/bJsXtwjIWZ/f2b04wB5vAA82fOnJWTqS99j4YP3TIYvjkWqQyXQj/x38Ri8Uz6u409vdkWwUhtMGWA5IQfZI4tpXfIngPQVKK+5zzDN6eJx6K0IohWLiQWmc60UGIMy6aWia8122I2+2PAPcGOgb7u1+6HE509fdAhr1+/LsHbvnVHgNFJ86WwA1Xng8Im7Oiy3uuDbek2dkQy+wf2HaosRtdeFws5+6GhkWbnjl2xKCxrHpk9pxmIBcEu0JiJK0bPDuazpv5YwPy2Alswu5HHUHfcASLxEorp64+1WlRJ6N19JwIkfrA6KdkbWyXvcQ8nOhs8aF4lbTCZWCmofSunFRl4tnYAHI09rVjPolUzO1mMi2nuDPa1x6gv1iDcwBRs8vUWBX1/uHFDf7NowZJm/0HgKyxRzzgKcG7ChkAI1F04e59FHGA6cQKuCXcvJnoikOZ7hDFm303mRsHqdLJosBvyjCS9J4sYTFy4PZy9NpbGwIaCbSMx6OGD4PnTBTHmQOQnT95Uwpz5NZPyTH7f0n1fURaEtTu272o6oaAF0REW37gu/C2dPN9VfE+Cxo3URALNRLKInTsnVtoS4xPucTXaNgnR3wSAxEA29m7MpX1LUF88NLmhEv4HgIQ/ZA6xqwxzia3O3gPNjm0Rw/UONJvCxNetWR9tdk1VcrQvvLFZt3iNBtAHDq62hxMKmIg9e/c0q2N30bexP8eg3CQCT5hi67cuVkwgcwk2BUIQihNtCG30b/L6Y3w+yBwMXT1TfnKyOKy1YMKDb+UyIn8ogMSMbg6zWB0b71r6pxKm01rOE0ABsVBidDi2bmPbm+EtI82M2HtuiG3RNn4vZttisD62hMudGS5cnOGRIJXve67+rPTFtLEAwyLQDbw35bczfBSGWUzErcVo+1i7G+C0mcqlMFOx4upgabmaqYR+2q8Fx1knq4vxPhtAwjwBolIt2W3ZudOXTt3VTuMlBrYh9pv9EcP1h3IXXnRhfh3qJAbzxHY9sVVyb2koxRSwcSgA98WCCdDGZLGQtI+gKFMHtfbn+yJUAUZJ7mmDicQRPnMFLr26/m8kYzqAYq1yrmHy53bVH6Z7psRio7/A5tkAekgnrgAEVIGoTNLZ4XwjE7YY+PTtc0d+PoHzAqln3YYANzb6Q6PpDx0UcPjeDXdGt+Z3h8PClQCHqewPk6bYtqjDh7XZiT0CaYvAstiKifkKMKKuOJMejqRmznwk3REx7gOxU2IFXAt9iEkqM29LV9+BQ3w0hnu9G/eeDSAGtMExc+hdCpgxzHkuMUP+lOCWm2/NlSvfTYQ5b+tsz085Fi5YlBPD2SeA9YI9QASaMWDpYDh15r8rnHpbxIJWUTIWID5w34xcPdsCPMxxKLFq1er8vKN0QAhv7Pi+tmCkyWtbXQbukyINIQ+SBDaHAsinWRgmm62G+RarlkDXKnY4cW95bNIHw0Ezs8dXPhFgjSbbVseAmRQHPhJl4+BZXMI/DgU766hqfyhr038439Q1ue447RS4itpqlfhkZHqAO9bZ1syKhcTEY5JdhYnCJG6jLUzTVs/CJu9+m/0EqUQs0Ub3C1WFwLPRnsoHEeZikw/I5xI7gHVresKs1oSSgxmqANCnG/as/aGE2E8sWKtyJfX4RFbV6YzmWCiBrW0TIm2faOwYaUEwwcChtPcmvREL2seaDPGhg9RyUepavCaLeHNVuJi1hznQMBYBdUxgZ1o0kDsRfgoznkv4EXSerEyJjpfE6sgUMc1WzZswIHL2nL4vEIBlRZ4MoKAWyzGq7bQBabVtLxTGDCRsMKYDBz8V7o2FasmipclQE+Z02usG5PBdDgAxF+hdk52a4UzU2Ke671CEb00TjoVijAMWk9XJx1RisFjYjaMmdgxm0i7B32dg3eIAUMiyJLZSAOT/mDNwrLTKAMr/TQYQeMYCrMluBGsAZZFxz5GZvTM/h3HjEqRcHyt9TzBEXWGMw1rxYF/fQJ7/Vdt0cs8kTCUA5PMnC51zRxUsSB+IpmbrkIG0xANWZDNWv8tMsNHec3hwpJk7Z26uttu37oyFYnEo0dv09W4KVi6Na3/TCWaJ9J+IgfVHOTPEtPpGRmBrewiswwmnDmD9cif1VnCymCw6AYepOgEScyojQNSPGLT0InQjgm0stjoL2yaLk/ew3nwvvAsQKH24vSiZapaEEkxx1849GRLwGVvD6WvHqtcbuwV7aYuJurZIO6OuVXRT7F6sZiMj3YAWu72/ANB/E+BhHwCf62WWozLCdcyc+XAukGJEUmRxhD95wtyzGysB8OTFzE4k1oSd02IG1rPlQL6zd++eTjCtEw12YoYyKQ+QO6Fk/o7GM9V9snFDb2fh/IWd6LSzZu2aTs+Gnk403tnUO9CJfWZn4cLFnQA67g93goGRhiJt6cRq14mQpxNAjl/37Nk93oe+q592Uh77506A1wl25fjadeUD4E6Ya+Zjn5v54eGhuC7tBJBZ7rkAJvTeO/4c3Xt6eqLtHQfb7I4jfGEnGBnPdLEKP93ZuLFv3f8DpdD1Gq0w3o0AAAAASUVORK5CYII=]]

local AVATAR_TESTER_B64 = [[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]]
local COLORS = {
	Base = Color3.fromRGB(18, 19, 27),
	BaseDeep = Color3.fromRGB(22, 17, 30),
	Sidebar = Color3.fromRGB(15, 14, 23),
	Accent = Color3.fromRGB(245, 143, 168),
	AccentHover = Color3.fromRGB(252, 170, 190),
	AccentSoft = Color3.fromRGB(255, 190, 206),
	Violet = Color3.fromRGB(190, 110, 220),
	Text = Color3.fromRGB(244, 241, 248),
	Muted = Color3.fromRGB(160, 166, 184),
	Dim = Color3.fromRGB(108, 114, 134),
	Panel = Color3.fromRGB(26, 28, 40),
	PanelHover = Color3.fromRGB(33, 35, 50),
	Stroke = Color3.fromRGB(52, 48, 66),
	StrokeSoft = Color3.fromRGB(36, 35, 50),
	Ink = Color3.fromRGB(20, 16, 26),
	Success = Color3.fromRGB(122, 228, 172),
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
	local refreshers: any = {
		keycap = function() end,
		mode = function(mode: any) end,
		enabled = function(enabled: any) end,
	}
	local modeButtons: any = {}
	local navButtons: any = {}
	local pages: any = {}
	local currentPage: any = nil
	local showPage: any = function(id: any) end
	local guiConnections: any = {}
	local guiExternalConnections: any = {}

	local function playTween(object: any, duration: any, goal: any, style: any, direction: any): any
		local info = TweenInfo.new(duration, style or Enum.EasingStyle.Cubic, direction or Enum.EasingDirection.InOut)
		local anim = TweenService:Create(object, info, goal)
		anim:Play()
		return anim
	end

	local function attachPress(button: any)
		local scale = makeInstance("UIScale", {Scale = 1, Parent = button})
		button.MouseButton1Down:Connect(function()
			playTween(scale, 0.08, {Scale = 0.95}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end)
		button.MouseButton1Up:Connect(function()
			playTween(scale, 0.14, {Scale = 1}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end)
		button.MouseLeave:Connect(function()
			playTween(scale, 0.14, {Scale = 1}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end)
	end

	if not PlayerGui then
		return
	end

	local screenGui = makeInstance("ScreenGui", {
		Name = "SigmaAndSkibidiGui",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 50,
		Parent = PlayerGui,
	})

	local window = makeInstance("Frame", {
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(880, 560),
		BackgroundColor3 = COLORS.Base,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = screenGui,
		ZIndex = 1,
	})
	rounded(window, 18)
	stroked(window, COLORS.Stroke, 1)
	makeGradient(window, COLORS.Base, COLORS.BaseDeep, 115)

	local sidebar = makeInstance("Frame", {
		Name = "Sidebar",
		BackgroundColor3 = COLORS.Sidebar,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(192, 560),
		ClipsDescendants = true,
		ZIndex = 4,
		Parent = window,
	})
	makeGradient(sidebar, Color3.fromRGB(24, 21, 34), Color3.fromRGB(14, 13, 21), 90)
	makeInstance("Frame", {
		Name = "Edge",
		BackgroundColor3 = COLORS.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(191, 12),
		Size = UDim2.fromOffset(1, 536),
		ZIndex = 5,
		Parent = sidebar,
	})

	local logoTile = makeInstance("Frame", {
		BackgroundColor3 = COLORS.Accent,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(18, 22),
		Size = UDim2.fromOffset(40, 40),
		Parent = sidebar,
	})
	rounded(logoTile, 12)
	makeGradient(logoTile, COLORS.AccentHover, COLORS.Violet, 45)
	makeLabel({
		Text = "S&S",
		Font = FONT_HEAD,
		TextSize = 14,
		TextColor3 = COLORS.Ink,
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 2,
		Parent = logoTile,
	})
	makeLabel({
		Text = "SkibidiAndSigma",
		Font = FONT_HEAD,
		TextSize = 15,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(68, 24),
		Size = UDim2.fromOffset(116, 20),
		Parent = sidebar,
	})
	local brandFlash = makeLabel({
		Text = "BLACK FLASH",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = Color3.fromRGB(240, 78, 92),
		Position = UDim2.fromOffset(68, 43),
		Size = UDim2.fromOffset(114, 12),
		Parent = sidebar,
	})
	stroked(brandFlash, Color3.fromRGB(10, 8, 12), 1)

	makeLabel({
		Text = "MENU",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(22, 92),
		Size = UDim2.fromOffset(100, 12),
		Parent = sidebar,
	})

	local function paintNav(id: any, active: any)
		local entry = navButtons[id]
		if not entry then
			return
		end
		entry.button:SetAttribute("Active", active == true)
		entry.gradient.Enabled = active == true
		playTween(entry.button, 0.18, {BackgroundTransparency = active and 0 or 1})
		playTween(entry.stroke, 0.18, {Transparency = active and 0 or 1})
		entry.stroke.Color = active and COLORS.AccentSoft or COLORS.Stroke
		playTween(entry.marker, 0.18, {BackgroundTransparency = active and 0 or 1})
		playTween(entry.label, 0.18, {TextColor3 = active and COLORS.Ink or COLORS.Muted})
	end

	local function makeNav(id: any, labelText: any, y: any)
		local button = makeButton({
			Text = "",
			BackgroundTransparency = 1,
			BackgroundColor3 = COLORS.Accent,
			Position = UDim2.fromOffset(14, y),
			Size = UDim2.fromOffset(164, 42),
			Parent = sidebar,
		})
		rounded(button, 12)
		local stroke = stroked(button, COLORS.Stroke, 1)
		stroke.Transparency = 1
		local gradient = makeGradient(button, COLORS.AccentHover, COLORS.Violet, 45)
		gradient.Enabled = false
		local marker = makeInstance("Frame", {
			BackgroundColor3 = COLORS.Ink,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(22, 21),
			Size = UDim2.fromOffset(6, 6),
			Rotation = 45,
			BackgroundTransparency = 1,
			Parent = button,
		})
		rounded(marker, 2)
		local label = makeLabel({
			Text = labelText,
			Font = FONT_BOLD,
			TextSize = 12,
			TextColor3 = COLORS.Muted,
			Position = UDim2.fromOffset(38, 12),
			Size = UDim2.fromOffset(118, 18),
			ZIndex = 2,
			Parent = button,
		})
		navButtons[id] = {button = button, stroke = stroke, gradient = gradient, marker = marker, label = label}
		attachPress(button)
		button.MouseEnter:Connect(function()
			if button:GetAttribute("Active") == true then
				return
			end
			button.BackgroundColor3 = COLORS.PanelHover
			playTween(button, 0.14, {BackgroundTransparency = 0}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			playTween(stroke, 0.14, {Transparency = 0}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			stroke.Color = COLORS.Stroke
			playTween(label, 0.14, {TextColor3 = COLORS.Text}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end)
		button.MouseLeave:Connect(function()
			if button:GetAttribute("Active") == true then
				return
			end
			paintNav(id, false)
		end)
		button.MouseButton1Click:Connect(function()
			showPage(id)
		end)
	end

	makeNav("home", "Home", 112)
	makeNav("main", "Main Script", 160)
	makeNav("settings", "Settings", 208)

	local statusCard = makeInstance("Frame", {
		Name = "StatusCard",
		BackgroundColor3 = Color3.fromRGB(26, 23, 36),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(14, 460),
		Size = UDim2.fromOffset(164, 52),
		Parent = sidebar,
	})
	rounded(statusCard, 12)
	stroked(statusCard, COLORS.StrokeSoft, 1)
	local statusDot = makeInstance("Frame", {
		BackgroundColor3 = COLORS.Dim,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(14, 13),
		Size = UDim2.fromOffset(8, 8),
		Parent = statusCard,
	})
	rounded(statusDot, 4)
	makeLabel({
		Text = "STATUS",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(28, 10),
		Size = UDim2.fromOffset(120, 12),
		Parent = statusCard,
	})
	local statusLabel = makeLabel({
		Text = "Ready",
		Font = FONT_BOLD,
		TextSize = 11,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(14, 27),
		Size = UDim2.fromOffset(140, 16),
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = statusCard,
	})
	guiStatusLabel = statusLabel
	makeLabel({
		Text = "regions - rovalra.com",
		TextSize = 8,
		TextColor3 = COLORS.Dim,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(14, 528),
		Size = UDim2.fromOffset(164, 12),
		Parent = sidebar,
	})

	local content = makeInstance("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(192, 0),
		Size = UDim2.fromOffset(688, 560),
		ZIndex = 3,
		Parent = window,
	})

	local restoreChip = makeButton({
		Text = "S&S",
		Font = FONT_HEAD,
		TextSize = 12,
		TextColor3 = COLORS.Ink,
		BackgroundColor3 = COLORS.Accent,
		Position = UDim2.fromOffset(18, 18),
		Size = UDim2.fromOffset(56, 34),
		Visible = false,
		ZIndex = 20,
		Parent = screenGui,
	})
	rounded(restoreChip, 12)
	makeGradient(restoreChip, COLORS.AccentHover, COLORS.Violet, 45)
	local restoreChipStroke = stroked(restoreChip, COLORS.AccentSoft, 1)

	local hideButton = makeButton({
		Text = "Hide",
		Font = FONT_BOLD,
		TextSize = 10,
		TextColor3 = COLORS.Muted,
		BackgroundColor3 = COLORS.Panel,
		Position = UDim2.fromOffset(604, 18),
		Size = UDim2.fromOffset(56, 28),
		ZIndex = 10,
		Parent = content,
	})
	rounded(hideButton, 14)
	stroked(hideButton, COLORS.Stroke, 1)
	attachPress(hideButton)

	local function makePage(id: any)
		local page = makeInstance("Frame", {
			Name = id,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1),
			Visible = false,
			Parent = content,
		})
		makeInstance("UIScale", {Name = "PageScale", Scale = 1, Parent = page})
		pages[id] = page
		return page
	end

	local function pageHeader(page: any, title: any, subtitle: any)
		makeLabel({
			Text = title,
			Font = FONT_HEAD,
			TextSize = 28,
			TextColor3 = COLORS.Text,
			Position = UDim2.fromOffset(28, 18),
			Size = UDim2.fromOffset(400, 34),
			Parent = page,
		})
		makeLabel({
			Text = subtitle,
			Font = FONT_BODY,
			TextSize = 11,
			TextColor3 = COLORS.Muted,
			Position = UDim2.fromOffset(28, 54),
			Size = UDim2.fromOffset(520, 16),
			Parent = page,
		})
	end

	local function card(parent: any, x: any, y: any, w: any, h: any, top: any, bottom: any)
		local frame = makeInstance("Frame", {
			BackgroundColor3 = COLORS.Panel,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, h),
			Parent = parent,
		})
		rounded(frame, 16)
		stroked(frame, COLORS.StrokeSoft, 1)
		if top and bottom then
			makeGradient(frame, top, bottom, 90)
		end
		return frame
	end

	local function hoverButton(button: any, stroke: any, baseColor: any, hoverColor: any, baseStroke: any, hoverStroke: any)
		button.MouseEnter:Connect(function()
			playTween(button, 0.14, {BackgroundColor3 = hoverColor}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			playTween(stroke, 0.14, {Color = hoverStroke}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end)
		button.MouseLeave:Connect(function()
			playTween(button, 0.16, {BackgroundColor3 = baseColor}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			playTween(stroke, 0.16, {Color = baseStroke}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end)
	end

	local function accentButton(props: any)
		local button = makeButton(props)
		rounded(button, 11)
		makeGradient(button, COLORS.AccentHover, COLORS.Violet, 45)
		local stroke = stroked(button, COLORS.AccentSoft, 1)
		attachPress(button)
		button.MouseEnter:Connect(function()
			playTween(stroke, 0.14, {Color = Color3.fromRGB(255, 220, 230)}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end)
		button.MouseLeave:Connect(function()
			playTween(stroke, 0.16, {Color = COLORS.AccentSoft}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end)
		return button, stroke
	end

	local homePage = makePage("home")
	pageHeader(homePage, "Home", "Auto BlackFlash for The Strongest Battlegrounds")

	local hero = card(homePage, 28, 86, 632, 148, Color3.fromRGB(34, 27, 45), Color3.fromRGB(21, 20, 32))
	local glow = makeInstance("Frame", {
		BackgroundColor3 = COLORS.Accent,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(22, 22),
		Size = UDim2.fromOffset(4, 42),
		Parent = hero,
	})
	rounded(glow, 2)
	makeGradient(glow, COLORS.AccentHover, COLORS.Violet, 90)
	makeLabel({
		Text = "SkibidiAndSigma",
		Font = FONT_HEAD,
		TextSize = 26,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(38, 10),
		Size = UDim2.fromOffset(410, 30),
		Parent = hero,
	})
	local flashTitle = makeLabel({
		Text = "BLACK FLASH",
		Font = FONT_HEAD,
		TextSize = 19,
		TextColor3 = Color3.fromRGB(246, 74, 88),
		Position = UDim2.fromOffset(38, 40),
		Size = UDim2.fromOffset(180, 22),
		Parent = hero,
	})
	makeGradient(flashTitle, Color3.fromRGB(255, 122, 132), Color3.fromRGB(138, 18, 34), 0)
	stroked(flashTitle, Color3.fromRGB(9, 7, 11), 2)
	local sparkOne = makeInstance("Frame", {
		BackgroundColor3 = Color3.fromRGB(255, 96, 108),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(162, 45),
		Size = UDim2.fromOffset(2, 13),
		Rotation = 22,
		Parent = hero,
	})
	rounded(sparkOne, 1)
	local sparkTwo = makeInstance("Frame", {
		BackgroundColor3 = Color3.fromRGB(190, 34, 50),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(170, 50),
		Size = UDim2.fromOffset(2, 8),
		Rotation = -16,
		Parent = hero,
	})
	rounded(sparkTwo, 1)
	local flashLine = makeInstance("Frame", {
		BackgroundColor3 = Color3.fromRGB(176, 32, 48),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(38, 65),
		Size = UDim2.fromOffset(116, 2),
		Parent = hero,
	})
	rounded(flashLine, 1)
	makeGradient(flashLine, Color3.fromRGB(240, 74, 88), Color3.fromRGB(90, 14, 26), 0)
	makeLabel({
		Text = "The Strongest Battlegrounds",
		Font = FONT_BODY,
		TextSize = 11,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(38, 72),
		Size = UDim2.fromOffset(360, 16),
		Parent = hero,
	})
	local homeStateChip = makeInstance("Frame", {
		BackgroundColor3 = Color3.fromRGB(24, 23, 34),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(38, 94),
		Size = UDim2.fromOffset(158, 30),
		Parent = hero,
	})
	rounded(homeStateChip, 15)
	local homeStateStroke = stroked(homeStateChip, COLORS.Stroke, 1)
	local homeStateDot = makeInstance("Frame", {
		BackgroundColor3 = COLORS.Dim,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(14, 11),
		Size = UDim2.fromOffset(8, 8),
		Parent = homeStateChip,
	})
	rounded(homeStateDot, 4)
	local homeStateLabel = makeLabel({
		Text = "Auto BlackFlash: OFF",
		Font = FONT_BOLD,
		TextSize = 10,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(30, 8),
		Size = UDim2.fromOffset(120, 14),
		Parent = homeStateChip,
	})

	local playersPanel = makeInstance("Frame", {
		BackgroundColor3 = Color3.fromRGB(20, 19, 29),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(456, 22),
		Size = UDim2.fromOffset(154, 104),
		Parent = hero,
	})
	rounded(playersPanel, 14)
	stroked(playersPanel, COLORS.StrokeSoft, 1)
	makeLabel({
		Text = "IN SERVER",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(16, 14),
		Size = UDim2.fromOffset(120, 12),
		Parent = playersPanel,
	})
	local playerCountLabel = makeLabel({
		Text = "",
		RichText = true,
		Font = FONT_HEAD,
		TextSize = 32,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(16, 30),
		Size = UDim2.fromOffset(130, 40),
		Parent = playersPanel,
	})
	makeLabel({
		Text = "live player count",
		Font = FONT_BODY,
		TextSize = 9,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(16, 76),
		Size = UDim2.fromOffset(124, 12),
		Parent = playersPanel,
	})

	local function addSessionCard(page: any)
		local sessionCard = card(page, 28, 248, 632, 112, Color3.fromRGB(28, 28, 42), Color3.fromRGB(21, 21, 32))
		makeLabel({
			Text = "Server Tools",
			Font = FONT_HEAD,
			TextSize = 16,
			TextColor3 = COLORS.Text,
			Position = UDim2.fromOffset(22, 22),
			Size = UDim2.fromOffset(240, 22),
			Parent = sessionCard,
		})
		makeLabel({
			Text = "Rejoin for a clean state or hop to a fresh server.",
			Font = FONT_BODY,
			TextSize = 10,
			TextColor3 = COLORS.Muted,
			Position = UDim2.fromOffset(22, 46),
			Size = UDim2.fromOffset(300, 14),
			Parent = sessionCard,
		})
		makeLabel({
			Text = "Region lookup uses RoValra public data.",
			Font = FONT_BODY,
			TextSize = 10,
			TextColor3 = COLORS.Dim,
			Position = UDim2.fromOffset(22, 62),
			Size = UDim2.fromOffset(300, 14),
			Parent = sessionCard,
		})
		local rejoinButton = accentButton({
			Text = "Rejoin Server",
			Font = FONT_BOLD,
			TextSize = 11,
			TextColor3 = COLORS.Ink,
			BackgroundColor3 = COLORS.Accent,
			Position = UDim2.fromOffset(336, 38),
			Size = UDim2.fromOffset(128, 36),
			Parent = sessionCard,
		})
		rejoinButton.MouseButton1Click:Connect(function()
			pcall(rejoinServer)
		end)
		local hopButton = makeButton({
			Text = "Server Hop",
			Font = FONT_BOLD,
			TextSize = 11,
			TextColor3 = COLORS.Text,
			BackgroundColor3 = COLORS.Panel,
			Position = UDim2.fromOffset(476, 38),
			Size = UDim2.fromOffset(134, 36),
			Parent = sessionCard,
		})
		rounded(hopButton, 11)
		local hopStroke = stroked(hopButton, COLORS.Stroke, 1)
		hoverButton(hopButton, hopStroke, COLORS.Panel, COLORS.PanelHover, COLORS.Stroke, COLORS.Accent)
		hopButton.MouseButton1Click:Connect(function()
			task.spawn(function()
				pcall(hopServer)
			end)
		end)
	end
	addSessionCard(homePage)

	local mainPage = makePage("main")
	pageHeader(mainPage, "Main Script", "Auto BlackFlash controls and interaction mode")

	local autoCard = card(mainPage, 28, 86, 632, 132, Color3.fromRGB(34, 27, 45), Color3.fromRGB(21, 20, 32))
	local autoIcon = makeInstance("Frame", {
		BackgroundColor3 = COLORS.Accent,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(22, 26),
		Size = UDim2.fromOffset(46, 46),
		Parent = autoCard,
	})
	rounded(autoIcon, 14)
	makeGradient(autoIcon, COLORS.AccentHover, COLORS.Violet, 45)
	makeLabel({
		Text = "BF",
		Font = FONT_HEAD,
		TextSize = 16,
		TextColor3 = COLORS.Ink,
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 2,
		Parent = autoIcon,
	})
	makeLabel({
		Text = "Auto BlackFlash",
		Font = FONT_HEAD,
		TextSize = 19,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(84, 22),
		Size = UDim2.fromOffset(300, 24),
		Parent = autoCard,
	})
	makeLabel({
		Text = "Blocks the friend's M1, then counters with your own M1.",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(84, 48),
		Size = UDim2.fromOffset(380, 14),
		Parent = autoCard,
	})
	makeLabel({
		Text = "Starts OFF every session. Toggle with the switch or your keybind.",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(84, 64),
		Size = UDim2.fromOffset(400, 14),
		Parent = autoCard,
	})
	local autoStateLabel = makeLabel({
		Text = "OFF",
		Font = FONT_BOLD,
		TextSize = 11,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(470, 52),
		Size = UDim2.fromOffset(60, 16),
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = autoCard,
	})
	local autoSwitch = makeButton({
		Text = "",
		BackgroundColor3 = Color3.fromRGB(38, 40, 56),
		Position = UDim2.fromOffset(546, 42),
		Size = UDim2.fromOffset(62, 34),
		Parent = autoCard,
	})
	rounded(autoSwitch, 17)
	local autoSwitchStroke = stroked(autoSwitch, COLORS.Stroke, 1)
	local autoSwitchGradient = makeGradient(autoSwitch, COLORS.AccentHover, COLORS.Violet, 45)
	autoSwitchGradient.Enabled = false
	attachPress(autoSwitch)
	local autoKnob = makeInstance("Frame", {
		BackgroundColor3 = COLORS.Text,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.fromOffset(26, 26),
		ZIndex = 2,
		Parent = autoSwitch,
	})
	rounded(autoKnob, 13)
	autoSwitch.MouseButton1Click:Connect(function()
		setAutoEnabled(not autoEnabled)
	end)

	local keyCard = card(mainPage, 28, 232, 306, 96, Color3.fromRGB(28, 28, 42), Color3.fromRGB(21, 21, 32))
	makeLabel({
		Text = "Toggle Keybind",
		Font = FONT_HEAD,
		TextSize = 15,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(20, 16),
		Size = UDim2.fromOffset(180, 20),
		Parent = keyCard,
	})
	makeLabel({
		Text = "Click the keycap, then press a key.",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(20, 40),
		Size = UDim2.fromOffset(190, 14),
		Parent = keyCard,
	})
	makeLabel({
		Text = "Esc cancels.",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(20, 56),
		Size = UDim2.fromOffset(160, 14),
		Parent = keyCard,
	})
	local keycapButton = makeButton({
		Text = keyLabel(ToggleKey),
		Font = FONT_HEAD,
		TextSize = 14,
		TextColor3 = COLORS.Text,
		BackgroundColor3 = Color3.fromRGB(34, 32, 48),
		Position = UDim2.fromOffset(212, 30),
		Size = UDim2.fromOffset(74, 36),
		Parent = keyCard,
	})
	rounded(keycapButton, 10)
	local keycapStroke = stroked(keycapButton, COLORS.Stroke, 1)
	local keycapGradient = makeGradient(keycapButton, COLORS.AccentHover, COLORS.Violet, 45)
	keycapGradient.Enabled = false
	attachPress(keycapButton)
	keycapButton.MouseEnter:Connect(function()
		if keycapGradient.Enabled ~= true and keycapButton.Text ~= "..." then
			playTween(keycapButton, 0.14, {BackgroundColor3 = Color3.fromRGB(42, 39, 60)}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end
	end)
	keycapButton.MouseLeave:Connect(function()
		if keycapGradient.Enabled ~= true and keycapButton.Text ~= "..." then
			playTween(keycapButton, 0.16, {BackgroundColor3 = Color3.fromRGB(34, 32, 48)}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end
	end)
	keycapButton.MouseButton1Click:Connect(function()
		if keybindChanging and keybindTarget == "toggle" then
			keybindChanging = false
			keybindTarget = nil
		else
			keybindChanging = true
			keybindTarget = "toggle"
		end
		refreshers.keycap()
	end)

	local modeCard = card(mainPage, 350, 232, 310, 96, Color3.fromRGB(28, 28, 42), Color3.fromRGB(21, 21, 32))
	makeLabel({
		Text = "Mode",
		Font = FONT_HEAD,
		TextSize = 15,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(20, 16),
		Size = UDim2.fromOffset(120, 20),
		Parent = modeCard,
	})
	makeLabel({
		Text = "Camera turns your view toward the target.",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(20, 52),
		Size = UDim2.fromOffset(270, 14),
		Parent = modeCard,
	})
	makeLabel({
		Text = "Silent leaves your camera where it is.",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(20, 68),
		Size = UDim2.fromOffset(270, 14),
		Parent = modeCard,
	})
	local modeDropButton = makeButton({
		Text = "",
		BackgroundColor3 = Color3.fromRGB(34, 32, 48),
		Position = UDim2.fromOffset(196, 14),
		Size = UDim2.fromOffset(94, 30),
		Parent = modeCard,
	})
	rounded(modeDropButton, 10)
	local modeDropStroke = stroked(modeDropButton, COLORS.Stroke, 1)
	attachPress(modeDropButton)
	modeDropButton.MouseEnter:Connect(function()
		playTween(modeDropStroke, 0.14, {Color = COLORS.Accent}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	end)
	modeDropButton.MouseLeave:Connect(function()
		playTween(modeDropStroke, 0.16, {Color = COLORS.Stroke}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	end)
	local modeDropLabel = makeLabel({
		Text = "Silent",
		Font = FONT_BOLD,
		TextSize = 11,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(12, 8),
		Size = UDim2.fromOffset(60, 16),
		Parent = modeDropButton,
	})
	local chevron = makeLabel({
		Text = "v",
		Font = FONT_BOLD,
		TextSize = 10,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(72, 7),
		Size = UDim2.fromOffset(16, 16),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = modeDropButton,
	})

	local modeList = makeInstance("Frame", {
		BackgroundColor3 = Color3.fromRGB(26, 25, 38),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(490, 280),
		Size = UDim2.fromOffset(150, 84),
		ClipsDescendants = true,
		Visible = false,
		ZIndex = 30,
		Parent = mainPage,
	})
	rounded(modeList, 12)
	stroked(modeList, COLORS.Stroke, 1)

	local modeListOpen = false
	local function setModeListVisible(open: any)
		local shouldOpen = open == true
		if shouldOpen == modeListOpen then
			return
		end
		modeListOpen = shouldOpen
		if shouldOpen then
			modeList.Visible = true
			modeList.Position = UDim2.fromOffset(490, 276)
			modeList.Size = UDim2.fromOffset(150, 0)
			playTween(modeList, 0.2, {Position = UDim2.fromOffset(490, 280), Size = UDim2.fromOffset(150, 84)})
		else
			playTween(modeList, 0.15, {Position = UDim2.fromOffset(490, 276), Size = UDim2.fromOffset(150, 0)})
			task.delay(0.16, function()
				if not modeListOpen then
					modeList.Visible = false
					modeList.Position = UDim2.fromOffset(490, 280)
					modeList.Size = UDim2.fromOffset(150, 84)
				end
			end)
		end
		chevron.Text = shouldOpen and "^" or "v"
	end

	modeDropButton.MouseButton1Click:Connect(function()
		setModeListVisible(not modeListOpen)
	end)

	for optionIndex, value in ipairs({"Silent", "Camera"}) do
		local optionButton = makeButton({
			Text = value,
			Font = FONT_BOLD,
			TextSize = 11,
			TextColor3 = COLORS.Muted,
			BackgroundColor3 = Color3.fromRGB(26, 25, 38),
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(8, 8 + (optionIndex - 1) * 36),
			Size = UDim2.fromOffset(134, 32),
			ZIndex = 31,
			Parent = modeList,
		})
		rounded(optionButton, 8)
		local optionStroke = stroked(optionButton, COLORS.Stroke, 1)
		optionStroke.Transparency = 1
		local optionLabel = makeLabel({
			Text = value,
			Font = FONT_BOLD,
			TextSize = 11,
			TextColor3 = COLORS.Muted,
			Position = UDim2.fromOffset(12, 8),
			Size = UDim2.fromOffset(110, 16),
			ZIndex = 32,
			Parent = optionButton,
		})
		modeButtons[value] = {button = optionButton, label = optionLabel, stroke = optionStroke}
		attachPress(optionButton)
		optionButton.MouseEnter:Connect(function()
			if optionButton:GetAttribute("Active") ~= true then
				optionButton.BackgroundColor3 = COLORS.PanelHover
				playTween(optionButton, 0.12, {BackgroundTransparency = 0}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
				playTween(optionLabel, 0.12, {TextColor3 = COLORS.Text}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			end
		end)
		optionButton.MouseLeave:Connect(function()
			if optionButton:GetAttribute("Active") ~= true then
				playTween(optionButton, 0.14, {BackgroundTransparency = 1}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
				playTween(optionLabel, 0.14, {TextColor3 = COLORS.Muted}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			end
		end)
		optionButton.MouseButton1Click:Connect(function()
			setMode(value)
			setModeListVisible(false)
		end)
	end

	local flowCard = card(mainPage, 28, 344, 632, 176, Color3.fromRGB(28, 28, 42), Color3.fromRGB(21, 21, 32))
	makeLabel({
		Text = "How It Runs",
		Font = FONT_HEAD,
		TextSize = 15,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(22, 16),
		Size = UDim2.fromOffset(200, 20),
		Parent = flowCard,
	})
	local stepTexts = {
		"Land a hit or stun on the middle player to arm the chain.",
		"Block only the friend's M1 while the chain stays armed.",
		"Release block, wait the counter delay, then land your M1.",
	}
	for stepIndex, text in ipairs(stepTexts) do
		local y = 46 + (stepIndex - 1) * 40
		local numberTile = makeInstance("Frame", {
			BackgroundColor3 = Color3.fromRGB(36, 33, 50),
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(22, y),
			Size = UDim2.fromOffset(26, 26),
			Parent = flowCard,
		})
		rounded(numberTile, 13)
		makeLabel({
			Text = tostring(stepIndex),
			Font = FONT_HEAD,
			TextSize = 12,
			TextColor3 = COLORS.Accent,
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			Parent = numberTile,
		})
		makeLabel({
			Text = text,
			Font = FONT_BODY,
			TextSize = 11,
			TextColor3 = stepIndex == 3 and COLORS.Text or COLORS.Muted,
			Position = UDim2.fromOffset(60, y + 5),
			Size = UDim2.fromOffset(548, 16),
			Parent = flowCard,
		})
	end

	local settingsPage = makePage("settings")
	pageHeader(settingsPage, "Settings", "Interface and keybinds")

	local guiKeyCard = card(settingsPage, 28, 86, 632, 112, Color3.fromRGB(34, 27, 45), Color3.fromRGB(21, 20, 32))
	local guiKeyIcon = makeInstance("Frame", {
		BackgroundColor3 = COLORS.Accent,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(22, 33),
		Size = UDim2.fromOffset(46, 46),
		Parent = guiKeyCard,
	})
	rounded(guiKeyIcon, 14)
	makeGradient(guiKeyIcon, COLORS.AccentHover, COLORS.Violet, 45)
	makeLabel({
		Text = "UI",
		Font = FONT_HEAD,
		TextSize = 16,
		TextColor3 = COLORS.Ink,
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 2,
		Parent = guiKeyIcon,
	})
	makeLabel({
		Text = "GUI Visibility Keybind",
		Font = FONT_HEAD,
		TextSize = 17,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(84, 22),
		Size = UDim2.fromOffset(300, 22),
		Parent = guiKeyCard,
	})
	makeLabel({
		Text = "Click the keycap, then press a key to show or hide this window.",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(84, 48),
		Size = UDim2.fromOffset(380, 14),
		Parent = guiKeyCard,
	})
	makeLabel({
		Text = "Esc cancels while listening for a key.",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(84, 64),
		Size = UDim2.fromOffset(360, 14),
		Parent = guiKeyCard,
	})
	local guiKeyButton = makeButton({
		Text = keyLabel(GuiToggleKey),
		Font = FONT_HEAD,
		TextSize = 13,
		TextColor3 = COLORS.Text,
		BackgroundColor3 = Color3.fromRGB(34, 32, 48),
		Position = UDim2.fromOffset(518, 38),
		Size = UDim2.fromOffset(92, 36),
		Parent = guiKeyCard,
	})
	rounded(guiKeyButton, 10)
	local guiKeyStroke = stroked(guiKeyButton, COLORS.Stroke, 1)
	attachPress(guiKeyButton)
	guiKeyButton.MouseEnter:Connect(function()
		if not (keybindChanging and keybindTarget == "gui") then
			playTween(guiKeyButton, 0.14, {BackgroundColor3 = Color3.fromRGB(42, 39, 60)}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end
	end)
	guiKeyButton.MouseLeave:Connect(function()
		if not (keybindChanging and keybindTarget == "gui") then
			playTween(guiKeyButton, 0.16, {BackgroundColor3 = Color3.fromRGB(34, 32, 48)}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end
	end)
	guiKeyButton.MouseButton1Click:Connect(function()
		if keybindChanging and keybindTarget == "gui" then
			keybindChanging = false
			keybindTarget = nil
		else
			keybindChanging = true
			keybindTarget = "gui"
		end
		refreshers.keycap()
	end)

	local aboutCard = card(settingsPage, 28, 214, 632, 150, Color3.fromRGB(28, 28, 42), Color3.fromRGB(21, 21, 32))
	makeLabel({
		Text = "About",
		Font = FONT_HEAD,
		TextSize = 16,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(22, 20),
		Size = UDim2.fromOffset(200, 22),
		Parent = aboutCard,
	})
	makeLabel({
		Text = "SkibidiAndSigma 2.0",
		Font = FONT_BOLD,
		TextSize = 11,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(22, 48),
		Size = UDim2.fromOffset(400, 16),
		Parent = aboutCard,
	})
	makeLabel({
		Text = "Auto BlackFlash for The Strongest Battlegrounds.",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(22, 66),
		Size = UDim2.fromOffset(400, 14),
		Parent = aboutCard,
	})
	makeLabel({
		Text = "M1 block logic by Ayer @aristooey (MIT).",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(22, 82),
		Size = UDim2.fromOffset(400, 14),
		Parent = aboutCard,
	})
	local unloadButton = makeButton({
		Text = "Unload Script",
		Font = FONT_BOLD,
		TextSize = 11,
		TextColor3 = COLORS.Text,
		BackgroundColor3 = COLORS.Panel,
		Position = UDim2.fromOffset(476, 50),
		Size = UDim2.fromOffset(134, 38),
		Parent = aboutCard,
	})
	rounded(unloadButton, 11)
	local unloadStroke = stroked(unloadButton, COLORS.Stroke, 1)
	hoverButton(unloadButton, unloadStroke, COLORS.Panel, COLORS.PanelHover, COLORS.Stroke, COLORS.Accent)
	unloadButton.MouseButton1Click:Connect(function()
		pcall(unload)
	end)
	local creditsCard = card(homePage, 28, 376, 632, 156, Color3.fromRGB(28, 28, 42), Color3.fromRGB(21, 21, 32))
	makeLabel({
		Text = "Credits",
		Font = FONT_HEAD,
		TextSize = 16,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(22, 16),
		Size = UDim2.fromOffset(180, 20),
		Parent = creditsCard,
	})
	makeLabel({
		Text = "Built and tested by the community",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(22, 38),
		Size = UDim2.fromOffset(280, 14),
		Parent = creditsCard,
	})

	local ownerUri = loadEmbeddedAsset("owner_png", "sigmaandskibidi_owner.png", AVATAR_OWNER_B64)
	local testerUri = loadEmbeddedAsset("tester_png", "sigmaandskibidi_tester.png", AVATAR_TESTER_B64)
	local credits = {
		{
			role = "OWNER",
			name = "@amysteryman765",
			sub = "Creator",
			initial = "A",
			colorA = Color3.fromRGB(252, 170, 190),
			colorB = Color3.fromRGB(190, 110, 220),
			ring = Color3.fromRGB(245, 143, 168),
			image = ownerUri,
		},
		{
			role = "HELPER",
			name = "DeepSeek V4.1",
			sub = "Script helper",
			initial = "D",
			colorA = Color3.fromRGB(130, 150, 245),
			colorB = Color3.fromRGB(180, 120, 235),
			ring = Color3.fromRGB(140, 158, 245),
			image = nil,
		},
		{
			role = "TESTER",
			name = "@drunkborne",
			sub = "Testing",
			initial = "T",
			colorA = Color3.fromRGB(245, 170, 110),
			colorB = Color3.fromRGB(205, 95, 130),
			ring = Color3.fromRGB(200, 150, 250),
			image = testerUri,
		},
		{
			role = "MIT",
			name = "Ayer @aristooey",
			sub = "M1 block logic",
			initial = "M",
			colorA = Color3.fromRGB(115, 205, 185),
			colorB = Color3.fromRGB(80, 125, 210),
			ring = Color3.fromRGB(115, 205, 185),
			image = nil,
		},
	}

	for creditIndex, info in ipairs(credits) do
		local x = 22 + (creditIndex - 1) * 150
		local avatar = makeInstance("Frame", {
			BackgroundColor3 = Color3.fromRGB(34, 30, 46),
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(x, 74),
			Size = UDim2.fromOffset(42, 42),
			ClipsDescendants = true,
			Parent = creditsCard,
		})
		rounded(avatar, 21)
		if info.image then
			local photo = makeInstance("ImageLabel", {
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Image = info.image,
				ScaleType = Enum.ScaleType.Crop,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 2,
				Parent = avatar,
			})
			rounded(photo, 21)
		else
			local fill = makeInstance("Frame", {
				BackgroundColor3 = info.colorA,
				BorderSizePixel = 0,
				Size = UDim2.fromScale(1, 1),
				ClipsDescendants = true,
				Parent = avatar,
			})
			rounded(fill, 21)
			makeGradient(fill, info.colorA, info.colorB, 45)
			makeLabel({
				Text = info.initial,
				Font = FONT_HEAD,
				TextSize = 17,
				TextColor3 = COLORS.Ink,
				Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Center,
				ZIndex = 2,
				Parent = fill,
			})
		end
		local ring = makeInstance("Frame", {
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 4,
			Parent = avatar,
		})
		rounded(ring, 21)
		stroked(ring, info.ring, 1.5)
		makeLabel({
			Text = info.role,
			Font = FONT_BOLD,
			TextSize = 8,
			TextColor3 = COLORS.Accent,
			Position = UDim2.fromOffset(x + 52, 72),
			Size = UDim2.fromOffset(94, 12),
			Parent = creditsCard,
		})
		makeLabel({
			Text = info.name,
			Font = FONT_BOLD,
			TextSize = 10,
			TextColor3 = COLORS.Text,
			Position = UDim2.fromOffset(x + 52, 84),
			Size = UDim2.fromOffset(96, 16),
			Parent = creditsCard,
		})
		makeLabel({
			Text = info.sub,
			Font = FONT_BODY,
			TextSize = 8,
			TextColor3 = COLORS.Dim,
			Position = UDim2.fromOffset(x + 52, 100),
			Size = UDim2.fromOffset(94, 12),
			Parent = creditsCard,
		})
	end

	local windowScale = makeInstance("UIScale", {Scale = 1, Parent = window})
	local windowShade = makeInstance("Frame", {
		Name = "Shade",
		BackgroundColor3 = COLORS.BaseDeep,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 60,
		Parent = window,
	})
	local restoreScale = makeInstance("UIScale", {Scale = 1, Parent = restoreChip})
	local guiOpen = true
	local closing = false
	local guiTransition = 0

	local function placeRestoreChip()
		local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		local pos = window.AbsolutePosition
		restoreChip.Position = UDim2.fromOffset(
			math.clamp(pos.X + 14, 8, math.max(viewport.X - 74, 8)),
			math.clamp(pos.Y + 14, 8, math.max(viewport.Y - 50, 8))
		)
	end

	local function closeWindow()
		if not guiOpen or closing then
			return
		end
		closing = true
		guiOpen = false
		guiTransition = guiTransition + 1
		local token = guiTransition
		placeRestoreChip()
		restoreChip.Visible = true
		restoreChip.BackgroundTransparency = 1
		restoreChip.TextTransparency = 1
		restoreChipStroke.Transparency = 1
		restoreScale.Scale = 0.78
		playTween(restoreChip, 0.24, {BackgroundTransparency = 0, TextTransparency = 0})
		playTween(restoreChipStroke, 0.24, {Transparency = 0})
		playTween(restoreScale, 0.24, {Scale = 1})
		windowShade.Visible = true
		windowShade.BackgroundTransparency = 1
		playTween(windowScale, 0.22, {Scale = 0.94})
		local fade = playTween(windowShade, 0.18, {BackgroundTransparency = 0})
		fade.Completed:Connect(function()
			if token ~= guiTransition then
				return
			end
			if not guiOpen then
				window.Visible = false
				windowShade.Visible = false
				windowShade.BackgroundTransparency = 1
			end
			closing = false
		end)
		setModeListVisible(false)
	end

	local function openWindow()
		if guiOpen then
			return
		end
		guiOpen = true
		closing = false
		guiTransition = guiTransition + 1
		local token = guiTransition
		window.Visible = true
		windowScale.Scale = 0.94
		windowShade.Visible = true
		windowShade.BackgroundTransparency = 0
		playTween(windowScale, 0.26, {Scale = 1})
		local fade = playTween(windowShade, 0.24, {BackgroundTransparency = 1})
		fade.Completed:Connect(function()
			if token == guiTransition and guiOpen then
				windowShade.Visible = false
				windowShade.BackgroundTransparency = 1
			end
		end)
		playTween(restoreChip, 0.16, {BackgroundTransparency = 1, TextTransparency = 1}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		playTween(restoreChipStroke, 0.16, {Transparency = 1}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		playTween(restoreScale, 0.16, {Scale = 0.8}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		task.delay(0.18, function()
			if token == guiTransition and guiOpen then
				restoreChip.Visible = false
				restoreChip.BackgroundTransparency = 0
				restoreChip.TextTransparency = 0
				restoreChipStroke.Transparency = 0
				restoreScale.Scale = 1
			end
		end)
	end

	hideButton.MouseEnter:Connect(function()
		playTween(hideButton, 0.14, {BackgroundColor3 = Color3.fromRGB(32, 30, 46), TextColor3 = COLORS.Text}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	end)
	hideButton.MouseLeave:Connect(function()
		playTween(hideButton, 0.16, {BackgroundColor3 = COLORS.Panel, TextColor3 = COLORS.Muted}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	end)
	hideButton.MouseButton1Click:Connect(function()
		closeWindow()
	end)
	restoreChip.MouseButton1Click:Connect(function()
		openWindow()
	end)
	restoreChip.MouseEnter:Connect(function()
		playTween(restoreChip, 0.14, {Size = UDim2.fromOffset(60, 36)}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	end)
	restoreChip.MouseLeave:Connect(function()
		playTween(restoreChip, 0.16, {Size = UDim2.fromOffset(56, 34)}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	end)

	local dragBar = makeButton({
		Text = "",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(192, 0),
		Size = UDim2.fromOffset(688, 56),
		ZIndex = 2,
		Parent = window,
	})
	local dragging = false
	local dragStartMouse = Vector2.zero
	local dragStartPosition = Vector2.zero
	dragBar.InputBegan:Connect(function(input: any)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStartMouse = Vector2.new(input.Position.X, input.Position.Y)
			local originX, originY = 0, 0
			pcall(function()
				originX = screenGui.AbsolutePosition.X
				originY = screenGui.AbsolutePosition.Y
			end)
			dragStartPosition = Vector2.new(
				window.AbsolutePosition.X - originX + window.AbsoluteSize.X / 2,
				window.AbsolutePosition.Y - originY + window.AbsoluteSize.Y / 2
			)
		end
	end)
	table.insert(guiExternalConnections, UserInputService.InputChanged:Connect(function(input: any)
		if not dragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStartMouse
			window.Position = UDim2.fromOffset(dragStartPosition.X + delta.X, dragStartPosition.Y + delta.Y)
		end
	end))
	table.insert(guiExternalConnections, UserInputService.InputEnded:Connect(function(input: any)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))

	local maxPlayers = Players.MaxPlayers > 0 and Players.MaxPlayers or 15
	local function updatePlayerCount()
		local current = #Players:GetPlayers()
		playerCountLabel.Text = string.format("<font color=\"rgb(244,241,248)\">%d</font><font color=\"rgb(108,114,134)\"> / %d</font>", current, maxPlayers)
	end
	updatePlayerCount()
	table.insert(guiConnections, Players.PlayerAdded:Connect(function()
		updatePlayerCount()
	end))
	table.insert(guiConnections, Players.PlayerRemoving:Connect(function()
		task.defer(updatePlayerCount)
	end))

	showPage = function(id: any)
		if currentPage == id then
			return
		end
		currentPage = id
		for pageId, page in pairs(pages) do
			local active = pageId == id
			if active then
				page.Visible = true
				page.Position = UDim2.fromOffset(16, 0)
				local pageScale = page:FindFirstChild("PageScale")
				if pageScale then
					pageScale.Scale = 0.985
					playTween(pageScale, 0.24, {Scale = 1})
				end
				playTween(page, 0.24, {Position = UDim2.fromOffset(0, 0)})
			elseif page.Visible then
				playTween(page, 0.16, {Position = UDim2.fromOffset(-12, 0)})
				task.delay(0.17, function()
					if currentPage ~= pageId then
						page.Visible = false
						page.Position = UDim2.fromOffset(0, 0)
					end
				end)
			end
		end
		for navId in pairs(navButtons) do
			paintNav(navId, navId == id)
		end
		setModeListVisible(false)
	end

	refreshers.mode = function(mode: any)
		for value, entry in pairs(modeButtons) do
			local active = value == mode
			entry.button:SetAttribute("Active", active)
			entry.button.BackgroundColor3 = active and COLORS.Accent or COLORS.PanelHover
			playTween(entry.button, 0.16, {BackgroundTransparency = active and 0 or 1})
			playTween(entry.label, 0.16, {TextColor3 = active and COLORS.Ink or COLORS.Muted})
			entry.stroke.Color = COLORS.AccentSoft
			playTween(entry.stroke, 0.16, {Transparency = active and 0 or 1})
		end
		modeDropLabel.Text = mode
	end
	guiCallbacks.refreshMode = refreshers.mode

	refreshers.keycap = function()
		local active = autoEnabled == true
		local capturingToggle = keybindChanging and keybindTarget == "toggle"
		local capturingGui = keybindChanging and keybindTarget == "gui"
		if capturingToggle then
			keycapButton.Text = "..."
			keycapGradient.Enabled = false
			playTween(keycapButton, 0.16, {TextColor3 = COLORS.Accent, BackgroundColor3 = Color3.fromRGB(34, 32, 48)})
			playTween(keycapStroke, 0.16, {Color = COLORS.Accent})
		else
			keycapButton.Text = keyLabel(ToggleKey)
			keycapGradient.Enabled = active
			playTween(keycapButton, 0.18, {TextColor3 = active and COLORS.Ink or COLORS.Text, BackgroundColor3 = active and COLORS.Accent or Color3.fromRGB(34, 32, 48)})
			playTween(keycapStroke, 0.18, {Color = active and COLORS.AccentSoft or COLORS.Stroke})
		end
		if capturingGui then
			guiKeyButton.Text = "..."
			playTween(guiKeyButton, 0.16, {TextColor3 = COLORS.Accent, BackgroundColor3 = Color3.fromRGB(34, 32, 48)})
			playTween(guiKeyStroke, 0.16, {Color = COLORS.Accent})
		else
			guiKeyButton.Text = keyLabel(GuiToggleKey)
			playTween(guiKeyButton, 0.18, {TextColor3 = COLORS.Text, BackgroundColor3 = Color3.fromRGB(34, 32, 48)})
			playTween(guiKeyStroke, 0.18, {Color = COLORS.Stroke})
		end
	end
	guiCallbacks.refreshKeycap = refreshers.keycap

	refreshers.enabled = function(enabled: any)
		local on = enabled == true
		autoSwitchGradient.Enabled = on
		playTween(autoSwitch, 0.18, {BackgroundColor3 = on and COLORS.Accent or Color3.fromRGB(38, 40, 56)})
		playTween(autoSwitchStroke, 0.18, {Color = on and COLORS.AccentSoft or COLORS.Stroke})
		local knobX = on and 32 or 4
		playTween(autoKnob, 0.2, {Position = UDim2.fromOffset(knobX, 4)})
		autoStateLabel.Text = on and "ON" or "OFF"
		playTween(autoStateLabel, 0.18, {TextColor3 = on and COLORS.Accent or COLORS.Muted})
		homeStateLabel.Text = on and "Auto BlackFlash: ON" or "Auto BlackFlash: OFF"
		playTween(homeStateLabel, 0.18, {TextColor3 = on and COLORS.Text or COLORS.Muted})
		playTween(homeStateDot, 0.18, {BackgroundColor3 = on and COLORS.Accent or COLORS.Dim})
		playTween(homeStateStroke, 0.18, {Color = on and Color3.fromRGB(120, 70, 92) or COLORS.Stroke})
		playTween(statusDot, 0.18, {BackgroundColor3 = chainArmed and COLORS.Accent or (on and COLORS.Success or COLORS.Dim)})
		refreshers.keycap()
		if guiStatusLabel and guiStatusLabel.Parent then
			playTween(guiStatusLabel, 0.18, {TextColor3 = chainArmed and COLORS.Accent or COLORS.Muted})
		end
		refreshStatus()
	end
	guiCallbacks.refreshEnabled = refreshers.enabled

	guiCallbacks.onArmed = function(armed: any)
		if guiStatusLabel and guiStatusLabel.Parent then
			playTween(guiStatusLabel, 0.18, {TextColor3 = armed and COLORS.Accent or COLORS.Muted})
		end
		playTween(statusDot, 0.18, {BackgroundColor3 = armed and COLORS.Accent or (autoEnabled and COLORS.Success or COLORS.Dim)})
	end

	guiCallbacks.toggleGui = function()
		if guiOpen then
			closeWindow()
		else
			openWindow()
		end
	end

	guiCallbacks.destroy = function()
		for _, connection in ipairs(guiConnections) do
			pcall(function()
				connection:Disconnect()
			end)
		end
		table.clear(guiConnections)
		for _, connection in ipairs(guiExternalConnections) do
			pcall(function()
				connection:Disconnect()
			end)
		end
		table.clear(guiExternalConnections)
		dragging = false
		pcall(function()
			screenGui:Destroy()
		end)
	end

	showPage("home")
	refreshers.mode(CONFIG.Mode)
	refreshers.enabled(autoEnabled)
	refreshers.keycap()
	refreshStatus()
end

local guiOk, guiErr = pcall(buildGui)
if not guiOk then
	warn("SigmaAndSkibidi GUI error: " .. tostring(guiErr))
end
