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

local AVATAR_OWNER_B64 = [[/9j/4AAQSkZJRgABAQEAYABgAAD/2wBDAAQDAwQDAwQEAwQFBAQFBgoHBgYGBg0JCggKDw0QEA8NDw4RExgUERIXEg4PFRwV
FxkZGxsbEBQdHx0aHxgaGxr/2wBDAQQFBQYFBgwHBwwaEQ8RGhoaGhoaGhoaGhoaGhoaGhoaGhoaGhoaGhoaGhoaGhoaGhoa
GhoaGhoaGhoaGhoaGhr/wAARCABAAEADASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAA
AgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6
Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXG
x8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREA
AgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5
OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPE
xcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwD7shs7YwxZt4f9Wv8AyyX0+lOFpbH/AJd4
f+/S/wCFSQH9zD/1zX+VYXi/xHF4a0g3DOPtEx8qBe5Y9T+A5/KgDM8Ua0tmklvo1vaeemQ8zxKQp9AMcmvnvx5rPxAbd/Ze
q7I852xSrEc+2FFaXij4opp0MiwWrXDJzhpMZPP+FeQa98Zr2SWJ/wCxY22Mfl89sfUnFAGtpHxn+Jfg27T+1Im1WzU5eK9g
SdCPZ1+Yfn+FfU/wt+J/h74oacz2VpDY6rbqDc2MiKWUf3lOPmX34I6HFfE5+K+nXksX9o2c9iz5JK/vVXnHUYP6V23gzxZB
pGs6b4i0WaOTyJQzvEfvR5w6t9Rnr7UAfcX2S2/59of+/S/4f5/SmTWdt5Mh+zw/cb/lkvpU8UqXEUc0Lbo5FDqR3UjIP5f5
70Tf6mTH9xv5UAEP+ph/3F/lXzv8WfFa6h4xfT43Lxaeoto0B+9K2C5/MqPwr6It8eVD/uL/ACr4p+JNtqHhzxfO+piSOS9a
S8RyO5fPH0IoAzPiTp/9gavdWMUp1C52IXCLtxJgZRcnoCepxn2p8fw+1WzutN8Pav4O1Q3A33l29tPBdM2Yz5ERiBDHaSWc
Lnr3rp9HSP4h+Mpru9VIZ7p9xiBHzlU+YJ7nBYDrX1/ZIz20DXIDzKgBbrzjkj0z7UAfnpf/AASurVExvaW4iEg3rjjLAYXt
93OPenf8IVceCNYlsXWQIIIncspXdujVj29Sfyr7d8WfDTSvFun3tjfx/uri28lTk4j+fdwFIIPJ5BzzXjmufDO10K0v7fSv
Pex2osSS3LXHkyhkhMKO3zAch9h6FjjgigD2f4Z3kl/8P/Dc0xJk+wxoc9flGBn8hXUTf6mT/db+Vc/4DsP7M8G6JbMMMLSM
n/vkY/QD/PNdBKf3Mn+438qACD/Uw/8AXNf5V5J8a38D6hpMtv4wu0s9QtU8y2bY/mSKPmKoVByCAfoevFepf2ha28cKy3Ea
sEX5c5PT0FYeu2um+K9PubGSze9jljaOSQRBVCnqN7DHP0P0oA+QPgpcNqfj3SU09V1BIR9uVS2DsVD86n+9hiR619rWusx2
0Tf2k8cEKKX+0NhECjk7j0U+/SuX8M/C3RvDE9rNp0a2twkJijFuSFWPqRk8tnPJPJrbu/7LtHeC+tLWSMJt2gA789QQ3/1+
tAHBeMfjjoPg+Bx4ee68UXl6ztbiA+ZbR7SFZvN7oGIyFzzxxVX4XaXq1vY6zf8AiHzDdapfrdsZ/uJxguijo+Sy4HPy4rtb
Dwx4ea7WTR7K2t5LeOOKO3dRtVEbeqov8KhiW+U4LcnpWm8Fs4zBGbaWEMpEeVyQMkqem4ZPXrk5oA17dgV2FfLaI7GQDgcc
Y9sdP8iny/6iT/cb+Vc2uq20Gj2raLcwtdIir5cufnUnksM8dSc/X1rV0/Uv7TsJZGiaCRVIZTnuMgj2PagCvZ6VbRwwQ3TS
STMigIeFPyjJAAGe55rTLPazRQlk+zKMk7cFfQHtj39qjsbmO7t1ad4kAVdgEgOOPvA+/wDKkN/FY2ss97Mju2TwR8w7AD/P
JoAgv7qOKR10+UJcFAMjBVQTy2Onb86zdM083sTCCWKTa4PmyfM45yMY/mf1rGtLa3W51CWNgk17KJJ8TZGVVV+UE4GBgADj
qRzmugsJoHlWO2ljVihAZXAKAd//AK1MC/ciNCi3siK6AhCAF4A6huzAc8YqjFdCHUoobhRJC6tEZMZDSNz09x1/wq5eJatD
HBcsmMlVkEmCSf4s9Qc4Oax9blltTbATRtJAVcTK4BcAhQSvqC2PcE/QAF2No7e4W2i0uC5kViqlQFIQHgnI7Dirt+WguhKQ
AJYvLf0HB2j65PB+tFpNbu0sizJGsqJOrbh8hIIPOfbp/jUc9wp0y4kuJovtAUynDAfKvTA+g/M0Af/Z]]

