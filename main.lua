-- Lander — Passenger Drone Side-Platformer (LÖVE 11.5)

local Config    = require("src.config")
local Level     = require("src.level")
local Drone     = require("src.drone")
local Passenger = require("src.passenger")
local Tuner     = require("src.tuner")
local Editor    = require("src.editor")
local Lighting  = require("src.lighting")
local CRT       = require("src.crt")

local state = {
    levelFiles = {},
    levelIndex = 1,
    levelData = nil,
    drone = nil,
    passengers = {},
    cam = { x = 0, y = 0 },
    stars = {},
    levelComplete = false,
    toast = nil,
    toastTimer = 0,
    time = 0,
}

local fonts = {}

local function notify(msg)
    state.toast = msg
    state.toastTimer = 2.6
end

local function generateStars()
    state.stars = {}
    math.randomseed(42)
    for i = 1, 90 do
        table.insert(state.stars, {
            x = math.random() * 1800,
            y = math.random() * 1000,
            r = 0.8 + math.random() * 1.4,
            a = 0.2 + math.random() * 0.55,
            twinkle = math.random() * math.pi * 2,
        })
    end
    math.randomseed(os.time())
end

local function resetRun()
    local d = state.levelData
    state.drone = Drone.new(d.spawn.x, d.spawn.y)
    state.passengers = Passenger.createAll(d)
    state.levelComplete = false
end

