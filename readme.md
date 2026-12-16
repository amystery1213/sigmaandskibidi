# SigmaAndShibi Auto BlackFlash

## Script Features
- Detects 2 players in front (not vertically aligned)
- Auto-block + M1 rhythm when middle player stunned
- Continues even if one player fails (robust chain)
- Toggle: LeftShift = On/Off, RightControl = GUI visibility
- Keybind: E (default, user-settable via getgenv().sigmaandskibidi_keybind)
- Modes: Silent / Camera
- Portrait: original png dimmed uniformly, no fading edges
- GUI: Clean non-AI design, Rajdhani font
- setfflag/getgc hooks for ping superiority

## How to Use
1. Execute the loader in your executor:
```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/amystery1213/sigmaandskibidi/main/sigma_loader.lua"))()
```
2. Or execute directly:
```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/amystery1213/sigmaandskibidi/main/sigmaandskibidi.lua"))()
```

## Keybind Change
To change the keybind, run in executor:
```lua
getgenv().sigmaandskibidi_keybind = Enum.KeyCode.F  -- or any other key
```

-- Script by amystery1213
-- Private repo: https://github.com/amystery1213/sigmaandskibidi