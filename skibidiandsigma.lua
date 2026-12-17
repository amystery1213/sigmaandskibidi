local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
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
	CounterM1Delay = 0.1,
	M1HoldTime = 0.045,
	CounterM1MinInterval = 0.18,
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
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		if character and character.Parent then
			table.insert(list, character)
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
local guiOnArmed: (any) -> () = function(armed: any) end
local guiRefreshEnabled: (any) -> () = function(enabled: any) end
local guiRefreshMode: (any) -> () = function(mode: any) end
local guiRefreshKeycap: () -> () = function() end
local guiDestroy: () -> () = function() end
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
	local delay = math.max(CONFIG.CounterM1Delay or 0.1, 0)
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
	if now - lastReactionHandled < 0.12 then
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
		setStatus((autoEnabled and "Watching" or "Ready") .. "  ·  " .. tostring(reason), 1.4)
	else
		setStatus(chainReason)
	end
	if guiOnArmed then
		pcall(function()
			guiOnArmed(false)
		end)
	end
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
	chainReason = "Armed  ·  waiting for friend M1"
	setStatus(chainReason)
	if guiOnArmed then
		pcall(function()
			guiOnArmed(true)
		end)
	end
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
				chainReason = "Watching  ·  2 ahead"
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
	if guiRefreshEnabled then
		pcall(function()
			guiRefreshEnabled(autoEnabled)
		end)
	end
end

local function setMode(mode: any)
	local normalized = mode == "Camera" and "Camera" or "Silent"
	CONFIG.Mode = normalized
	getgenv().sigmaandskibidi_mode = normalized
	rotation.setMode(normalized)
	if normalized == "Camera" and chainArmed and lockedGuy then
		rotation.track(lockedGuy, 0.35)
	end
	if guiRefreshMode then
		pcall(function()
			guiRefreshMode(normalized)
		end)
	end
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
	if guiDestroy then
		pcall(guiDestroy)
	end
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
	if keybindChanging then
		if input.UserInputType == Enum.UserInputType.Keyboard then
			local key = input.KeyCode
			if key == Enum.KeyCode.Escape then
				keybindChanging = false
				if guiRefreshKeycap then
					pcall(guiRefreshKeycap)
				end
				return
			end
			if isShiftKey(key) or key == Enum.KeyCode.F then
				return
			end
			ToggleKey = key
			getgenv().sigmaandskibidi_keybind = key
			keybindChanging = false
			if guiRefreshKeycap then
				pcall(guiRefreshKeycap)
			end
		end
		return
	end
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == ToggleKey then
		setAutoEnabled(not autoEnabled)
	end
end)

getgenv().sigmaandskibidi_enabled = false
getgenv().sigmaandskibidi_keybind = ToggleKey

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

local BG_B64 = [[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]]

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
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
oVsPhpPDxXKlt/Xc/9k=]]


local COLORS = {
	Base = Color3.fromRGB(16, 18, 24),
	Sidebar = Color3.fromRGB(11, 13, 18),
	Accent = Color3.fromRGB(240, 138, 155),
	AccentHover = Color3.fromRGB(247, 158, 172),
	Text = Color3.fromRGB(242, 239, 246),
	Muted = Color3.fromRGB(158, 164, 181),
	Dim = Color3.fromRGB(101, 108, 126),
	Panel = Color3.fromRGB(21, 24, 32),
	PanelHover = Color3.fromRGB(28, 32, 43),
	Stroke = Color3.fromRGB(44, 48, 62),
	StrokeSoft = Color3.fromRGB(32, 35, 46),
	Ink = Color3.fromRGB(17, 18, 24),
}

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

local function makeLabel(props: any): any
	local base = {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Font = Enum.Font.Gotham,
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
		Font = Enum.Font.Gotham,
		TextColor3 = COLORS.Text,
		TextSize = 12,
		Text = "",
	}
	for key, value in pairs(props) do
		base[key] = value
	end
	return makeInstance("TextButton", base)
end

local function makeDivider(parent: any, x: any, y: any, width: any, color: any): any
	return makeInstance("Frame", {
		BackgroundColor3 = color or COLORS.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(width, 1),
		Parent = parent,
	})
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
	setStatus("Rejoining  ·  same server", 4)
	local ok = pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, jobId, LocalPlayer)
	end)
	if not ok then
		setStatus("Rejoin failed", 3)
	end