local function loadLevelByIndex(idx)
    state.levelFiles = Level.listFiles()
    if #state.levelFiles == 0 then
        local blank = Level.createBlank(1)
        Level.save(blank)
        state.levelFiles = Level.listFiles()
    end
    state.levelIndex = ((idx - 1) % #state.levelFiles) + 1
    state.levelData = Level.load(state.levelFiles[state.levelIndex])
    resetRun()
    notify(string.format("Level %d: %s", state.levelIndex, state.levelData.name))
end

local function createNewLevel()
    state.levelFiles = Level.listFiles()
    local nextNum = #state.levelFiles + 1
    local blank = Level.createBlank(nextNum)
    local ok, msg = Level.save(blank)
    state.levelFiles = Level.listFiles()
    state.levelData = blank
    for i, f in ipairs(state.levelFiles) do
        if f == blank.filename then
            state.levelIndex = i
            break
        end
    end
    resetRun()
    notify(ok and ("Created " .. blank.filename) or msg)
end

local function updateCamera(dt)
    local sw, sh = love.graphics.getDimensions()
    local ww, wh = state.levelData.world.width, state.levelData.world.height

    if Editor.active then
        return
    end

    local targetX, targetY
    if ww <= sw then
        targetX = (ww - sw) * 0.5
    else
        targetX = state.drone.x - sw * 0.5
        targetX = math.max(0, math.min(ww - sw, targetX))
    end

    if wh <= sh then
        targetY = (wh - sh) * 0.5
    else
        targetY = state.drone.y - sh * 0.5
        targetY = math.max(0, math.min(wh - sh, targetY))
    end

    local smooth = math.min(1, 6.5 * dt)
    state.cam.x = state.cam.x + (targetX - state.cam.x) * smooth
    state.cam.y = state.cam.y + (targetY - state.cam.y) * smooth
end

local function countDelivered()
    local delivered = 0
    for _, p in ipairs(state.passengers) do
        if p.state == "delivered" then
            delivered = delivered + 1
        end
    end
    return delivered, #state.passengers
end

function love.load()
    love.graphics.setBackgroundColor(0.06, 0.08, 0.13)
    fonts.small  = love.graphics.newFont(12)
    fonts.ui     = love.graphics.newFont(15)
    fonts.big    = love.graphics.newFont(30)
    fonts.pad    = love.graphics.newFont(14)
    fonts.bubble = love.graphics.newFont(15)
    fonts.neon   = love.graphics.newFont(18)

    Config.load()
    Lighting.init()
    CRT.init()
    generateStars()
    loadLevelByIndex(1)
end

function love.resize(w, h)
    Lighting.resize(w, h)
    CRT.resize(w, h)
end

function love.update(dt)
    dt = math.min(dt, 0.05)
    state.time = state.time + dt

    if state.toastTimer > 0 then
        state.toastTimer = state.toastTimer - dt
        if state.toastTimer <= 0 then
            state.toast = nil
        end
    end

    if not Editor.active then
        local controlsEnabled = not state.levelComplete
        state.drone:update(dt, Config.values, state.levelData, controlsEnabled)

        if not state.drone.crashed then
            for _, pax in ipairs(state.passengers) do
                pax:update(dt, state.drone, Config.values)
            end
            local delivered, total = countDelivered()
            if total > 0 and delivered == total and not state.levelComplete then
                state.levelComplete = true
            end
        end
    end

    updateCamera(dt)
end

local function drawBackground()
    local sw, sh = love.graphics.getDimensions()

    -- Subtle parallax stars
    for _, s in ipairs(state.stars) do
        local px = (s.x - state.cam.x * 0.15) % (sw + 40) - 20
        local py = (s.y - state.cam.y * 0.15) % (sh + 40) - 20
        local twinkle = 0.65 + 0.35 * math.sin(state.time * 1.8 + s.twinkle)
        love.graphics.setColor(0.75, 0.85, 1.0, s.a * twinkle)
        love.graphics.circle("fill", px, py, s.r)
    end
end

local function drawPlatforms()
    for _, p in ipairs(state.levelData.platforms) do
        if p.pad then
            local c = p.color or { 0.35, 0.82, 0.96 }
            -- Platform metal body (lit by world lighting)
            love.graphics.setColor(0.14, 0.18, 0.26)
            love.graphics.rectangle("fill", p.x, p.y, p.w, p.h, 4, 4)

            -- Subtle base outline
            love.graphics.setColor(c[1], c[2], c[3], 0.35)
            love.graphics.setLineWidth(1.5)
            love.graphics.rectangle("line", p.x, p.y, p.w, p.h, 4, 4)
        else
            -- Solid obstacle / wall
            love.graphics.setColor(0.19, 0.22, 0.29)
            love.graphics.rectangle("fill", p.x, p.y, p.w, p.h, 3, 3)
            love.graphics.setColor(0.36, 0.42, 0.52)
            love.graphics.setLineWidth(1.5)
            love.graphics.rectangle("line", p.x, p.y, p.w, p.h, 3, 3)
        end
    end
    love.graphics.setLineWidth(1)
end

-- Emissive neon signs & landing strips on pads (drawn after lighting pass)
local function drawPadNeons()
    -- Identify active destination pads for passengers currently aboard the drone
    local targets = {}
    if not Editor.active and state.drone and state.drone.passengers then
        for _, pax in ipairs(state.drone.passengers) do
            if pax.toId then
                targets[pax.toId] = true
            end
        end
    end

    love.graphics.setFont(fonts.neon)
    local fh = fonts.neon:getHeight()

    for _, p in ipairs(state.levelData.platforms) do
        if p.pad then
            local c = p.color or { 0.35, 0.82, 0.96 }
            local id = p.id or "?"
            local isTarget = targets[id] == true

            -- Target pad is brighter and flashes gently; other pads stay calmer & dimmer
            local power
            if isTarget then
                local wave = 0.5 + 0.5 * math.sin(state.time * 4.5)
                power = 0.72 + 0.38 * wave
            else
                power = 0.46
            end

            -- Glowing top landing strip
            love.graphics.setBlendMode("add")
            love.graphics.setColor(c[1], c[2], c[3], (isTarget and 0.28 or 0.10) * power)
            love.graphics.rectangle("fill", p.x - 4, p.y - 4, p.w + 8, 12, 6, 6)
            love.graphics.setBlendMode("alpha")

            love.graphics.setColor(
                math.min(1, c[1] * (0.65 + 0.5 * power)),
                math.min(1, c[2] * (0.65 + 0.5 * power)),
                math.min(1, c[3] * (0.65 + 0.5 * power)),
                math.min(1, 0.45 + 0.55 * power)
            )
            love.graphics.rectangle("fill", p.x + 2, p.y, p.w - 4, 4, 2, 2)

            -- Corner beacons
            love.graphics.setColor(c[1], c[2], c[3], math.min(1, 0.4 + 0.6 * power))
            love.graphics.circle("fill", p.x + 8, p.y + 2, isTarget and 3.5 or 2.5)
            love.graphics.circle("fill", p.x + p.w - 8, p.y + 2, isTarget and 3.5 or 2.5)

            -- Mounted neon letter sign centered on the platform
            local sw, sh = 38, 28
            local sx = p.x + (p.w - sw) * 0.5
            local sy = p.y + p.h - 2

            -- Dark backing plate for the neon sign
            love.graphics.setColor(0.05, 0.07, 0.11, 0.92)
            love.graphics.rectangle("fill", sx, sy, sw, sh, 6, 6)

            -- Multi-layer additive neon bloom
            love.graphics.setBlendMode("add")
            love.graphics.setColor(c[1], c[2], c[3], (isTarget and 0.24 or 0.09) * power)
            love.graphics.rectangle("fill", sx - 12, sy - 10, sw + 24, sh + 20, 14, 14)

            love.graphics.setColor(c[1], c[2], c[3], (isTarget and 0.42 or 0.16) * power)
            love.graphics.setLineWidth(isTarget and 5 or 3.5)
            love.graphics.rectangle("line", sx, sy, sw, sh, 6, 6)

            -- Glowing letter halo
            local textY = sy + (sh - fh) * 0.5
            love.graphics.setColor(c[1], c[2], c[3], (isTarget and 0.65 or 0.28) * power)
            love.graphics.printf(id, sx - 1, textY, sw, "center")
            love.graphics.printf(id, sx + 1, textY, sw, "center")
            love.graphics.printf(id, sx, textY - 1, sw, "center")
            love.graphics.printf(id, sx, textY + 1, sw, "center")
            love.graphics.setBlendMode("alpha")

            -- Crisp neon tube border
            local coreMix = isTarget and (0.45 * power) or 0.12
            local cr = c[1] + (1 - c[1]) * coreMix
            local cg = c[2] + (1 - c[2]) * coreMix
            local cb = c[3] + (1 - c[3]) * coreMix
            love.graphics.setColor(cr, cg, cb, math.min(1, 0.45 + 0.55 * power))
            love.graphics.setLineWidth(isTarget and 2.2 or 1.6)
            love.graphics.rectangle("line", sx, sy, sw, sh, 6, 6)

            -- Bright neon letter core
            love.graphics.setColor(cr, cg, cb, math.min(1, 0.55 + 0.45 * power))
            love.graphics.printf(id, sx, textY, sw, "center")
        end
    end
    love.graphics.setLineWidth(1)
end

local function drawHUD()
    local sw, sh = love.graphics.getDimensions()
    local delivered, total = countDelivered()
    local drone = state.drone
    local cfg = Config.values

    -- Top-left status card
    love.graphics.setColor(0.06, 0.09, 0.14, 0.82)
    love.graphics.rectangle("fill", 14, 14, 270, 96, 8, 8)
    love.graphics.setColor(0.28, 0.36, 0.48, 0.65)
    love.graphics.rectangle("line", 14, 14, 270, 96, 8, 8)

    love.graphics.setFont(fonts.ui)
    love.graphics.setColor(0.94, 0.97, 1.0)
    love.graphics.print(string.format("%d. %s", state.levelIndex, state.levelData.name), 26, 22)

    love.graphics.setFont(fonts.small)
    love.graphics.setColor(0.75, 0.84, 0.94)
    love.graphics.print(string.format("Delivered: %d / %d", delivered, total), 26, 46)

    -- Carrying indicator
    local aboardText = "Aboard: none"
    if #drone.passengers > 0 then
        local dests = {}
        for _, pax in ipairs(drone.passengers) do
            table.insert(dests, "->" .. pax.toId)
        end
        aboardText = "Aboard: " .. table.concat(dests, ", ")
    end
    love.graphics.setColor(0.45, 0.88, 1.0)
    love.graphics.print(aboardText, 26, 65)

    -- Speed & Landing Safety indicator
    local safe = drone:isSafeToLand(cfg)
    if safe then
        love.graphics.setColor(0.42, 0.92, 0.58)
    else
        love.graphics.setColor(0.98, 0.38, 0.35)
    end
    love.graphics.print(
        string.format("Vx: %4.0f   Vy: %4.0f  [%s]",
            drone.vx, drone.vy, safe and "SAFE" or "TOO FAST"),
        26, 84
    )

    -- Bottom control hints
    love.graphics.setColor(0.05, 0.07, 0.11, 0.80)
    love.graphics.rectangle("fill", 0, sh - 28, sw, 28)
    love.graphics.setColor(0.68, 0.76, 0.86)
    love.graphics.printf(
        "WASD / IJKL / Arrows / Space: Fly   |   R: Restart   |   T: Tune   |   E: Editor   |   [ / ]: Level",
        10, sh - 21, sw - 20, "center"
    )

    -- Crash overlay
    if drone.crashed then
        love.graphics.setColor(0.05, 0.07, 0.12, 0.76)
        love.graphics.rectangle("fill", sw * 0.5 - 210, sh * 0.5 - 66, 420, 132, 12, 12)
        love.graphics.setColor(0.98, 0.38, 0.35)
        love.graphics.setLineWidth(2)
        love.graphics.rectangle("line", sw * 0.5 - 210, sh * 0.5 - 66, 420, 132, 12, 12)
        love.graphics.setLineWidth(1)

        love.graphics.setFont(fonts.big)
        love.graphics.printf("CRASHED", 0, sh * 0.5 - 48, sw, "center")
        love.graphics.setFont(fonts.ui)
        love.graphics.setColor(0.92, 0.84, 0.84)
        love.graphics.printf(drone.crashReason or "", 0, sh * 0.5 - 6, sw, "center")
        love.graphics.setColor(0.75, 0.85, 0.96)
        love.graphics.printf("Press [R] to Retry", 0, sh * 0.5 + 26, sw, "center")
    elseif state.levelComplete then
        love.graphics.setColor(0.05, 0.10, 0.14, 0.82)
        love.graphics.rectangle("fill", sw * 0.5 - 220, sh * 0.5 - 66, 440, 132, 12, 12)
        love.graphics.setColor(0.38, 0.92, 0.58)
        love.graphics.setLineWidth(2)
        love.graphics.rectangle("line", sw * 0.5 - 220, sh * 0.5 - 66, 440, 132, 12, 12)
        love.graphics.setLineWidth(1)

        love.graphics.setFont(fonts.big)
        love.graphics.printf("ALL PASSENGERS DELIVERED!", 0, sh * 0.5 - 48, sw, "center")
        love.graphics.setFont(fonts.ui)
        love.graphics.setColor(0.85, 0.96, 0.90)
        love.graphics.printf("Press [Enter] for Next Level   |   [R] to Replay", 0, sh * 0.5 + 16, sw, "center")
    end
end

function love.draw()
    local shakeX = (state.drone.shake > 0) and ((math.random() - 0.5) * state.drone.shake) or 0
    local shakeY = (state.drone.shake > 0) and ((math.random() - 0.5) * state.drone.shake) or 0
    local camX = math.floor(state.cam.x) - shakeX
    local camY = math.floor(state.cam.y) - shakeY

    -- 1. Build 2D raycasted lightmap (occluded by platforms)
    Lighting.renderLightmap(
        state.levelData,
        not Editor.active and state.drone or nil,
        camX,
        camY,
        Config.values.ambientLight
    )

    -- 2. Render entire game into CRT scene canvas
    CRT.beginScene()

    drawBackground()

    -- World space (lit)
    love.graphics.push()
    love.graphics.translate(-camX, -camY)

    -- Subtle world floor line
    love.graphics.setColor(0.20, 0.26, 0.36, 0.7)
    love.graphics.setLineWidth(2)
    love.graphics.line(0, state.levelData.world.height, state.levelData.world.width, state.levelData.world.height)
    love.graphics.setLineWidth(1)

    drawPlatforms()

    if not Editor.active then
        love.graphics.setFont(fonts.small)
        for _, pax in ipairs(state.passengers) do
            pax:draw()
        end
        state.drone:draw(Config.values)
    end

    love.graphics.pop()

    -- 3. Multiply lightmap onto the world
    Lighting.apply()

    -- 4. Emissive lamp fixtures, pad neon signs, passenger speech bubbles & editor overlays
    love.graphics.push()
    love.graphics.translate(-camX, -camY)
    drawPadNeons()
    Lighting.drawFixtures(state.levelData)
    if Editor.active then
        Editor.drawWorld(state.levelData)
    else
        for _, pax in ipairs(state.passengers) do
            pax:drawBubble(fonts.bubble)
        end
    end
    love.graphics.pop()

    -- 5. Screen-space UI
    if Editor.active then
        Editor.drawUI(state.levelData, fonts.small, fonts.ui)
    else
        drawHUD()
        Tuner.draw(fonts.small, fonts.ui)
    end

    -- Toast notification
    if state.toast then
        local sw = love.graphics.getWidth()
        love.graphics.setFont(fonts.ui)
        local tw = fonts.ui:getWidth(state.toast) + 32
        local tx = (sw - tw) * 0.5
        local alpha = math.min(1, state.toastTimer * 1.5)
        love.graphics.setColor(0.08, 0.13, 0.20, 0.92 * alpha)
        love.graphics.rectangle("fill", tx, 16, tw, 34, 8, 8)
        love.graphics.setColor(0.40, 0.85, 1.0, 0.9 * alpha)
        love.graphics.rectangle("line", tx, 16, tw, 34, 8, 8)
        love.graphics.setColor(0.95, 0.98, 1.0, alpha)
        love.graphics.printf(state.toast, tx, 24, tw, "center")
    end

    -- 6. Present through whole-screen CRT shader
    CRT.endScene(state.time, Config.values.crtStrength)
end

function love.keypressed(key)
    if key == "escape" then
        if Editor.active then
            Editor.exit()
            resetRun()
            notify("Exited Level Editor")
        elseif Tuner.open then
            Tuner.open = false
        else
            love.event.quit()
        end
        return
    end

    if key == "e" then
        if Editor.active then
            Editor.exit()
            resetRun()
            notify("Play Mode")
        else
            Tuner.open = false
            Editor.enter(state.levelData)
            notify("Level Editor Mode")
        end
        return
    end

    if Editor.active then
        Editor.keypressed(key, state.levelData, state.cam, {
            notify = notify,
            createNewLevel = createNewLevel,
        })
        return
    end

    if key == "t" or key == "tab" then
        Tuner.open = not Tuner.open
        return
    end

    if key == "r" then
        resetRun()
        return
    end

    if key == "]" then
        loadLevelByIndex(state.levelIndex + 1)
        return
    elseif key == "[" then
        loadLevelByIndex(state.levelIndex - 1)
        return
    end

    if state.levelComplete and (key == "return" or key == "kpenter") then
        loadLevelByIndex(state.levelIndex + 1)
        return
    end
end

function love.mousepressed(mx, my, button)
    if Editor.active then
        Editor.mousepressed(mx, my, button, state.levelData, state.cam, {
            notify = notify,
            createNewLevel = createNewLevel,
        })
        return
    end

    if Tuner.open then
        Tuner.mousepressed(mx, my, button, notify)
    end
end

function love.mousemoved(mx, my)
    if Editor.active then
        Editor.mousemoved(mx, my, state.levelData, state.cam)
        return
    end

    if Tuner.open then
        Tuner.mousemoved(mx, my)
    end
end

function love.mousereleased(mx, my, button)
    if Editor.active then
        Editor.mousereleased(button, state.levelData)
        return
    end

    if Tuner.open then
        Tuner.mousereleased(button)
    end
end