local AVATAR_TESTER_B64 = [[/9j/4AAQSkZJRgABAQEAYABgAAD/2wBDAAQDAwQDAwQEAwQFBAQFBgoHBgYGBg0JCggKDw0QEA8NDw4RExgUERIXEg4PFRwV
FxkZGxsbEBQdHx0aHxgaGxr/2wBDAQQFBQYFBgwHBwwaEQ8RGhoaGhoaGhoaGhoaGhoaGhoaGhoaGhoaGhoaGhoaGhoaGhoa
GhoaGhoaGhoaGhoaGhr/wAARCABAAEADASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAA
AgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6
Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXG
x8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREA
AgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5
OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPE
xcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwDlLqxg1CxltbiNWimi2NwOhFec23hn+w01
G30Qpfa/BGdk2QqwufuquTjftyxJ6cetenN8kWVG4hMgeuFzj8cYrz7wzb31ppc7arG0WpXNzLNMj/e3OMgH8K+jzmEMXiIY
e9mk2/yS9L3ueXwjhXW9pOT02Xqlv+KO5+B9zqnwu0+8l8SaXpi2lzKDcXi3PnTMSflVtoYZB4HI6817Xc/Fa2urtbTStHmn
mUeWQ8QQRkDOGLEYzz2rw3w0txYWct41hJf2ErlXSGVgyH1KZwyk8j3r0T4cX+7xNanTNLee5mZtn2+4VIkXaeMAHAHU8ZJr
88x2SU3WlOpq352X3XufeKjOhpfRG+PjFfWNpdTw+GdktuJWeQxLMY40OGlKgEBcng9e+K801vVtU8ZavZx30M1ml0v20LLb
7DMWB/eAk5fIUAEnoCBivYNB8CWHibxJe3Wrxw30EMrfaQARFM2SVAXPv1z065qx8R/D/hrwlowvrLTbeyOWkmliBaUqi/Kq
5znrgD6DvWmAo4XBVIzUL2/r7xQlyVk3qj5p8R+CL26la5FiPtsThmXaClxjowH971BHNdt4P8J/8JLoGoXOuXK6FfwbY7S0
nhKtdyEEnbnsAPfniqviHXNU0qW1ia8mt3ngWYobZYZY1IGA2BkHr6dKwv8AhIdSiQyPeTXMYBbbLISCB3B7Eeor6iOCpV6X
NSem6TV0vl1X9IqtlmHxL9pCTXp/V/uNlVyi56bR/KsXVrVo51mRSVIGcDoRXRIjMEVFLEgYAGT0ra0jwc/iXT9Tlmma3t7Q
KHZB8wds7T7AEcmvtsbKnToSnUdrH4vw7jK2FzKnKmr30a8uv3b/ACMDwleTWSRKmEtZZG2u/wB1W77T3B4yprT8TXE9xNaW
eh6fdzTxTiVp4gVOP48Z4II9iOmOlcx4a1eyu4GtoIZdQEkrL59lPsyRwQyEY7enevW/hz4XtNf1aT7Tc3ViYYFEkFteOm8A
nA7EH1xXxmOUPdqVLuPkfvFdqUOa+h3vwz1yW5shpd34bm8PtbxAwny22SoOOWPJbvycnNcR+0B41k8N6h4btbQJ9qmul2LI
AwZOWc49sKM+tdnrV14d+Ef2jW9V1TUbqW8jW1s9PmuDczzvnKxwKecknnt3J4rwr4iLNrF1c+IPGIhttYEsVskQfMdkGyVg
U+oG3ce7E+1eFFUquJjyK0W1ueXBKdRJHH3ktxqt3dXDsZLmQI6Dk5yPuj8sVv6Todncaa093DIAAVuIw+NuVyG+uP5VU8Ih
G1u2uZFzFbblnbGVjxyCx7Yz1PrXW2trJPqV5Do08DLMxl3Z3JsU7iOPZ8V9bWr0MHRdSbtGKu/JHvXhTje+x6D4G1nwj8P7
q31N74+ItWlgVEghtyiwMwGdrN1bsDjA5rm/GEWq3s9xfaLK+m+ILe/kkuxAAGkt3BZMDo6/KqkdCd3Q153Es0kTSRI7LEis
7KOEHQE+nNei6drY1HQ7XUZmY3mlkJcOv3mhP3gfww490rxMZXq1pc8pXvv+h8vichwuVUo/Vlot76tN/wCY7TfhFZeJ7261
zSVgTUdWiSaa0jm8nc6g/v4CeDuBG5eoI5xXBfED4e+NjJbf8I7r1/peowAxzwXc7wllB4II4Pfn0PWvSI9Tk8GJI0scl54f
aT7SDbgubbJyXULzs5yGXlckemfYNLuY/HOjW9/p8lh4osQv7mU3XlTRZ7MQCjfXAPqM15/PNx5VLTt0MIYmUIezlrE8K+B3
wnm0p4vGvxH1V9c8QANHp6XExl8kjI+UNyWJHFdvcfC+x1uyktfG1vDqMrSrc3Ni8/lQwvncDcSjkf8AXNcsR6Ctjxf4xh8I
WafbNQ0zw+qgp5sUgnnGeqxnaq7j0yqs3vVHwMYPFMLGO3uLuQkm3s/MYeXnnzLmQZEZPUrkyHvjpWShZ3erIlXfK4x0TJ9c
lttM8OnS/CmmjUpWBt7W3tbT7PaCUg4WKFeXOATvkJxjOa8a8VreeA410vUrO40zUJYEkbdOkpROTtDL3PcZzivdry4g8CQT
fY9TiutSt1eKS/khVbexLkFkjjH35W+UYJJAAB/unzbxD4fg8X2arq010XjMkqyO4MjO4G53OOSdo46ADArLE4L64lfVrW3R
+qNcJg6+MbVFfP8A4JF8RTZeF/hK0+jQRW6z/ZyrFQzndLEDuY9Wxn2Hauc8L2epWarquizRzMGaOW2bjcv90/zrB8ZX2tfF
TRtG0LQBZ22mWBjmvFabbPL5fIUJ68Zx1J6dK3/AV75d3d2ruoV0EgG4dQcfyNZ5JGboTVWV22763fzPrcujHEe0hU1i7F7S
PiboOkyahC1q+li2l3XmlX9s7xRsf+Wsbx5eMH1A2nutXnPgTxAWvtLXUNDmul3NLol/CDLnuGLx5/4EpqLxX4Ut/EAjvLOS
G21i2UiGckYkXvFJjqp/MHkVzNnq2iaav2HUtDSy1GIYljVlXef7w7MD/eGa9j6ulszlnkVNTa57Lp/X9dz0jQ9E+GGllL2/
8J6prGoR8/2l4gv4p2H/AAIykKPYLW7f/FSGWzXTvBdrHJaKCDBpWba1jHfzLoqPxWJNx/vd68Wl8Q6M9xHBbaTaTXDsNkUj
h2Y/7g612unW95dokmsyQwxrjZZxYVR6bsdfpVRo92OjkFJy9+pdeWhOLSfVr6HUtXkSYWyhbO3gj8q2t/eOPn1+8xLHkk81
oyuI4ZGY4AU/yre8PRRyC4aaYeVMDAY94CycbufpgEehrA8VQPo9jLMjxyLhlX5hkSEfIPxySD7dq4aeZYf61LC3s1+P/BPa
oVsPhpPDxXKlt/Xc/9k=]]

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
	makeLabel({
		Text = "BLACKFLASH",
		Font = FONT_BOLD,
		TextSize = 8,
		TextColor3 = COLORS.Accent,
		Position = UDim2.fromOffset(68, 43),
		Size = UDim2.fromOffset(114, 12),
		Parent = sidebar,
	})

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
		entry.button.BackgroundColor3 = COLORS.Accent
		entry.button.BackgroundTransparency = active and 0 or 1
		entry.gradient.Enabled = active == true
		entry.stroke.Transparency = active and 0 or 1
		entry.stroke.Color = active and COLORS.AccentSoft or COLORS.Stroke
		entry.marker.BackgroundTransparency = active and 0 or 1
		entry.label.TextColor3 = active and COLORS.Ink or COLORS.Muted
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
		button.MouseEnter:Connect(function()
			if button:GetAttribute("Active") == true then
				return
			end
			button.BackgroundColor3 = COLORS.PanelHover
			button.BackgroundTransparency = 0
			stroke.Transparency = 0
			stroke.Color = COLORS.Stroke
			label.TextColor3 = COLORS.Text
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
	stroked(restoreChip, COLORS.AccentSoft, 1)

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
	local hideStroke = stroked(hideButton, COLORS.Stroke, 1)

	local function makePage(id: any)
		local page = makeInstance("Frame", {
			Name = id,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1),
			Visible = false,
			Parent = content,
		})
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
			button.BackgroundColor3 = hoverColor
			stroke.Color = hoverStroke
		end)
		button.MouseLeave:Connect(function()
			button.BackgroundColor3 = baseColor
			stroke.Color = baseStroke
		end)
	end

	local function accentButton(props: any)
		local button = makeButton(props)
		rounded(button, 11)
		makeGradient(button, COLORS.AccentHover, COLORS.Violet, 45)
		local stroke = stroked(button, COLORS.AccentSoft, 1)
		button.MouseEnter:Connect(function()
			stroke.Color = Color3.fromRGB(255, 220, 230)
		end)
		button.MouseLeave:Connect(function()
			stroke.Color = COLORS.AccentSoft
		end)
		return button, stroke
	end

	local homePage = makePage("home")
	pageHeader(homePage, "Home", "Auto BlackFlash suite for The Strongest Battlegrounds")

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
		Text = "SkibidiAndSigma <font color=\"rgb(245,143,168)\">BlackFlash</font>",
		RichText = true,
		Font = FONT_HEAD,
		TextSize = 26,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(38, 16),
		Size = UDim2.fromOffset(410, 32),
		Parent = hero,
	})
	makeLabel({
		Text = "The Strongest Battlegrounds",
		Font = FONT_BODY,
		TextSize = 11,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(38, 48),
		Size = UDim2.fromOffset(360, 16),
		Parent = hero,
	})
	local homeStateChip = makeInstance("Frame", {
		BackgroundColor3 = Color3.fromRGB(24, 23, 34),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(38, 80),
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
	keycapButton.MouseEnter:Connect(function()
		if keycapGradient.Enabled ~= true and keycapButton.Text ~= "..." then
			keycapButton.BackgroundColor3 = Color3.fromRGB(42, 39, 60)
		end
	end)
	keycapButton.MouseLeave:Connect(function()
		if keycapGradient.Enabled ~= true and keycapButton.Text ~= "..." then
			keycapButton.BackgroundColor3 = Color3.fromRGB(34, 32, 48)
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
		Text = "Camera aims your view at the target.",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(20, 40),
		Size = UDim2.fromOffset(230, 14),
		Parent = modeCard,
	})
	makeLabel({
		Text = "Silent keeps the camera still.",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(20, 56),
		Size = UDim2.fromOffset(200, 14),
		Parent = modeCard,
	})
	local modeDropButton = makeButton({
		Text = "",
		BackgroundColor3 = Color3.fromRGB(34, 32, 48),
		Position = UDim2.fromOffset(190, 30),
		Size = UDim2.fromOffset(100, 36),
		Parent = modeCard,
	})
	rounded(modeDropButton, 10)
	local modeDropStroke = stroked(modeDropButton, COLORS.Stroke, 1)
	modeDropButton.MouseEnter:Connect(function()
		modeDropStroke.Color = COLORS.Accent
	end)
	modeDropButton.MouseLeave:Connect(function()
		modeDropStroke.Color = COLORS.Stroke
	end)
	local modeDropLabel = makeLabel({
		Text = "Silent",
		Font = FONT_BOLD,
		TextSize = 11,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(14, 10),
		Size = UDim2.fromOffset(62, 16),
		Parent = modeDropButton,
	})
	local chevron = makeLabel({
		Text = "v",
		Font = FONT_BOLD,
		TextSize = 10,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(74, 9),
		Size = UDim2.fromOffset(16, 16),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = modeDropButton,
	})

	local modeList = makeInstance("Frame", {
		BackgroundColor3 = Color3.fromRGB(26, 25, 38),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(490, 336),
		Size = UDim2.fromOffset(150, 84),
		Visible = false,
		ZIndex = 30,
		Parent = mainPage,
	})
	rounded(modeList, 12)
	stroked(modeList, COLORS.Stroke, 1)

	local function setModeListVisible(open: any)
		modeList.Visible = open == true
		chevron.Text = modeList.Visible and "^" or "v"
	end

	modeDropButton.MouseButton1Click:Connect(function()
		setModeListVisible(not modeList.Visible)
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
		optionButton.MouseEnter:Connect(function()
			if optionButton:GetAttribute("Active") ~= true then
				optionButton.BackgroundColor3 = COLORS.PanelHover
				optionButton.BackgroundTransparency = 0
				optionLabel.TextColor3 = COLORS.Text
			end
		end)
		optionButton.MouseLeave:Connect(function()
			if optionButton:GetAttribute("Active") ~= true then
				optionButton.BackgroundTransparency = 1
				optionLabel.TextColor3 = COLORS.Muted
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
	pageHeader(settingsPage, "Settings", "Interface, keybind, and session controls")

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

	local settingsSessionCard = card(settingsPage, 28, 214, 632, 124, Color3.fromRGB(28, 28, 42), Color3.fromRGB(21, 21, 32))
	makeLabel({
		Text = "Session Controls",
		Font = FONT_HEAD,
		TextSize = 16,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(22, 22),
		Size = UDim2.fromOffset(240, 22),
		Parent = settingsSessionCard,
	})
	makeLabel({
		Text = "Rejoin the same server or hop to a new region.",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(22, 46),
		Size = UDim2.fromOffset(300, 14),
		Parent = settingsSessionCard,
	})
	makeLabel({
		Text = "Region lookup uses RoValra public data.",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(22, 62),
		Size = UDim2.fromOffset(300, 14),
		Parent = settingsSessionCard,
	})
	local settingsRejoin = accentButton({
		Text = "Rejoin Server",
		Font = FONT_BOLD,
		TextSize = 11,
		TextColor3 = COLORS.Ink,
		BackgroundColor3 = COLORS.Accent,
		Position = UDim2.fromOffset(336, 44),
		Size = UDim2.fromOffset(128, 36),
		Parent = settingsSessionCard,
	})
	settingsRejoin.MouseButton1Click:Connect(function()
		pcall(rejoinServer)
	end)
	local settingsHop = makeButton({
		Text = "Server Hop",
		Font = FONT_BOLD,
		TextSize = 11,
		TextColor3 = COLORS.Text,
		BackgroundColor3 = COLORS.Panel,
		Position = UDim2.fromOffset(476, 44),
		Size = UDim2.fromOffset(134, 36),
		Parent = settingsSessionCard,
	})
	rounded(settingsHop, 11)
	local settingsHopStroke = stroked(settingsHop, COLORS.Stroke, 1)
	hoverButton(settingsHop, settingsHopStroke, COLORS.Panel, COLORS.PanelHover, COLORS.Stroke, COLORS.Accent)
	settingsHop.MouseButton1Click:Connect(function()
		task.spawn(function()
			pcall(hopServer)
		end)
	end)

	local aboutCard = card(settingsPage, 28, 354, 632, 140, Color3.fromRGB(28, 28, 42), Color3.fromRGB(21, 21, 32))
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
		Text = "SkibidiAndSigma 2.0 - Auto BlackFlash suite",
		Font = FONT_BOLD,
		TextSize = 11,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(22, 48),
		Size = UDim2.fromOffset(400, 16),
		Parent = aboutCard,
	})
	makeLabel({
		Text = "Built for The Strongest Battlegrounds.",
		Font = FONT_BODY,
		TextSize = 10,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(22, 66),
		Size = UDim2.fromOffset(400, 14),
		Parent = aboutCard,
	})
	makeLabel({
		Text = "M1 block logic inspired by Ayer @aristooey (MIT).",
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

	local ownerUri = loadEmbeddedAsset("owner", "sigmaandskibidi_owner.jpg", AVATAR_OWNER_B64)
	local testerUri = loadEmbeddedAsset("tester", "sigmaandskibidi_tester.jpg", AVATAR_TESTER_B64)
	local credits = {
		{
			role = "OWNER",
			name = "@amysteryman765",
			sub = "Creator",
			initial = "A",
			colorA = Color3.fromRGB(252, 170, 190),
			colorB = Color3.fromRGB(190, 110, 220),
			image = ownerUri,
		},
		{
			role = "HELPER",
			name = "DeepSeek V4.1",
			sub = "Script helper",
			initial = "D",
			colorA = Color3.fromRGB(130, 150, 245),
			colorB = Color3.fromRGB(180, 120, 235),
			image = nil,
		},
		{
			role = "TESTER",
			name = "@drunkborne",
			sub = "Testing",
			initial = "T",
			colorA = Color3.fromRGB(245, 170, 110),
			colorB = Color3.fromRGB(205, 95, 130),
			image = testerUri,
		},
		{
			role = "MIT",
			name = "Ayer @aristooey",
			sub = "M1 block logic",
			initial = "M",
			colorA = Color3.fromRGB(115, 205, 185),
			colorB = Color3.fromRGB(80, 125, 210),
			image = nil,
		},
	}

	for creditIndex, info in ipairs(credits) do
		local x = 22 + (creditIndex - 1) * 150
		local avatar = makeInstance("Frame", {
			BackgroundColor3 = Color3.fromRGB(34, 30, 46),
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(x, 74),
			Size = UDim2.fromOffset(40, 40),
			ClipsDescendants = true,
			Parent = creditsCard,
		})
		rounded(avatar, 20)
		stroked(avatar, COLORS.Stroke, 1)
		if info.image then
			makeInstance("ImageLabel", {
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Image = info.image,
				ScaleType = Enum.ScaleType.Crop,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 2,
				Parent = avatar,
			})
		else
			local fill = makeInstance("Frame", {
				BackgroundColor3 = info.colorA,
				BorderSizePixel = 0,
				Size = UDim2.fromScale(1, 1),
				ClipsDescendants = true,
				Parent = avatar,
			})
			rounded(fill, 20)
			makeGradient(fill, info.colorA, info.colorB, 45)
			makeLabel({
				Text = info.initial,
				Font = FONT_HEAD,
				TextSize = 16,
				TextColor3 = COLORS.Ink,
				Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Center,
				ZIndex = 2,
				Parent = fill,
			})
		end
		makeLabel({
			Text = info.role,
			Font = FONT_BOLD,
			TextSize = 8,
			TextColor3 = COLORS.Accent,
			Position = UDim2.fromOffset(x + 50, 72),
			Size = UDim2.fromOffset(94, 12),
			Parent = creditsCard,
		})
		makeLabel({
			Text = info.name,
			Font = FONT_BOLD,
			TextSize = 10,
			TextColor3 = COLORS.Text,
			Position = UDim2.fromOffset(x + 50, 84),
			Size = UDim2.fromOffset(98, 16),
			Parent = creditsCard,
		})
		makeLabel({
			Text = info.sub,
			Font = FONT_BODY,
			TextSize = 8,
			TextColor3 = COLORS.Dim,
			Position = UDim2.fromOffset(x + 50, 100),
			Size = UDim2.fromOffset(94, 12),
			Parent = creditsCard,
		})
	end

	hideButton.MouseEnter:Connect(function()
		hideButton.BackgroundColor3 = Color3.fromRGB(32, 30, 46)
		hideStroke.Color = COLORS.Stroke
		hideButton.TextColor3 = COLORS.Text
	end)
	hideButton.MouseLeave:Connect(function()
		hideButton.BackgroundColor3 = COLORS.Panel
		hideStroke.Color = COLORS.Stroke
		hideButton.TextColor3 = COLORS.Muted
	end)
	hideButton.MouseButton1Click:Connect(function()
		local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		local pos = window.AbsolutePosition
		window.Visible = false
		restoreChip.Position = UDim2.fromOffset(
			math.clamp(pos.X + 14, 8, math.max(viewport.X - 74, 8)),
			math.clamp(pos.Y + 14, 8, math.max(viewport.Y - 50, 8))
		)
		restoreChip.Visible = true
	end)
	restoreChip.MouseButton1Click:Connect(function()
		restoreChip.Visible = false
		window.Visible = true
	end)
	restoreChip.MouseEnter:Connect(function()
		restoreChip.Size = UDim2.fromOffset(60, 36)
	end)
	restoreChip.MouseLeave:Connect(function()
		restoreChip.Size = UDim2.fromOffset(56, 34)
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
			page.Visible = active
			if active then
				page.Position = UDim2.fromOffset(10, 0)
				TweenService:Create(page, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Position = UDim2.fromOffset(0, 0)}):Play()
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
			entry.button.BackgroundTransparency = active and 0 or 1
			entry.button.BackgroundColor3 = active and COLORS.Accent or COLORS.PanelHover
			entry.label.TextColor3 = active and COLORS.Ink or COLORS.Muted
			entry.stroke.Transparency = active and 0 or 1
			entry.stroke.Color = COLORS.AccentSoft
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
			keycapButton.TextColor3 = COLORS.Accent
			keycapButton.BackgroundColor3 = Color3.fromRGB(34, 32, 48)
			keycapGradient.Enabled = false
			keycapStroke.Color = COLORS.Accent
		else
			keycapButton.Text = keyLabel(ToggleKey)
			keycapButton.TextColor3 = active and COLORS.Ink or COLORS.Text
			keycapButton.BackgroundColor3 = active and COLORS.Accent or Color3.fromRGB(34, 32, 48)
			keycapGradient.Enabled = active
			keycapStroke.Color = active and COLORS.AccentSoft or COLORS.Stroke
		end
		if capturingGui then
			guiKeyButton.Text = "..."
			guiKeyButton.TextColor3 = COLORS.Accent
			guiKeyButton.BackgroundColor3 = Color3.fromRGB(34, 32, 48)
			guiKeyStroke.Color = COLORS.Accent
		else
			guiKeyButton.Text = keyLabel(GuiToggleKey)
			guiKeyButton.TextColor3 = COLORS.Text
			guiKeyButton.BackgroundColor3 = Color3.fromRGB(34, 32, 48)
			guiKeyStroke.Color = COLORS.Stroke
		end
	end
	guiCallbacks.refreshKeycap = refreshers.keycap

	refreshers.enabled = function(enabled: any)
		local on = enabled == true
		autoSwitchGradient.Enabled = on
		autoSwitch.BackgroundColor3 = on and COLORS.Accent or Color3.fromRGB(38, 40, 56)
		autoSwitchStroke.Color = on and COLORS.AccentSoft or COLORS.Stroke
		local knobX = on and 32 or 4
		TweenService:Create(autoKnob, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Position = UDim2.fromOffset(knobX, 4)}):Play()
		autoStateLabel.Text = on and "ON" or "OFF"
		autoStateLabel.TextColor3 = on and COLORS.Accent or COLORS.Muted
		homeStateLabel.Text = on and "Auto BlackFlash: ON" or "Auto BlackFlash: OFF"
		homeStateLabel.TextColor3 = on and COLORS.Text or COLORS.Muted
		homeStateDot.BackgroundColor3 = on and COLORS.Accent or COLORS.Dim
		homeStateStroke.Color = on and Color3.fromRGB(120, 70, 92) or COLORS.Stroke
		statusDot.BackgroundColor3 = chainArmed and COLORS.Accent or (on and COLORS.Success or COLORS.Dim)
		refreshers.keycap()
		if guiStatusLabel and guiStatusLabel.Parent then
			guiStatusLabel.TextColor3 = chainArmed and COLORS.Accent or COLORS.Muted
		end
		refreshStatus()
	end
	guiCallbacks.refreshEnabled = refreshers.enabled

	guiCallbacks.onArmed = function(armed: any)
		if guiStatusLabel and guiStatusLabel.Parent then
			guiStatusLabel.TextColor3 = armed and COLORS.Accent or COLORS.Muted
		end
		statusDot.BackgroundColor3 = armed and COLORS.Accent or (autoEnabled and COLORS.Success or COLORS.Dim)
	end

	guiCallbacks.toggleGui = function()
		restoreChip.Visible = false
		window.Visible = not window.Visible
		setModeListVisible(false)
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
