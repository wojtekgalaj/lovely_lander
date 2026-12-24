# AGENTS.md

Guidance for AI coding agents working on **Lander**, a LÖVE 11.5 (LuaJIT) side-platformer passenger-drone game.

## Runtime & Verification

- **Engine:** LÖVE 11.5 (`t.version = "11.5"` in `conf.lua`), LuaJIT 2.1, zero external libraries or image/audio assets (all visuals are procedural vector graphics and GLSL shaders).
- **Run the game (macOS):**
  ```sh
  /Applications/love.app/Contents/MacOS/love .
  ```
  *(or `love .` if on `PATH`)*
- **Syntax check all Lua files:**
  ```sh
  for f in *.lua src/*.lua levels/*.lua; do luajit -bl "$f" > /dev/null && echo "OK: $f" || exit 1; done
  ```
- **LSP / Types:** `.luarc.json` configures `LuaJIT` and `${3rd}/love2d/library` for `lua-language-server`.

## Project Structure

LÖVE requires `main.lua` and `conf.lua` at the project root. All game modules live in `src/` and are imported with `require("src.<module>")`.

```text
lander/
├── conf.lua              # LÖVE window config (1280x720, resizable, MSAA 4, vsync)
├── main.lua              # Entry point, game state, camera, render pipeline, HUD, input routing
├── drone_tuning.lua      # Auto-loaded saved overrides from the in-game Tuner (created on Save)
├── .luarc.json           # LuaLS config for LuaJIT + love2d types
├── levels/               # Plain Lua level files, auto-discovered & sorted numerically
│   ├── level1.lua
│   ├── level2.lua
│   └── level3.lua
└── src/
    ├── config.lua        # Drone physics, ambientLight & crtStrength defaults, slider metadata, save/load
    ├── drone.lua         # Drone physics, AABB collision, safe/crash landing checks, particles, drawing
    ├── passenger.lua     # Passenger state machine (waiting/boarding/riding/exiting/delivered) & comic bubbles
    ├── level.lua         # Level discovery, loading, pad accent colors, Lua serializer & saver
    ├── lighting.lua      # 2D raycasted visibility-polygon cone lights occluded by platforms + fixtures
    ├── crt.lua           # Whole-screen CRT post-processing shader & offscreen scene canvas
    ├── tuner.lua         # Live in-game tuning slider panel ([T] / [Tab])
    └── editor.lua        # In-game visual level editor ([E]) for platforms, pads, spawn, routes, lights
```

## Rendering Pipeline (`main.lua` → `love.draw`)

Preserve this pass order when adding visual elements:

1. **Lightmap pass (`Lighting.renderLightmap`)**: Clears `Lighting.canvas` to `ambientLight`, then additively draws each map light's 2D raycasted visibility polygon (occluded by `levelData.platforms`) plus a subtle downward drone glow using a radial/cone GLSL shader.
2. **Begin scene (`CRT.beginScene`)**: Binds `CRT.canvas` for whole-screen rendering.
3. **Lit world pass**: Parallax stars, world floor line, platform metal bodies (`drawPlatforms`), passenger bodies (`pax:draw`), and the drone (`drone:draw`).
4. **Apply lighting (`Lighting.apply`)**: Multiplies `Lighting.canvas` onto `CRT.canvas` using `setBlendMode("multiply", "premultiplied")`.
5. **Emissive world pass** *(drawn after lighting so these stay bright over dark shadows)*:
   - `drawPadNeons()` — glowing top landing strips and mounted neon letter signs on pads; pads matching any passenger currently aboard `state.drone.passengers` glow brighter and pulse gently.
   - `Lighting.drawFixtures()` — lamp housings and glowing bulbs.
   - `pax:drawBubble()` — well-lit comic-book speech bubbles above waiting passengers.
   - `Editor.drawWorld()` — grid, world bounds, spawn reticle, selection/aim handles (when in Editor mode).
6. **Screen-space UI pass**: HUD (`drawHUD`), live `Tuner.draw`, or `Editor.drawUI`, plus centered toast notifications.
7. **CRT presentation (`CRT.endScene`)**: Draws `CRT.canvas` to the screen through the barrel-curvature/scanline/chromatic-aberration/vignette shader (`crtStrength` in `0..1`).

> **Note:** Any new offscreen `Canvas` must be resized in `love.resize(w, h)` alongside `Lighting.resize` and `CRT.resize`.

## Key Data Formats & Conventions

### Tuning Config (`src/config.lua`)
- Every tunable variable must be added to both `Config.defaults` and `Config.fields` (`key`, `label`, `min`, `max`, `step`, optional `integer = true`).
- `Config.values` holds the live runtime values. `Config.save()` writes `drone_tuning.lua` directly to the project folder via `io.open(love.filesystem.getSource() .. "/drone_tuning.lua", "w")` (with a `love.filesystem.write` fallback if packaged).

### Level Files (`levels/*.lua`)
Each level returns a plain Lua table:
```lua
return {
    name = "Training Bay",
    world = { width = 1280, height = 720 },
    spawn = { x = 220, y = 510 },
    platforms = {
        { id = "A", x = 120, y = 560, w = 220, h = 28, pad = true },
        { id = "W1", x = 660, y = 180, w = 48, h = 380, pad = false },
    },
    passengers = {
        { from = "A", to = "B" },
    },
    lights = {
        { x = 230, y = 90, radius = 620, angle = 1.571, spread = 0.90, intensity = 1.05, color = { 1.0, 0.92, 0.76 } },
    },
}
```
- `pad = true` platforms get letter IDs (`A`, `B`, ...) and deterministic accent colors assigned by `Level.assignPadColors`.
- `Level.save(data)` writes formatted Lua straight back to `levels/<filename>.lua` using `love.filesystem.getSource()`.

### Controls & Hotkeys
- **Flight (`src/drone.lua`):** `W` / `I` / `Up` / `Space` (thrust), `A`/`D` or `J`/`L` or `Left`/`Right` (side thrust & banking).
- **Play mode (`main.lua`):** `R` restart, `[` / `]` switch level, `T` / `Tab` toggle Tuner, `E` toggle Level Editor, `Enter` next level on completion, `Esc` close panel / quit.
- **Editor mode (`src/editor.lua`):** Left-drag empty space to draw platform, click/drag to move, corner handle to resize, `P` toggle Pad/Wall, `L` add light (`-`/`=` cone width, drag aim dot for angle & reach), `S` set spawn, `N` add passenger route, `G` toggle 20px grid snap, `Backspace`/`Delete` delete selected platform/light, right/middle-drag to pan camera, `Cmd+S`/`Ctrl+S` to save.

### LÖVE 11.5 Reminders
- Colors use `0.0`–`1.0` floats (not `0`–`255`).
- Always reset `love.graphics.setShader()`, `love.graphics.setBlendMode("alpha")`, and `love.graphics.setLineWidth(1)` after custom draws.
- Keep `t.window.highdpi` unset (default `false`) unless you also account for `love.graphics.getDPIScale()` in `screen_coords` inside `src/lighting.lua`'s fragment shader.
