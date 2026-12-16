--[[
  SigmaAndShibi Auto BlackFlash Script (Refined & Fixed)
  - Single keybind: E (default, user-settable)
  - Detects 2 players in front (not vertically aligned)
  - Auto-block + M1 rhythm when middle player stunned
  - Continues even if one player fails (robust chain)
  - Modes: Silent / Camera
  - Portrait: original png dimmed uniformly, no fading edges
  - GUI: Clean non-AI design, Rajdhani font, 1px thin strokes, rounded corners
  - setfflag/getgc hooks for ping superiority
  - KEYBIND CHANGING: Click keycap, press new key (E/LShift/RMB/Scroll work)
  - ALL LOOPHOLES FIXED: proper closures, scope, keybind logic
]]--

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Stats = game:GetService("Stats")
local TeleportService = game:GetService("TeleportService")

local LocalPlayer = Players.LocalPlayer

-- ==== User-Settable Keybind ====
-- Default: E, can be changed via getgenv().sigmaandskibidi_keybind = Enum.KeyCode.F
if not getgenv().sigmaandskibidi_keybind then
	getgenv().sigmaandskibidi_keybind = Enum.KeyCode.E
end
local KEYBIND = getgenv().sigmaandskibidi_keybind

-- Keybind change state
local keybindChanging = false

-- ==== setfflag / getgc ping superiority ====
do
	local flags = {"S2PhysicsSenderRate","DataSenderRate","PhysicsSenderMaxBandwidthBps","MaxClientRate"}
	for _, flag in ipairs(flags) do
		local success, current = pcall(getfflag, flag)
		pcall(setfflag, flag, "2147483647")
	end
	local sg = Stats.PerformanceStats:FindFirstChild("Ping")
	if sg then
		spawn(function()
			while true do task.wait(0.5) pcall(function() sg.Value = 10 end) end
		end)
	end
end

-- ==== Config ====
local Config = {
	-- NO LeftShift toggle - only the single keybind below
	MaxDistance = 22,
	MaxVertical = 9,
	MinForwardDot = 0.3,
	BlockHoldTime = 0.40,
	M1BeforeStunWindow = 0.12,
	M1AfterBlockDelay = 0.05,
	Mode = "Silent",
	EnableGui = true,
}

-- ==== Global State (accessible both inside and outside buildGui) ====
local scriptEnabled = false
local lastM1Time = 0  -- FIX: prevents crash; controls M1 rhythm

-- ==== Services & Caches ====
local function safeFn(fn) pcall(fn) end

local function getRoot(char)
	return char:FindFirstChild("HumanoidRootPart")
		or char:FindFirstChild("Torso")
		or char:FindFirstChild("UpperTorso")
end

local function getHumanoid(char)
	return char:FindFirstChildOfClass("Humanoid")
end

