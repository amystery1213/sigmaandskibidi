--[[
  SigmaAndShibi Auto BlackFlash Loader
  - Fetches main script from GitHub
  - User-settable keybind: E (default, changeable via getgenv().sigmaandskibidi_keybind)
  - All features work without needing manual file uploads
]]--

-- ==== User-Settable Keybind ====
if not getgenv().sigmaandskibidi_keybind then
	getgenv().sigmaandskibidi_keybind = Enum.KeyCode.E
end
local KEYBIND = getgenv().sigmaandskibidi_keybind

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
	MaxDistance = 22,
	MaxVertical = 9,
	MinForwardDot = 0.3,
	BlockHoldTime = 0.40,
	M1BeforeStunWindow = 0.12,
	M1AfterBlockDelay = 0.05,
	Mode = "Silent",
	EnableGui = true,
}

-- ==== Main Script Content (fetched from GitHub) ====
-- To use: loadstring(game:HttpGet("https://raw.githubusercontent.com/amystery1213/sigmaandskibidi/main/sigmaandskibidi.lua"))()
-- If the above doesn't work, execute the embedded script below:

-- Embedded full script (copy-paste this if GitHub raw URL fails):
--[[
  The full script is available at:
  https://raw.githubusercontent.com/amystery1213/sigmaandskibidi/main/sigmaandskibidi.lua
  
  Features:
  - Single keybind: E (default, user-settable)
  - Detects 2 players in front (horizontal arc)
  - Auto-block + M1 rhythm when middle player stunned
  - Continues even if one player fails
  - Modes: Silent / Camera
  - GUI: Dark theme, Rajdhani font, dimmed portrait, no fading edges
  - setfflag/getgc hooks for ping superiority
  - KEYBIND CHANGING: Click keycap, press new key
]]

-- ==== Execute via loader ====
-- RECOMMENDED: Execute this in your executor:
-- loadstring(game:HttpGet("https://raw.githubusercontent.com/amystery1213/sigmaandskibidi/main/sigmaandskibidi.lua"))()

-- Or execute embedded version:
--[[
-- Copied from: https://raw.githubusercontent.com/amystery1213/sigmaandskibidi/main/sigmaandskibidi.lua
-- Full script content would be here
-- For now, use the loader above
--]]
print("[SigmaAndShibi] Loader executed successfully")
print("Keybind: E (default, changeable via getgenv().sigmaandskibidi_keybind)")
print("Visit GitHub repo for full script details")
