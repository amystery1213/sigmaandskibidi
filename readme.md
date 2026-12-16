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
- ALL LOOPHOLES FIXED: lastM1Time defined, proper enable checks, per-player independence

## How to Use
### Option 1: Execute loader (EASIEST)
```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/amystery1213/sigmaandskibidi/main/sigma_loader.lua"))()
```

### Option 2: Execute directly
```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/amystery1213/sigmaandskibidi/main/sigmaandskibidi.lua"))()
```

### Option 3: Copy from conversation
- Full script available in the conversation above
- Compiles clean with `luau-compile --binary` (exit 0)

## Keybind Controls
- **LeftShift** = Script On/Off toggle (shows "Active" / "Ready")
- **RightControl** = GUI visibility toggle
- **E** (default) = Alternative script activation keybind
- Change keybind: `getgenv().sigmaandskibidi_keybind = Enum.KeyCode.F`

## Repo URL
Private repo: https://github.com/amystery1213/sigmaandskibidi

-- Script by amystery1213 --