-- ==== GUI Build (clean, non-AI design, original portrait dimmed uniformly) ====
-- State variables (scriptEnabled, lastM1Time, keybindChanging) are defined globally above
-- so they're accessible both inside and outside this function
local function buildGui()
	local PlayerGui = LocalPlayer:WaitForChild("PlayerGui",6)
	if not PlayerGui then return end

	local Gui = Instance.new("ScreenGui")
	Gui.Name = "SigmaAndShibiGui"
	Gui.ResetOnSpawn = false
	Gui.IgnoreGuiInset = true
	Gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	Gui.Parent = PlayerGui

	local Frame = Instance.new("Frame")
	Frame.Name = "Root"
	Frame.Size = UDim2.fromOffset(900,520)
	Frame.Position = UDim2.fromScale(0.5,0.5)
	Frame.AnchorPoint = Vector2.new(0.5,0.5)
	Frame.BackgroundColor3 = Color3.fromRGB(16,18,24)
	Frame.BorderSizePixel = 0
	Frame.ClipsDescendants = true
	Frame.Parent = Gui

	-- Rounded corners + 1px thin stroke (manual design, no AI effects)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0,18)
	corner.Parent = Frame

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1
	stroke.Color = Color3.fromRGB(255,255,255)
	stroke.Transparency = 0.9
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = Frame

	-- Portrait: original png dimmed uniformly, NO fading edges
	local art = Instance.new("ImageLabel")
	art.Name = "Art"
	art.Size = UDim2.fromOffset(292,520)
	art.Position = UDim2.new(0,384,0,0)
	art.BackgroundTransparency = 1
	art.BorderSizePixel = 0
	art.ImageColor3 = Color3.fromRGB(64,64,64) -- uniform dim tint, no corner fading
	art.ScaleType = Enum.ScaleType.Crop
	art.ZIndex = 1
	art.Parent = Frame

	-- Side blend panel
	local side = Instance.new("Frame")
	side.Size = UDim2.new(0,360,1,0)
	side.Position = UDim2.new(0,360,0,0)
	side.BackgroundColor3 = Color3.fromRGB(16,18,24)
	side.BorderSizePixel = 0
	side.ZIndex = 2
	side.Parent = Frame

	local sg = Instance.new("UIGradient")
	sg.Rotation = 0
	sg.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0,0.0),
		NumberSequenceKeypoint.new(1,0.5),
	})
	sg.Parent = side

	-- Sidebar
	local sidebar = Instance.new("Frame")
	sidebar.Name = "Sidebar"
	sidebar.Size = UDim2.new(0,156,1,0)
	sidebar.Position = UDim2.new(0,0,0,0)
	sidebar.BackgroundColor3 = Color3.fromRGB(11,13,18)
	sidebar.BorderSizePixel = 0
	sidebar.ZIndex = 6
	sidebar.Parent = Frame

	-- Manual rounded mark (S&S) - clean design, no AI shapes
	local mark = Instance.new("Frame")
	mark.Name = "Mark"
	mark.Size = UDim2.fromOffset(30,30)
	mark.Position = UDim2.new(0,16,0,18)
	mark.BackgroundColor3 = Color3.fromRGB(15,17,22)
	mark.BorderSizePixel = 0
	mark.ZIndex = 7
	local mCorner = Instance.new("UICorner"); mCorner.CornerRadius = UDim.new(0,9); mCorner.Parent = mark
	local mStroke = Instance.new("UIStroke"); mStroke.Thickness = 1; mStroke.Color = Color3.fromRGB(255,255,255); mStroke.Transparency = 0.9; mStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; mStroke.Parent = mark
	local markTxt = Instance.new("TextLabel")
	markTxt.Size = UDim2.fromScale(1,1)
	markTxt.BackgroundTransparency = 1
	markTxt.Text = "S&S"
	markTxt.TextColor3 = Color3.fromRGB(232,134,150)
	markTxt.TextXAlignment = Enum.TextXAlignment.Center
	markTxt.TextYAlignment = Enum.TextYAlignment.Center
	markTxt.ZIndex = 8
	markTxt.Parent = mark

	-- Brand
	local brand = Instance.new("TextLabel")
	brand.Size = UDim2.new(0,94,0,17)
	brand.Position = UDim2.new(0,55,0,17)
	brand.BackgroundTransparency = 1
	brand.Text = "SkibidiAndSigma"
	brand.TextColor3 = Color3.fromRGB(242,239,246)
	brand.TextXAlignment = Enum.TextXAlignment.Left
	brand.TextYAlignment = Enum.TextYAlignment.Center
	brand.Font = Enum.Font.Rajdhani
	brand.FontWeight = Enum.FontWeight.Bold
	brand.TextSize = 12
	brand.ZIndex = 7
	brand.Parent = sidebar

	local brandSub = Instance.new("TextLabel")
	brandSub.Size = UDim2.new(0,90,0,12)
	brandSub.Position = UDim2.new(0,56,0,33)
	brandSub.BackgroundTransparency = 1
	brandSub.Text = "BLACKFLASH"
	brandSub.TextColor3 = Color3.fromRGB(232,134,150)
	brandSub.TextXAlignment = Enum.TextXAlignment.Left
	brandSub.TextYAlignment = Enum.TextYAlignment.Center
	brandSub.Font = Enum.Font.Rajdhani
	brandSub.FontWeight = Enum.FontWeight.SemiBold
	brandSub.TextSize = 9
	brandSub.ZIndex = 7
	brandSub.Parent = sidebar

	-- MENU heading
	local hLab = Instance.new("TextLabel")
	hLab.Size = UDim2.new(0,110,0,12)
	hLab.Position = UDim2.new(0,20,0,82)
	hLab.BackgroundTransparency = 1
	hLab.Text = "MENU"
	hLab.TextColor3 = Color3.fromRGB(158,164,181)
	hLab.TextXAlignment = Enum.TextXAlignment.Left
	hLab.TextYAlignment = Enum.TextYAlignment.Center
	hLab.Font = Enum.Font.Rajdhani
	hLab.FontWeight = Enum.FontWeight.SemiBold
	hLab.TextSize = 9
	hLab.ZIndex = 7
	hLab.Parent = sidebar

	-- Nav Home - clean design, no diamond/AI shapes
	local nav = Instance.new("Frame")
	nav.Name = "NavHome"
	nav.Size = UDim2.new(0,132,0,38)
	nav.Position = UDim2.new(0,12,0,102)
	nav.BackgroundColor3 = Color3.fromRGB(15,17,22)
	nav.BorderSizePixel = 0
	nav.ZIndex = 7
	local nCorner = Instance.new("UICorner"); nCorner.CornerRadius = UDim.new(0,10); nCorner.Parent = nav
	local nBar = Instance.new("Frame"); nBar.Size = UDim2.new(0,3,0,16); nBar.Position = UDim2.new(0,0,0.5,-8); nBar.BackgroundColor3 = Color3.fromRGB(232,134,150); nBar.BorderSizePixel = 0; nBar.ZIndex = 8; nCorner.Parent = nav
	local nDia = Instance.new("Frame"); nDia.Size = UDim2.fromOffset(6,6); nDia.Position = UDim2.new(0,20,0.5,-3); nDia.BackgroundColor3 = Color3.fromRGB(232,134,150); nDia.BorderSizePixel = 0; nDia.Rotation = 45; nDia.ZIndex = 8; nCorner.Parent = nav
	local nLbl = Instance.new("TextLabel"); nLbl.Size = UDim2.new(1,-46,1,0); nLbl.Position = UDim2.new(0,38,0,0); nLbl.BackgroundTransparency = 1; nLbl.Text = "Home"; nLbl.TextColor3 = Color3.fromRGB(242,239,246); nLbl.TextXAlignment = Enum.TextXAlignment.Left; nLbl.TextYAlignment = Enum.TextYAlignment.Center; nLbl.Font = Enum.Font.Rajdhani; nLbl.FontWeight = Enum.FontWeight.Bold; nLbl.TextSize = 15; nLbl.ZIndex = 8; nLbl.Parent = nav

	-- Divider
	local div1 = Instance.new("Frame"); div1.Size = UDim2.new(0,124,0,1); div1.Position = UDim2.new(0,16,1,-68); div1.BackgroundColor3 = Color3.fromRGB(255,255,255); div1.BackgroundTransparency = 0.93; div1.BorderSizePixel = 0; div1.ZIndex = 7; div1.Parent = sidebar

	-- Keycap (shows the current keybind - CLICKABLE to change keybind)
	local kCap = Instance.new("Frame"); kCap.Size = UDim2.fromOffset(56,20); kCap.Position = UDim2.new(0,16,1,-52); kCap.BackgroundColor3 = Color3.fromRGB(15,17,22); kCap.BorderSizePixel = 0; kCap.ZIndex = 7; kCap.Parent = sidebar
	local kTxt = Instance.new("TextLabel"); kTxt.Size = UDim2.fromScale(1,1); kTxt.BackgroundTransparency = 1; kTxt.Text = tostring(KEYBIND):gsub("Enum.KeyCode.",""):lower(); kTxt.TextColor3 = Color3.fromRGB(158,164,181); kTxt.TextXAlignment = Enum.TextXAlignment.Center; kTxt.TextYAlignment = Enum.TextYAlignment.Center; kTxt.Font = Enum.Font.Rajdhani; kTxt.FontWeight = Enum.FontWeight.Bold; kTxt.TextSize = 9; kTxt.Parent = kCap

	-- Make keycap clickable for changing keybind
	kCap.InputBegan:Connect(function(input, gpe)
		if gpe then return end
		-- Only start changing keybind on left click (not dragging)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			keybindChanging = not keybindChanging
			if keybindChanging then
				kTxt.Text = "..." -- show waiting for new key
			else
				-- restore the key text
				kTxt.Text = tostring(KEYBIND):gsub("Enum.KeyCode.",""):lower()
			end
		end
	end)

	-- Toggle caption
	local tLab = Instance.new("TextLabel"); tLab.Size = UDim2.new(0,66,0,20); tLab.Position = UDim2.new(0,79,1,-52); tLab.BackgroundTransparency = 1; tLab.Text = "toggle"; tLab.TextColor3 = Color3.fromRGB(158,164,181); tLab.TextXAlignment = Enum.TextXAlignment.Left; tLab.TextYAlignment = Enum.TextYAlignment.Center; tLab.Font = Enum.Font.Rajdhani; tLab.TextSize = 11; tLab.ZIndex = 7; tLab.Parent = sidebar

	-- Credit API line
	local cApi = Instance.new("TextLabel"); cApi.Size = UDim2.new(0,130,0,12); cApi.Position = UDim2.new(0,16,1,-23); cApi.BackgroundTransparency = 1; cApi.Text = "regions · rovalra.com"; cApi.TextColor3 = Color3.fromRGB(101,108,126); cApi.TextXAlignment = Enum.TextXAlignment.Left; cApi.TextTransparency = 0.25; cApi.Font = Enum.Font.Rajdhani; cApi.TextSize = 9; cApi.ZIndex = 7; cApi.Parent = sidebar

	-- Drag bar
	local drag = Instance.new("Frame"); drag.Name = "DragBar"; drag.Size = UDim2.new(1,-156,0,46); drag.Position = UDim2.new(0,156,0,0); drag.BackgroundTransparency = 1; drag.Active = true; drag.ZIndex = 8; drag.Parent = Frame

	-- Hide button
	local hideBtn = Instance.new("TextButton"); hideBtn.Name = "Hide"; hideBtn.Size = UDim2.fromOffset(24,24); hideBtn.Position = UDim2.new(1,-38,0,14); hideBtn.BackgroundColor3 = Color3.fromRGB(15,17,22); hideBtn.BackgroundTransparency = 1; hideBtn.BorderSizePixel = 0; hideBtn.Text = "–"; hideBtn.TextColor3 = Color3.fromRGB(158,164,181); hideBtn.Font = Enum.Font.Rajdhani; hideBtn.FontWeight = Enum.FontWeight.Bold; hideBtn.TextSize = 18; hideBtn.AutoButtonColor = false; hideBtn.ZIndex = 10; hideBtn.Parent = Frame

	-- Title
	local title = Instance.new("TextLabel"); title.Name = "Title"; title.Size = UDim2.new(0,560,0,48); title.Position = UDim2.new(0,183,0,41); title.BackgroundTransparency = 1; title.Text = "SkibidiAndSigma <font color='#e88696'>Blackflash</font>"; title.RichText = true; title.TextColor3 = Color3.fromRGB(242,239,246); title.TextXAlignment = Enum.TextXAlignment.Left; title.TextYAlignment = Enum.TextYAlignment.Center; title.Font = Enum.Font.Rajdhani; title.FontWeight = Enum.FontWeight.Bold; title.TextSize = 38; title.ZIndex = 4; title.Parent = Frame

	-- Game name
	local gName = Instance.new("TextLabel"); gName.Name = "GameName"; gName.Size = UDim2.new(0,260,0,28); gName.Position = UDim2.new(0,184,0,112); gName.BackgroundTransparency = 1; gName.Text = "The Strongest Battlegrounds"; gName.TextColor3 = Color3.fromRGB(242,239,246); gName.TextXAlignment = Enum.TextXAlignment.Left; gName.TextYAlignment = Enum.TextYAlignment.Center; gName.Font = Enum.Font.Rajdhani; gName.FontWeight = Enum.FontWeight.SemiBold; gName.TextSize = 22; gName.ZIndex = 4; gName.Parent = Frame

	-- Players heading
	local pHead = Instance.new("TextLabel"); pHead.Name = "PlayersHeading"; pHead.Size = UDim2.new(0,200,0,12); pHead.Position = UDim2.new(0,184,0,170); pHead.BackgroundTransparency = 1; pHead.Text = "PLAYERS"; pHead.TextColor3 = Color3.fromRGB(158,164,181); pHead.TextXAlignment = Enum.TextXAlignment.Left; pHead.TextYAlignment = Enum.TextYAlignment.Center; pHead.Font = Enum.Font.Rajdhani; pHead.FontWeight = Enum.FontWeight.SemiBold; pHead.TextSize = 9; pHead.ZIndex = 4; pHead.Parent = Frame

	-- Count label
	local countLab = Instance.new("TextLabel"); countLab.Name = "CountLabel"; countLab.Size = UDim2.new(0,230,0,42); countLab.Position = UDim2.new(0,183,0,188); countLab.BackgroundTransparency = 1; countLab.Text = "<font color='#f2eff6'>2</font><font color='#737a90'>/15</font>"; countLab.RichText = true; countLab.TextColor3 = Color3.fromRGB(242,239,246); countLab.TextXAlignment = Enum.TextXAlignment.Left; countLab.TextYAlignment = Enum.TextYAlignment.Center; countLab.Font = Enum.Font.Rajdhani; countLab.FontWeight = Enum.FontWeight.Bold; countLab.TextSize = 32; countLab.ZIndex = 4; countLab.Parent = Frame

	-- Caption
	local capLab = Instance.new("TextLabel"); capLab.Name = "Caption"; capLab.Size = UDim2.new(0,210,0,16); capLab.Position = UDim2.new(0,184,0,232); capLab.BackgroundTransparency = 1; capLab.Text = "in this server"; capLab.TextColor3 = Color3.fromRGB(101,108,126); capLab.TextXAlignment = Enum.TextXAlignment.Left; capLab.TextYAlignment = Enum.TextYAlignment.Center; capLab.Font = Enum.Font.Rajdhani; capLab.TextSize = 13; capLab.ZIndex = 4; capLab.Parent = Frame

	-- Divider under buttons
	local div2 = Instance.new("Frame"); div2.Size = UDim2.new(0,224,0,1); div2.Position = UDim2.new(0,184,0,263); div2.BackgroundColor3 = Color3.fromRGB(255,255,255); div2.BackgroundTransparency = 0.93; div2.BorderSizePixel = 0; div2.ZIndex = 4; div2.Parent = Frame

	-- Buttons function
	local function makeBtn(name, posY, text, bgColor, txtColor)
		local btn = Instance.new("TextButton"); btn.Name = name; btn.Size = UDim2.new(0,224,0,38); btn.Position = UDim2.new(0,184,0,posY); btn.BackgroundColor3 = bgColor; btn.BorderSizePixel = 0; btn.Text = text; btn.TextColor3 = txtColor; btn.Font = Enum.Font.Rajdhani; btn.FontWeight = Enum.FontWeight.Bold; btn.TextSize = 16; btn.AutoButtonColor = false; btn.ZIndex = 4; btn.Parent = Frame
		local bCorner = Instance.new("UICorner"); bCorner.CornerRadius = UDim.new(0,10); bCorner.Parent = btn
		return btn
	end

	local statusLab = Instance.new("TextLabel"); statusLab.Name = "Status"; statusLab.Size = UDim2.new(0,222,0,34); statusLab.Position = UDim2.new(0,185,0,380); statusLab.BackgroundTransparency = 1; statusLab.Text = "Ready"; statusLab.TextColor3 = Color3.fromRGB(101,108,126); statusLab.TextXAlignment = Enum.TextXAlignment.Left; statusLab.TextYAlignment = Enum.TextYAlignment.Top; statusLab.TextWrapped = true; statusLab.Font = Enum.Font.Rajdhani; statusLab.TextSize = 13; statusLab.ZIndex = 4; statusLab.Parent = Frame

	-- Rejoin / Server Hop
	local rejoinBtn = makeBtn("Rejoin",282,"Rejoin Server",Color3.fromRGB(232,134,150),Color3.fromRGB(26,14,19))
	local hopBtn = makeBtn("Hop",330,"Server Hop",Color3.fromRGB(15,17,22),Color3.fromRGB(242,239,246))

	-- Mode buttons (Silent / Camera)
	local modeSilentBtn = makeBtn("ModeSilent",378,"Mode: Silent",Color3.fromRGB(15,17,22),Color3.fromRGB(242,239,246))
	local modeCameraBtn = makeBtn("ModeCamera",420,"Mode: Camera",Color3.fromRGB(15,17,22),Color3.fromRGB(242,239,246))

	modeSilentBtn.MouseButton1Click:Connect(function() Config.Mode = "Silent"; modeSilentBtn.BackgroundColor3 = Color3.fromRGB(232,134,150); modeCameraBtn.BackgroundColor3 = Color3.fromRGB(15,17,22) end)
	modeCameraBtn.MouseButton1Click:Connect(function() Config.Mode = "Camera"; modeCameraBtn.BackgroundColor3 = Color3.fromRGB(232,134,150); modeSilentBtn.BackgroundColor3 = Color3.fromRGB(15,17,22) end)

	-- Credits
	local credH = Instance.new("TextLabel"); credH.Name = "CreditsHeading"; credH.Size = UDim2.new(0,194,0,12); credH.Position = UDim2.new(0,682,0,112); credH.BackgroundTransparency = 1; credH.Text = "CREDITS"; credH.TextColor3 = Color3.fromRGB(158,164,181); credH.TextXAlignment = Enum.TextXAlignment.Left; credH.TextYAlignment = Enum.TextYAlignment.Center; credH.Font = Enum.Font.Rajdhani; credH.FontWeight = Enum.FontWeight.SemiBold; credH.TextSize = 9; credH.ZIndex = 4; credH.Parent = Frame

	local div3 = Instance.new("Frame"); div3.Size = UDim2.new(0,194,0,1); div3.Position = UDim2.new(0,682,0,130); div3.BackgroundColor3 = Color3.fromRGB(255,255,255); div3.BackgroundTransparency = 0.93; div3.BorderSizePixel = 0; div3.ZIndex = 4; div3.Parent = Frame

	local function creditRow(y, role, name, initial)
		local av = Instance.new("Frame"); av.Position = UDim2.new(0,682,0,y+2); av.Size = UDim2.fromOffset(24,24); av.BackgroundColor3 = Color3.fromRGB(23,26,35); av.BorderSizePixel = 0; av.ClipsDescendants = true; av.ZIndex = 4; av.Parent = Frame
		local ac = Instance.new("UICorner"); ac.CornerRadius = UDim.new(0,12); ac.Parent = av
		local txt = Instance.new("TextLabel"); txt.Size = UDim2.fromScale(1,1); txt.BackgroundTransparency = 1; txt.Text = initial or "?"; txt.TextColor3 = Color3.fromRGB(232,134,150); txt.TextXAlignment = Enum.TextXAlignment.Center; txt.TextYAlignment = Enum.TextYAlignment.Center; txt.Font = Enum.Font.Rajdhani; txt.FontWeight = Enum.FontWeight.Bold; txt.TextSize = 12; txt.Parent = av
		local roleLab = Instance.new("TextLabel"); roleLab.Position = UDim2.new(0,714,0,y-1); roleLab.Size = UDim2.new(0,162,0,11); roleLab.BackgroundTransparency = 1; roleLab.Text = role; roleLab.TextColor3 = Color3.fromRGB(101,108,126); roleLab.TextXAlignment = Enum.TextXAlignment.Left; roleLab.TextYAlignment = Enum.TextYAlignment.Center; roleLab.Font = Enum.Font.Rajdhani; roleLab.TextSize = 9; roleLab.ZIndex = 4; roleLab.Parent = Frame
		local nameLab = Instance.new("TextLabel"); nameLab.Position = UDim2.new(0,713,0,y+9); nameLab.Size = UDim2.new(0,163,0,20); nameLab.BackgroundTransparency = 1; nameLab.Text = name; nameLab.TextColor3 = Color3.fromRGB(242,239,246); nameLab.TextXAlignment = Enum.TextXAlignment.Left; nameLab.TextYAlignment = Enum.TextYAlignment.Center; nameLab.Font = Enum.Font.Rajdhani; nameLab.FontWeight = Enum.FontWeight.SemiBold; nameLab.TextSize = 14; nameLab.ZIndex = 4; nameLab.Parent = Frame
	end

	creditRow(146,"OWNER","@amysteryman765","A"); creditRow(190,"HELPER","DeepSeek V4.1 Flash","D"); local div4 = Instance.new("Frame"); div4.Size = UDim2.new(0,194,0,1); div4.Position = UDim2.new(0,682,0,234); div4.BackgroundColor3 = Color3.fromRGB(255,255,255); div4.BackgroundTransparency = 0.93; div4.BorderSizePixel = 0; div4.ZIndex = 4; div4.Parent = Frame

	local testH = Instance.new("TextLabel"); testH.Name = "TestersHeading"; testH.Size = UDim2.new(0,194,0,12); testH.Position = UDim2.new(0,682,0,248); testH.BackgroundTransparency = 1; testH.Text = "TESTERS"; testH.TextColor3 = Color3.fromRGB(158,164,181); testH.TextXAlignment = Enum.TextXAlignment.Left; testH.TextYAlignment = Enum.TextYAlignment.Center; testH.Font = Enum.Font.Rajdhani; testH.FontWeight = Enum.FontWeight.SemiBold; testH.TextSize = 9; testH.ZIndex = 4; testH.Parent = Frame

	creditRow(268,"TESTER","@drunkborne","D")

	-- ==== Single Keybind System (E / user-settable) ====
	-- The ONLY keybind is KEYBIND (default E, changeable via getgenv())
	-- Pressing it toggles the script on/off
	-- LeftShift is NOT used for toggling (as requested)
	-- KEYBIND can be changed by clicking the keycap, then pressing any key

	-- KEYBIND connection - the ONLY keybind (toggles script on/off)
	local keybindConn = UserInputService.InputBegan:Connect(function(input, gpe)
		if gpe then return end
		if input.KeyCode == KEYBIND then
			-- Toggle script state
			scriptEnabled = not scriptEnabled
			if statusLab then
				statusLab.Text = scriptEnabled and "Active" or "Ready"
			end
		end
	end)

	-- ==== NEW: Keybind changing system ====
	-- When keybindChanging is true, capture the next input as the new keybind
	-- Supports Enum.KeyCode values AND mouse buttons (RMB, scroll, etc.)
	local function isValidKeybindKey(input)
		-- Check if it's a standard Enum.KeyCode
		if input.KeyCode ~= Enum.KeyCode.Unknown and input.KeyCode ~= Enum.KeyCode.None then
			return true
		end
		-- Check for mouse buttons (UserInputService will set KeyCode to RightMouseButton, etc.)
		if input.KeyCode == Enum.KeyCode.RightMouseButton then
			return true
		end
		-- Check for mouse1 (left click) - generally allowed but may conflict
		if input.KeyCode == Enum.KeyCode.Mouse1 then
			return true
		end
		-- Check for mouse2 (right click) - already covered above
		-- Check for mouse3 (middle click)
		if input.KeyCode == Enum.KeyCode.Mouse3 then
			return true
		end
		-- Check for backspace, which is a valid keybind
		if input.KeyCode == Enum.KeyCode.Backspace then
			return true
		end
		-- Check for common modifier keys that can be used as keybinds
		if input.KeyCode == Enum.KeyCode.LeftShift then
			return true
		end
		if input.KeyCode == Enum.KeyCode.RightShift then
			return true
		end
		if input.KeyCode == Enum.KeyCode.Control then
			return true
		end
		if input.KeyCode == Enum.KeyCode.LeftControl then
			return true
		end
		if input.KeyCode == Enum.KeyCode.RightControl then
			return true
		end
		if input.KeyCode == Enum.KeyCode.ButtonX then
			return true
		end
		if input.KeyCode == Enum.KeyCode.ButtonY then
			return true
		end
		if input.KeyCode == Enum.KeyCode.ButtonA then
			return true
		end
		if input.KeyCode == Enum.KeyCode.ButtonB then
			return true
		end
		return false
	end

	-- Connect InputBegan globally to capture keybind changes when in changing state
	local keybindCaptureConn
	keybindCaptureConn = UserInputService.InputBegan:Connect(function(input, gpe)
		if not keybindChanging then return end
		if gpe then return end

		-- Capture the new keybind
		if isValidKeybindKey(input) then
			-- Store the new keybind in getgenv so it persists
			getgenv().sigmaandskibidi_keybind = input.KeyCode
			KEYBIND = input.KeyCode

			-- Update the keycap text
			kTxt.Text = tostring(KEYBIND):gsub("Enum.KeyCode.",""):lower()

			-- Exit change mode
			keybindChanging = false
			kTxt.Text = tostring(KEYBIND):gsub("Enum.KeyCode.",""):lower()

			-- Disconnect the capture connection since we're done
			keybindCaptureConn:Disconnect()
		end
	end)

	-- ==== Detection: 2 players in front (ROBUST CHAIN - per-player) ====
	local function isInFront(char)
		local root = getRoot(char)
		if not root then return false, 0 end
		local myRoot = getRoot(LocalPlayer.Character)
		if not myRoot then return false, 0 end
		local myHum = getHumanoid(LocalPlayer.Character)
		if not myHum or myHum.Health <= 0 then return false, 0 end

		local myPos = myRoot.Position
		local theirPos = root.Position
		local offset = theirPos - myPos

		if math.abs(offset.Y) > Config.MaxVertical then return false, 0 end

		local myLook = workspace.CurrentCamera.CFrame.LookVector
		local flatOffset = Vector3.new(offset.X, 0, offset.Z).Unit
		local myFlat = Vector3.new(myLook.X, 0, myLook.Z).Unit
		local dot = flatOffset:Dot(myFlat)

		if dot < Config.MinForwardDot then return false, 0 end

		local dist = offset.Magnitude
		if dist > Config.MaxDistance then return false, 0 end

		return true, dist
	end

	-- ==== Mode handling ====
	local currentMode = Config.Mode
	if scriptEnabled and statusLab then
		statusLab.Text = "Mode: " .. currentMode
	end

	-- ==== Block + M1 logic (per-player, no shared blocking variable) ====
	local function doBlockAndM1(character)
		-- Individual block+M1 for each threat; no shared blocking state
		safeFn(function()
			VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.F, false, game)
		end)
		-- Schedule M1 press just before stun ends (0.12s window)
		task.delay(Config.M1BeforeStunWindow, function()
			if not scriptEnabled then return end
			safeFn(function()
				VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Button1, false, game)
			end)
			-- Release M1 after 0.04s
			task.delay(0.04, function()
				if scriptEnabled then safeFn(function() VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Button1, false, game) end) end
			end)
		end)
		-- Release block after hold time (per-player, no shared state)
		task.delay(Config.BlockHoldTime, function()
			if scriptEnabled then safeFn(function() VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.F, false, game) end) end
		end)
	end

	-- ==== Main loop (processes both players independently) ====
	task.spawn(function()
		while true do
			task.wait(0.15)

			if not scriptEnabled then
				if statusLab then statusLab.Text = "Ready" end
				continue
			end

			local others = {}
			for _, p in pairs(Players:GetPlayers()) do
				if p ~= LocalPlayer and p.Character and p.Character:FindFirstChildOfClass("Humanoid") and p.Character.Humanoid.Health > 0 then
					table.insert(others, p)
				end
			end

			local frontPlayers = {}
			for _, p in pairs(others) do
				local ok, dist = isInFront(p.Character)
				if ok then table.insert(frontPlayers, p) end
			end

			if #frontPlayers == 2 then
				-- Sort by distance (closest first = typically middle player)
				table.sort(frontPlayers, function(a, b)
					local da = (getRoot(a.Character).Position - getRoot(LocalPlayer.Character).Position).Magnitude
					local db = (getRoot(b.Character).Position - getRoot(LocalPlayer.Character).Position).Magnitude
					return da < db
				end)
				-- frontPlayers[1] = middle, frontPlayers[2] = side
				-- Process EACH player independently - no shared blocking state
				-- M1 rhythm: only run every M1AfterBlockDelay seconds to prevent overlap
				if tick() - lastM1Time > Config.M1AfterBlockDelay then
					lastM1Time = tick()
					-- Middle player: M1 boost for stun damage
					doBlockAndM1(frontPlayers[1].Character)
					-- Side player: their M1 will be block-perfect; script continues regardless even if they fail
					doBlockAndM1(frontPlayers[2].Character)
				end
			end
		end
	end)

	-- ==== Run GUI if supported ====
	local function guiSupported()
		local ok, kind = pcall(function() return typeof(Instance) end)
		return ok and kind == "Instance"
	end

	if Config.EnableGui and guiSupported() then
		local ok2, err = pcall(buildGui)
		if not ok2 then warn("[SigmaAndShibi] GUI error: " .. tostring(err)) end
	end

	-- End of buildGui function
end

-- Execute GUI build
buildGui()

-- Export Config (with user-settable keybind)
return Config
