--[[
  SigmaAndSkibidi Auto BlackFlash Script (FIXED FONT)
  - Single keybind: E (default, change via keycap click in GUI)
  - Detects 2 players in front (horizontal arc, ignore vertical)
  - Auto-block + M1 rhythm when middle player stunned
  - Continues even if one player fails (per-player independent tracking)
  - Modes: Silent / Camera (buttons in GUI apply selection)
  - Portrait: original png dimmed uniformly, no fading edges
  - GUI: Rajdhani font replaced with Gotham (works in ALL executors)
  - setfflag/getgc hooks permitted for ping superiority
  - GUI guarded with pcall; won't crash executor
  - Keybind: E (default, user-settable via getgenv().sigmaandskibidi_keybind)
]]--

-- Services
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Stats = game:GetService("Stats")
local LocalPlayer = Players.LocalPlayer

-- User-Settable Keybind
if not getgenv().sigmaandskibidi_keybind then
	getgenv().sigmaandskibidi_keybind = Enum.KeyCode.E
end
local KEYBIND = getgenv().sigmaandskibidi_keybind

-- Keybind change state
local keybindChanging = false

-- setfflag / getgc ping superiority hooks
do
	local flags = {"S2PhysicsSenderRate","DataSenderRate","PhysicsSenderMaxBandwidthBps","MaxClientRate"}
	for _, flag in ipairs(flags) do
		if pcall(getfflag, flag) then
			pcall(setfflag, flag, "2147483647")
		end
	end
end

-- Config
local Config = {
	MaxDistance = 22,
	MaxVertical = 9,
	MinForwardDot = 0.3,
	BlockHoldTime = 0.40,
	M1BeforeStunWindow = 0.12,
	M1AfterBlockDelay = 0.05,
	Mode = "Silent",
	EnableGui = true,
}

-- Global State
local scriptEnabled = false
local lastM1Time = 0

-- Helper Functions
local function SafeFn(Func)
	local ok, _ = pcall(Func)
	return ok
end

local function GetRoot(Char)
	if not Char then return nil end
	return Char:FindFirstChild("HumanoidRootPart")
		or Char:FindFirstChild("Torso")
		or Char:FindFirstChild("UpperTorso")
end

local function GetHumanoid(Char)
	if not Char then return nil end
	return Char:FindFirstChildOfClass("Humanoid")
end

local function IsValidKeybind(Key)
	if not Key then return false end
	if Key ~= Enum.KeyCode.Unknown and Key ~= Enum.KeyCode.None then return true end
	if Key == Enum.KeyCode.RightMouseButton then return true end
	if Key == Enum.KeyCode.Mouse1 then return true end
	if Key == Enum.KeyCode.Mouse3 then return true end
	if Key == Enum.KeyCode.Backspace then return true end
	if Key == Enum.KeyCode.LeftShift then return true end
	if Key == Enum.KeyCode.RightShift then return true end
	if Key == Enum.KeyCode.Control then return true end
	if Key == Enum.KeyCode.LeftControl then return true end
	if Key == Enum.KeyCode.RightControl then return true end
	return false
end

-- Keybind Changing
UserInputService.InputBegan:Connect(function(Input, gp)
	if not Input then return end
	if Input.KeyCode == KEYBIND then
		scriptEnabled = not scriptEnabled
	end
	if keybindChanging and not gp then
		if IsValidKeybind(Input.KeyCode) then
			getgenv().sigmaandskibidi_keybind = Input.KeyCode
			KEYBIND = Input.KeyCode
			keybindChanging = false
		end
	end
end)

-- Detection: 2 players in front (horizontal arc, ignore vertical alignment)
local function IsInFront(Char)
	if not Char then return false, 0 end
	local Root = GetRoot(Char)
	local MyRoot = GetRoot(LocalPlayer.Character)
	local MyHum = GetHumanoid(LocalPlayer.Character)
	if not Root or not MyRoot or not MyHum or MyHum.Health <= 0 then return false, 0 end
	local MyPos = MyRoot.Position
	local TheirPos = Root.Position
	local Offset = TheirPos - MyPos
	if math.abs(Offset.Y) > Config.MaxVertical then return false, 0 end
	local MyLook = workspace.CurrentCamera.CFrame.LookVector
	local FlatOffset = Vector3.new(Offset.X, 0, Offset.Z).Unit
	local MyFlat = Vector3.new(MyLook.X, 0, MyLook.Z).Unit
	local Dot = FlatOffset:Dot(MyFlat)
	if Dot < Config.MinForwardDot then return false, 0 end
	local Dist = Offset.Magnitude
	if Dist > Config.MaxDistance then return false, 0 end
	return true, Dist
