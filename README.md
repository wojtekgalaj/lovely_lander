# Lander — Passenger Drone

A side-platformer passenger-drone game built with [LÖVE (Love2D)](https://love2d.org/) 11.5, featuring 2D raycasted cone lighting with platform occlusion, neon pad signage, a whole-screen CRT shader, a live drone-handling tuner, and an in-game visual level editor.

## Requirements

- [LÖVE 11.5](https://love2d.org/)

## How to Run

From the project root directory:

### macOS
If `love` is in your `PATH`:
```sh
love .
```

Or using the installed macOS app bundle directly:
```sh
/Applications/love.app/Contents/MacOS/love .
```

You can also drag the `lander` folder onto `love.app`.

### Linux
```sh
love .
```

### Windows
```powershell
& "C:\Program Files\LOVE\love.exe" .
```

## Controls

| Action | Keys |
| --- | --- |
| Upward thrust | `W`, `I`, `Up`, or `Space` |
| Side thrust (left / right) | `A`/`D`, `J`/`L`, or `Left`/`Right` |
| Restart level | `R` |
| Previous / Next level | `[` / `]` |
| Live Drone & Visuals Tuner | `T` or `Tab` |
| Visual Level Editor | `E` |
| Close panel / Quit | `Esc` |

## Tuning & Level Design

- **Live Tuner (`T`):** Adjust drone physics (`gravity`, `thrust`, `sideThrust`, drag, tilt, safe landing speeds, passenger weight), `Ambient Light`, and `CRT Shader` strength while flying. Click **Save Tuning** to persist changes to `drone_tuning.lua`, or edit defaults in `src/config.lua`.
- **Level Editor (`E`):** Drag on empty space to create platforms/walls, click & drag to move, drag the bottom-right corner to resize, `P` to toggle Pad/Wall, `L` to add a light source (`-`/`=` for cone width, drag the dot to aim), `S` to move spawn, `N` to add passenger routes, and `Cmd+S`/`Ctrl+S` to save back to `levels/levelN.lua`.
