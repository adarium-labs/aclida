# adaptive_and_profile

Demonstrates the Aclida.Style **v2** features: `Color_Profile` construction,
`Adaptive_Color` pairing, and the background-detection cache API.

## What it shows

| Feature | API surface | Requirements |
|---------|-------------|--------------|
| `Color_Profile` from RGB struct | `With_True_Color (Profile, RGB)` | FUNC-STYLE-072 |
| `Color_Profile` from hex string | `With_True_Color (Profile, Hex_String)` → `Color_Profile_Result` | FUNC-STYLE-073 |
| `Color_Profile_Result` handling | `Is_Ok`, `Get_Profile` | FUNC-STYLE-073 |
| 256-color fallback slot | `With_Color_256 (Profile, Index)` | FUNC-STYLE-074 |
| Adaptive pairing | `Adaptive_Color_For (Light => ..., Dark => ...)` | FUNC-STYLE-082 |
| Style adaptive foreground | `With_Foreground (Style, Adaptive_Color)` | FUNC-STYLE-084 |
| Style profile foreground | `With_Foreground (Style, Color_Profile)` | FUNC-STYLE-077 |
| Unknown-mode fallback | `With_Unknown_Background_Fallback (Style, Light)` | FUNC-STYLE-091 |
| Lazy background detection | `Current_Background_Mode` | FUNC-STYLE-063 |
| Cache strategy control | `Set_Background_Detection_Strategy`, `Refresh_Background_Cache` | FUNC-STYLE-061 |

## Scenario

A "Warning" message whose foreground colour adapts to the terminal theme:

- **Light background** → dark amber `#B8860B` (xterm-256 index 136)
- **Dark background** → bright gold RGB 255,215,0 (xterm-256 index 220)

Three render passes show the result at True_Color, Extended_256, and the host
terminal's native capability level.

## Building

```bash
alr build
./bin/adaptive_and_profile_main
```

## Background detection

`Current_Background_Mode` probes the terminal (OSC 11, `$COLORFGBG`) and caches
the result (tech-spec §4.4). When the probe fails (e.g. output piped, no
`COLORFGBG`) the mode is `UNKNOWN` and `Render` resolves adaptive channels via
the Light profile, as configured by `With_Unknown_Background_Fallback`. Try
`COLORFGBG='15;0' ./bin/adaptive_and_profile_main` (Dark → gold) or
`COLORFGBG='0;15'` (Light → amber).