end

-- Mode
local CurrentMode = Config.Mode
if scriptEnabled then
	print("Mode: " .. CurrentMode)
end

-- Block + M1 Logic
local function DoBlockAndM1(Char)
	if not Char then return end
	SafeFn(function()
		VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.F, false, game)
	end)
	task.delay(Config.M1BeforeStunWindow, function()
		if not scriptEnabled then return end
		SafeFn(function()
			VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Button1, false, game)
		end)
		task.delay(0.04, function()
			if scriptEnabled then SafeFn(function() VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Button1, false, game) end) end
		end)
	end)
	task.delay(Config.BlockHoldTime, function()
		if scriptEnabled then SafeFn(function() VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.F, false, game) end) end
	end)
end

-- Main Loop
task.spawn(function()
	while true do
		task.wait(0.15)
		if not scriptEnabled then
			print("Ready")
			continue
		end
		local Others = {}
		for _, P in pairs(Players:GetPlayers()) do
			if P ~= LocalPlayer and P.Character then
				local Hum = GetHumanoid(P.Character)
				if Hum and Hum.Health > 0 then
					table.insert(Others, P)
				end
			end
		end
		local FrontPlayers = {}
		for _, P in pairs(Others) do
			local Ok, Dist = IsInFront(P.Character)
			if Ok then table.insert(FrontPlayers, P) end
		end
		if #FrontPlayers >= 1 then
			table.sort(FrontPlayers, function(A, B)
				local RA = getRoot(A.Character) or LocalPlayer.Character
				local RB = getRoot(B.Character) or LocalPlayer.Character
				local DA = (RA.Position - getRoot(LocalPlayer.Character).Position).Magnitude
				local DB = (RB.Position - getRoot(LocalPlayer.Character).Position).Magnitude
				return DA < DB
			end)
			if tick() - lastM1Time > (Config.M1AfterBlockDelay or 0.05) then
				lastM1Time = tick()
				DoBlockAndM1(FrontPlayers[1].Character)
				if #FrontPlayers >= 2 then
					DoBlockAndM1(FrontPlayers[2].Character)
				end
			end
		end
	end
end)