end

local function hopServer()
	setStatus("Finding region  ·  RoValra", 6)
	local ok, candidate, regionInfo = pcall(findHopCandidate)
	if not ok then
		setStatus("Region lookup failed", 3)
		return
	end
	if not candidate then
		setStatus(tostring(regionInfo or "No servers found"), 3)
		return
	end
	setStatus("Hopping  ·  " .. tostring(regionInfo or "public"), 5)
	local teleportOk = pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, candidate, LocalPlayer)
	end)
	if not teleportOk then
		setStatus("Hop failed", 3)
	end
end

local function buildGui()
	local refreshKeycap: () -> () = function() end
	local refreshMode: (any) -> () = function(mode: any) end
	local refreshEnabled: (any) -> () = function(enabled: any) end
	local modeButtons: any = {}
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
		Size = UDim2.fromOffset(900, 520),
		BackgroundColor3 = COLORS.Base,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = screenGui,
		ZIndex = 1,
	})
	rounded(window, 16)
	stroked(window, Color3.fromRGB(40, 43, 56), 1)

	local backgroundUri = loadEmbeddedAsset("background", "sigmaandskibidi_bg.jpg", BG_B64)
	if backgroundUri then
		makeInstance("ImageLabel", {
			Name = "BackgroundArt",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Image = backgroundUri,
			ScaleType = Enum.ScaleType.Fit,
			Position = UDim2.fromOffset(384, 0),
			Size = UDim2.fromOffset(292, 520),
			ZIndex = 1,
			Parent = window,
		})
	else
		local artFallback = makeInstance("Frame", {
			Name = "BackgroundArt",
			BackgroundColor3 = Color3.fromRGB(34, 26, 38),
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(384, 0),
			Size = UDim2.fromOffset(292, 520),
			ZIndex = 1,
			Parent = window,
		})
		makeInstance("UIGradient", {
			Color = ColorSequence.new(Color3.fromRGB(52, 32, 46), Color3.fromRGB(16, 18, 24)),
			Rotation = 60,
			Parent = artFallback,
		})
		makeLabel({
			Text = "S&S",
			TextSize = 58,
			TextColor3 = COLORS.Accent,
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			ZIndex = 2,
			Parent = artFallback,
		})
	end

	local function addArtFade(x: any, opaqueLeft: any)
		local fade = makeInstance("Frame", {
			BackgroundColor3 = COLORS.Base,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(x, 0),
			Size = UDim2.fromOffset(118, 520),
			ZIndex = 2,
			Parent = window,
		})
		local transparency
		if opaqueLeft then
			transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.28, 0.6),
				NumberSequenceKeypoint.new(1, 1),
			})
		else
			transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.72, 0.6),
				NumberSequenceKeypoint.new(1, 0),
			})
		end
		makeInstance("UIGradient", {
			Color = ColorSequence.new(Color3.new(1, 1, 1)),
			Transparency = transparency,
			Rotation = 0,
			Parent = fade,
		})
	end

	addArtFade(384, true)
	addArtFade(558, false)

	local sidebar = makeInstance("Frame", {
		Name = "Sidebar",
		BackgroundColor3 = COLORS.Sidebar,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(156, 520),
		ZIndex = 8,
		Parent = window,
	})
	makeInstance("Frame", {
		BackgroundColor3 = COLORS.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(155, 0),
		Size = UDim2.fromOffset(1, 520),
		ZIndex = 9,
		Parent = window,
	})

	local logoTile = makeInstance("Frame", {
		BackgroundColor3 = Color3.fromRGB(30, 20, 27),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(18, 20),
		Size = UDim2.fromOffset(32, 32),
		Parent = sidebar,
	})
	rounded(logoTile, 9)
	stroked(logoTile, Color3.fromRGB(92, 52, 63), 1)
	makeLabel({
		Text = "S&S",
		TextSize = 9,
		TextColor3 = COLORS.Accent,
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		Parent = logoTile,
	})
	makeLabel({
		Text = "SkibidiAndSigma",
		TextSize = 10,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(58, 22),
		Size = UDim2.fromOffset(92, 16),
		Parent = sidebar,
	})
	makeLabel({
		Text = "BLACKFLASH",
		TextSize = 8,
		TextColor3 = COLORS.Accent,
		Position = UDim2.fromOffset(58, 38),
		Size = UDim2.fromOffset(92, 12),
		Parent = sidebar,
	})
	makeDivider(sidebar, 18, 76, 120, COLORS.StrokeSoft)
	makeLabel({
		Text = "MENU",
		TextSize = 9,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(20, 94),
		Size = UDim2.fromOffset(80, 12),
		Parent = sidebar,
	})
	local homeTab = makeInstance("Frame", {
		BackgroundColor3 = Color3.fromRGB(20, 23, 32),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 112),
		Size = UDim2.fromOffset(132, 36),
		Parent = sidebar,
	})
	rounded(homeTab, 10)
	stroked(homeTab, COLORS.StrokeSoft, 1)
	local activeBar = makeInstance("Frame", {
		BackgroundColor3 = COLORS.Accent,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 120),
		Size = UDim2.fromOffset(3, 20),
		Parent = sidebar,
	})
	rounded(activeBar, 2)
	local diamond = makeInstance("Frame", {
		BackgroundColor3 = COLORS.Accent,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(30, 130),
		Size = UDim2.fromOffset(7, 7),
		Rotation = 45,
		Parent = sidebar,
	})
	rounded(diamond, 1)
	makeLabel({
		Text = "Home",
		TextSize = 13,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(44, 121),
		Size = UDim2.fromOffset(80, 18),
		Parent = sidebar,
	})

	makeDivider(sidebar, 18, 446, 120, COLORS.StrokeSoft)
	local keybindPanel = makeInstance("Frame", {
		BackgroundColor3 = Color3.fromRGB(16, 18, 26),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 456),
		Size = UDim2.fromOffset(132, 38),
		Parent = sidebar,
	})
	rounded(keybindPanel, 9)
	stroked(keybindPanel, COLORS.StrokeSoft, 1)
	local keycapButton = makeButton({
		Text = keyLabel(ToggleKey),
		TextSize = 9,
		TextScaled = true,
		TextColor3 = COLORS.Text,
		BackgroundColor3 = Color3.fromRGB(26, 29, 40),
		Position = UDim2.fromOffset(8, 7),
		Size = UDim2.fromOffset(44, 24),
		Parent = keybindPanel,
	})
	rounded(keycapButton, 6)
	local keycapStroke = stroked(keycapButton, Color3.fromRGB(52, 56, 72), 1)
	makeInstance("UITextSizeConstraint", {
		MaxTextSize = 9,
		MinTextSize = 6,
		Parent = keycapButton,
	})
	local toggleLabel = makeLabel({
		Text = "toggle",
		TextSize = 11,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(66, 12),
		Size = UDim2.fromOffset(56, 14),
		Parent = keybindPanel,
	})
	makeLabel({
		Text = "regions · rovalra.com",
		TextSize = 9,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(20, 500),
		Size = UDim2.fromOffset(124, 12),
		Parent = sidebar,
	})

	local content = makeInstance("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 3,
		Parent = window,
	})

	makeLabel({
		Text = "SkibidiAndSigma <font color=\"rgb(240,138,155)\">Blackflash</font>",
		RichText = true,
		TextSize = 38,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(184, 41),
		Size = UDim2.fromOffset(640, 48),
		Parent = content,
	})
	makeLabel({
		Text = "The Strongest Battlegrounds",
		TextSize = 20,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(184, 112),
		Size = UDim2.fromOffset(360, 28),
		Parent = content,
	})
	makeLabel({
		Text = "PLAYERS",
		TextSize = 9,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(184, 170),
		Size = UDim2.fromOffset(120, 12),
		Parent = content,
	})
	local playerCountLabel = makeLabel({
		Text = "",
		RichText = true,
		TextSize = 32,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(184, 186),
		Size = UDim2.fromOffset(140, 40),
		Parent = content,
	})
	makeLabel({
		Text = "in this server",
		TextSize = 12,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(184, 232),
		Size = UDim2.fromOffset(160, 16),
		Parent = content,
	})
	makeDivider(content, 184, 263, 224, COLORS.StrokeSoft)

	local function hookHover(target: any, idleColor: any, hoverColor: any, stroke: any, strokeIdle: any, strokeHover: any)
		target.MouseEnter:Connect(function()
			target.BackgroundColor3 = hoverColor
			if stroke and strokeHover then
				stroke.Color = strokeHover
			end
		end)
		target.MouseLeave:Connect(function()
			target.BackgroundColor3 = idleColor
			if stroke and strokeIdle then
				stroke.Color = strokeIdle
			end
		end)
		target.MouseButton1Down:Connect(function()
			target.BackgroundColor3 = idleColor
		end)
		target.MouseButton1Up:Connect(function()
			target.BackgroundColor3 = hoverColor
		end)
	end

	local rejoinButton = makeButton({
		Text = "Rejoin Server",
		TextSize = 14,
		TextColor3 = COLORS.Ink,
		BackgroundColor3 = COLORS.Accent,
		Position = UDim2.fromOffset(184, 282),
		Size = UDim2.fromOffset(224, 38),
		Parent = content,
	})
	rounded(rejoinButton, 10)
	local rejoinStroke = stroked(rejoinButton, Color3.fromRGB(252, 162, 176), 1)
	hookHover(rejoinButton, COLORS.Accent, COLORS.AccentHover, rejoinStroke, Color3.fromRGB(252, 162, 176), Color3.fromRGB(255, 186, 198))
	rejoinButton.MouseButton1Click:Connect(function()
		pcall(rejoinServer)
	end)

	local hopButton = makeButton({
		Text = "Server Hop",
		TextSize = 14,
		TextColor3 = COLORS.Text,
		BackgroundColor3 = COLORS.Panel,
		Position = UDim2.fromOffset(184, 330),
		Size = UDim2.fromOffset(224, 38),
		Parent = content,
	})
	rounded(hopButton, 10)
	local hopStroke = stroked(hopButton, COLORS.Stroke, 1)
	hookHover(hopButton, COLORS.Panel, COLORS.PanelHover, hopStroke, COLORS.Stroke, Color3.fromRGB(96, 72, 84))
	hopButton.MouseButton1Click:Connect(function()
		task.spawn(function()
			pcall(hopServer)
		end)
	end)

	local statusLabel = makeLabel({
		Text = "Ready",
		TextSize = 12,
		TextColor3 = COLORS.Muted,
		Position = UDim2.fromOffset(184, 380),
		Size = UDim2.fromOffset(360, 16),
		Parent = content,
	})
	guiStatusLabel = statusLabel

	makeLabel({
		Text = "MODE",
		TextSize = 9,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(184, 406),
		Size = UDim2.fromOffset(80, 12),
		Parent = content,
	})

	local function makeModeButton(value: any, x: any): any
		local modeButton = makeButton({
			Text = value,
			TextSize = 11,
			TextColor3 = COLORS.Muted,
			BackgroundColor3 = COLORS.Panel,
			Position = UDim2.fromOffset(x, 422),
			Size = UDim2.fromOffset(108, 28),
			Parent = content,
		})
		rounded(modeButton, 8)
		local modeStroke = stroked(modeButton, COLORS.Stroke, 1)
		modeButtons[value] = {button = modeButton, stroke = modeStroke}
		modeButton.MouseButton1Click:Connect(function()
			setMode(value)
		end)
		modeButton.MouseEnter:Connect(function()
			if modeButton:GetAttribute("Active") ~= true then
				modeButton.BackgroundColor3 = COLORS.PanelHover
				modeStroke.Color = Color3.fromRGB(72, 62, 74)
			end
		end)
		modeButton.MouseLeave:Connect(function()
			if modeButton:GetAttribute("Active") ~= true then
				modeButton.BackgroundColor3 = COLORS.Panel
				modeStroke.Color = COLORS.Stroke
			end
		end)
		return modeButton
	end

	makeModeButton("Silent", 184)
	makeModeButton("Camera", 300)

	local ownerUri = loadEmbeddedAsset("owner", "sigmaandskibidi_owner.jpg", AVATAR_OWNER_B64)
	local testerUri = loadEmbeddedAsset("tester", "sigmaandskibidi_tester.jpg", AVATAR_TESTER_B64)

	local function createAvatar(x: any, y: any, size: any, initial: any, imageUri: any, fillColor: any, textColor: any, strokeColor: any): any
		local frame = makeInstance("Frame", {
			BackgroundColor3 = fillColor,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(size, size),
			ClipsDescendants = true,
			Parent = content,
		})
		rounded(frame, size / 2)
		stroked(frame, strokeColor, 1)
		if imageUri then
			makeInstance("ImageLabel", {
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Image = imageUri,
				ScaleType = Enum.ScaleType.Crop,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 2,
				Parent = frame,
			})
		else
			makeLabel({
				Text = initial,
				TextSize = math.floor(size * 0.44),
				TextColor3 = textColor,
				Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Center,
				ZIndex = 2,
				Parent = frame,
			})
		end
		return frame
	end

	makeLabel({
		Text = "CREDITS",
		TextSize = 9,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(682, 122),
		Size = UDim2.fromOffset(100, 12),
		Parent = content,
	})
	createAvatar(682, 146, 34, "A", ownerUri, Color3.fromRGB(34, 37, 50), COLORS.Text, COLORS.Stroke)
	makeLabel({
		Text = "OWNER",
		TextSize = 8,
		TextColor3 = COLORS.Accent,
		Position = UDim2.fromOffset(726, 145),
		Size = UDim2.fromOffset(140, 11),
		Parent = content,
	})
	makeLabel({
		Text = "@amysteryman765",
		TextSize = 13,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(726, 157),
		Size = UDim2.fromOffset(150, 18),
		Parent = content,
	})
	createAvatar(682, 190, 34, "D", nil, Color3.fromRGB(30, 20, 27), COLORS.Accent, Color3.fromRGB(118, 66, 80))
	makeLabel({
		Text = "HELPER",
		TextSize = 8,
		TextColor3 = COLORS.Accent,
		Position = UDim2.fromOffset(726, 189),
		Size = UDim2.fromOffset(140, 11),
		Parent = content,
	})
	makeLabel({
		Text = "DeepSeek V4.1 Flash",
		TextSize = 13,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(726, 201),
		Size = UDim2.fromOffset(150, 18),
		Parent = content,
	})
	makeDivider(content, 682, 234, 194, COLORS.StrokeSoft)
	makeLabel({
		Text = "TESTERS",
		TextSize = 9,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(682, 246),
		Size = UDim2.fromOffset(100, 12),
		Parent = content,
	})
	createAvatar(682, 265, 30, "T", testerUri, Color3.fromRGB(34, 37, 50), COLORS.Text, COLORS.Stroke)
	makeLabel({
		Text = "TESTER",
		TextSize = 8,
		TextColor3 = COLORS.Accent,
		Position = UDim2.fromOffset(722, 264),
		Size = UDim2.fromOffset(140, 11),
		Parent = content,
	})
	makeLabel({
		Text = "@drunkborne",
		TextSize = 12,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(722, 276),
		Size = UDim2.fromOffset(150, 17),
		Parent = content,
	})
	makeLabel({
		Text = "OPEN SOURCE",
		TextSize = 9,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(682, 322),
		Size = UDim2.fromOffset(120, 12),
		Parent = content,
	})
	createAvatar(682, 342, 30, "A", nil, Color3.fromRGB(22, 24, 36), COLORS.Accent, Color3.fromRGB(64, 68, 88))
	makeLabel({
		Text = "Ayer · @aristooey",
		TextSize = 11,
		TextColor3 = COLORS.Text,
		Position = UDim2.fromOffset(722, 341),
		Size = UDim2.fromOffset(154, 15),
		Parent = content,
	})
	makeLabel({
		Text = "M1 block logic · MIT",
		TextSize = 9,
		TextColor3 = COLORS.Dim,
		Position = UDim2.fromOffset(722, 355),
		Size = UDim2.fromOffset(154, 12),
		Parent = content,
	})

	local hideButton = makeButton({
		Text = "–",
		TextSize = 16,
		TextColor3 = COLORS.Muted,
		BackgroundColor3 = COLORS.Base,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(862, 14),
		Size = UDim2.fromOffset(24, 24),
		ZIndex = 15,
		Parent = window,
	})
	rounded(hideButton, 6)

	local restoreChip = makeButton({
		Text = "S&S",
		TextSize = 11,
		TextColor3 = COLORS.Accent,
		BackgroundColor3 = COLORS.Base,
		Position = UDim2.fromOffset(20, 20),
		Size = UDim2.fromOffset(70, 26),
		Visible = false,
		ZIndex = 20,
		Parent = screenGui,
	})
	rounded(restoreChip, 8)
	stroked(restoreChip, Color3.fromRGB(118, 66, 80), 1)

	hideButton.MouseEnter:Connect(function()
		hideButton.BackgroundTransparency = 0
		hideButton.BackgroundColor3 = Color3.fromRGB(25, 28, 38)
		hideButton.TextColor3 = COLORS.Text
	end)
	hideButton.MouseLeave:Connect(function()
		hideButton.BackgroundTransparency = 1
		hideButton.TextColor3 = COLORS.Muted
	end)
	hideButton.MouseButton1Click:Connect(function()
		local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		local originX, originY = window.AbsolutePosition.X, window.AbsolutePosition.Y
		hideButton.BackgroundTransparency = 1
		hideButton.TextColor3 = COLORS.Muted
		window.Visible = false
		restoreChip.Position = UDim2.fromOffset(
			math.clamp(originX + 14, 8, math.max(viewport.X - 78, 8)),
			math.clamp(originY + 14, 8, math.max(viewport.Y - 34, 8))
		)
		restoreChip.Visible = true
	end)
	restoreChip.MouseButton1Click:Connect(function()
		restoreChip.Visible = false
		window.Visible = true
	end)

	local dragBar = makeButton({
		Text = "",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(156, 0),
		Size = UDim2.fromOffset(744, 46),
		ZIndex = 12,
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

	keycapButton.MouseButton1Click:Connect(function()
		keybindChanging = not keybindChanging
		if keybindChanging then
			setStatus("Press any key  ·  Esc cancels", 2.5)
		else
			setStatus(chainReason)
		end
		refreshKeycap()
	end)

	local maxPlayers = Players.MaxPlayers > 0 and Players.MaxPlayers or 15
	local function updatePlayerCount()
		local current = #Players:GetPlayers()
		playerCountLabel.Text = string.format("<font color=\"rgb(242,239,246)\">%d</font><font color=\"rgb(158,164,181)\">/%d</font>", current, maxPlayers)
	end
	updatePlayerCount()
	table.insert(guiConnections, Players.PlayerAdded:Connect(function()
		updatePlayerCount()
	end))
	table.insert(guiConnections, Players.PlayerRemoving:Connect(function()
		task.defer(updatePlayerCount)
	end))

	refreshMode = function(mode: any)
		for value, entry in pairs(modeButtons) do
			local active = value == mode
			entry.button:SetAttribute("Active", active)
			if active then
				entry.button.BackgroundColor3 = COLORS.Accent
				entry.button.TextColor3 = COLORS.Ink
				entry.stroke.Color = Color3.fromRGB(252, 162, 176)
			else
				entry.button.BackgroundColor3 = COLORS.Panel
				entry.button.TextColor3 = COLORS.Muted
				entry.stroke.Color = COLORS.Stroke
			end
		end
	end
	guiRefreshMode = refreshMode

	refreshKeycap = function()
		local active = autoEnabled == true
		keycapButton.BackgroundColor3 = active and COLORS.Accent or Color3.fromRGB(26, 29, 40)
		keycapButton.TextColor3 = active and COLORS.Ink or (keybindChanging and COLORS.Accent or COLORS.Text)
		keycapStroke.Color = active and Color3.fromRGB(252, 162, 176) or Color3.fromRGB(52, 56, 72)
		keycapButton.Text = keybindChanging and "..." or keyLabel(ToggleKey)
		toggleLabel.TextColor3 = active and COLORS.Accent or COLORS.Muted
	end
	guiRefreshKeycap = refreshKeycap

	refreshEnabled = function(enabled: any)
		refreshKeycap()
		if guiStatusLabel and guiStatusLabel.Parent then
			guiStatusLabel.TextColor3 = chainArmed and COLORS.Accent or COLORS.Muted
		end
		refreshStatus()
	end
	guiRefreshEnabled = refreshEnabled

	guiOnArmed = function(armed: any)
		if guiStatusLabel and guiStatusLabel.Parent then
			guiStatusLabel.TextColor3 = armed and COLORS.Accent or COLORS.Muted
		end
	end

	guiDestroy = function()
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

	refreshMode(CONFIG.Mode)
	refreshEnabled(autoEnabled)
	refreshStatus()
end

local guiOk, guiErr = pcall(buildGui)
if not guiOk then
	warn("SigmaAndSkibidi GUI error: " .. tostring(guiErr))
end
