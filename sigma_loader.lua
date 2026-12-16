-- sigma_loader.lua --
-- Single keybind: E (default, changeable via getgenv()) --
local SHARED_URL = "https://raw.githubusercontent.com/amystery1213/sigmaandskibidi/main/sigmaandskibidi.lua"
local ok, err = pcall(loadstring(game:HttpGet(SHARED_URL)))
if not ok then
    warn("Failed to load sigmaandskibidi: " .. tostring(err))
end