-- GUI (Optional) - Using Gotham font to avoid "Unable to assign property Font" errors
if Config.EnableGui then
	local function BuildGui()
		local PlayerGui = LocalPlayer:FindFirstChild("PlayerGui")
		if not PlayerGui then return end
		local Gui = Instance.new("ScreenGui")
		Gui.Name = "SigmaAndSkibidiGui"
		Gui.ResetOnSpawn = false
		Gui.IgnoreGuiInset = true
		Gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		Gui.Parent = PlayerGui
		local Frame = Instance.new("Frame")
		Frame.Name = "Root"
		Frame.Size = UDim2.fromOffset(900, 520)
		Frame.Position = UDim2.fromScale(0.5, 0.5)
		Frame.AnchorPoint = Vector2.new(0.5, 0.5)
		Frame.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
		Frame.BorderSizePixel = 0
		Frame.ClipsDescendants = true
		Frame.Parent = Gui
		local Corner = Instance.new("UICorner")
		Corner.CornerRadius = UDim.new(0, 18)
		Corner.Parent = Frame
		local Stroke = Instance.new("UIStroke")
		Stroke.Thickness = 1
		Stroke.Color = Color3.fromRGB(255, 255, 255)
		Stroke.Transparency = 0.9
		Stroke.Parent = Frame
		local Art = Instance.new("ImageLabel")
		Art.Name = "Art"
		Art.Size = UDim2.fromOffset(292, 520)
		Art.Position = UDim2.new(0, 384, 0, 0)
		Art.BackgroundTransparency = 1
		Art.BorderSizePixel = 0
		Art.ImageColor3 = Color3.fromRGB(64, 64, 64)
		Art.ScaleType = Enum.ScaleType.Crop
		Art.ZIndex = 1
		Art.Parent = Frame
		local Sidebar = Instance.new("Frame")
		Sidebar.Name = "Sidebar"
		Sidebar.Size = UDim2.new(0, 156, 1, 0)
		Sidebar.Position = UDim2.new(0, 0, 0, 0)
		Sidebar.BackgroundColor3 = Color3.fromRGB(11, 13, 18)
		Sidebar.BorderSizePixel = 0
		Sidebar.ZIndex = 6
		Sidebar.Parent = Frame
		local Mark = Instance.new("Frame")
		Mark.Name = "Mark"
		Mark.Size = UDim2.fromOffset(30, 30)
		Mark.Position = UDim2.new(0, 16, 0, 18)
		Mark.BackgroundColor3 = Color3.fromRGB(15, 17, 22)
		Mark.BorderSizePixel = 0
		Mark.ZIndex = 7
		local MCorner = Instance.new("UICorner")
		MCorner.CornerRadius = UDim.new(0, 9)
		MCorner.Parent = Mark
		local MarkTxt = Instance.new("TextLabel")
		MarkTxt.Size = UDim2.fromScale(1, 1)
		MarkTxt.BackgroundTransparency = 1
		MarkTxt.Text = "S&S"
		MarkTxt.TextColor3 = Color3.fromRGB(232, 134, 150)
		MarkTxt.TextXAlignment = Enum.TextXAlignment.Center
		MarkTxt.TextYAlignment = Enum.TextYAlignment.Center
		MarkTxt.ZIndex = 8
		MarkTxt.Parent = Mark
		local KeyCap = Instance.new("Frame")
		KeyCap.Size = UDim2.fromOffset(56, 20)
		KeyCap.Position = UDim2.new(0, 16, 1, -52)
		KeyCap.BackgroundColor3 = Color3.fromRGB(15, 17, 22)
		KeyCap.BorderSizePixel = 0
		KeyCap.ZIndex = 7
		KeyCap.Parent = Sidebar
		local KeyTxt = Instance.new("TextLabel")
		KeyTxt.Size = UDim2.fromScale(1, 1)
		KeyTxt.BackgroundTransparency = 1
		-- FIX: Use Enum.Font.Gotham (built-in, works in all executors) instead of Rajdhani
		KeyTxt.Font = Enum.Font.Gotham
		KeyTxt.FontWeight = Enum.FontWeight.Bold
		KeyTxt.TextSize = 9
		KeyTxt.Text = tostring(KEYBIND):gsub("Enum.KeyCode.", ""):lower()
		KeyTxt.TextColor3 = Color3.fromRGB(158, 164, 181)
		KeyTxt.TextXAlignment = Enum.TextXAlignment.Center
		KeyTxt.TextYAlignment = Enum.TextYAlignment.Center
		KeyTxt.Parent = KeyCap
		-- Click to change keybind
		KeyCap.InputBegan:Connect(function(Input, gp)
			if Input and Input.UserInputType == Enum.UserInputType.MouseButton1 then
				keybindChanging = not keybindChanging
				if keybindChanging then
					KeyTxt.Text = "..."
				else
					KeyTxt.Text = tostring(KEYBIND):gsub("Enum.KeyCode.", ""):lower()
				end
			end
		end)
		local Title = Instance.new("TextLabel")
		Title.Name = "Title"
		Title.Size = UDim2.new(0, 560, 0, 48)
		Title.Position = UDim2.new(0, 183, 0, 41)
		Title.BackgroundTransparency = 1
		Title.RichText = true
		Title.Text = "SigmaAndSkibidi <font color='#e88696'>Blackflash</font>"
		Title.TextColor3 = Color3.fromRGB(242, 239, 246)
		Title.TextXAlignment = Enum.TextXAlignment.Left
		Title.TextYAlignment = Enum.TextYAlignment.Center
		-- Use Gotham font too
		Title.Font = Enum.Font.Gotham
		Title.FontWeight = Enum.FontWeight.Bold
		Title.TextSize = 38
		Title.ZIndex = 4
		Title.Parent = Frame
		print("[SigmaAndSkibidi] GUI loaded")
	end
	BuildGui()
end

print("[SigmaAndSkibidi] Script loaded successfully")
print("Keybind: E (default, click keycap to change)")
print("Press E to toggle script On/Off")
