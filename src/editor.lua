-- Visual In-Game Level Editor ([E] to toggle).
-- Create, move, resize platforms & landing pads, set spawn, edit passenger routes,
-- and save directly to levels/<filename>.lua.

local Level = require("src.level")

local Editor = {
    active = false,
    gridSize = 20,
    snap = true,
    selected = nil,      -- selected platform table
    selectedLight = nil, -- selected light table
    mode = nil,          -- "move" | "resize" | "create" | "moveLight" | "aimLight" | "pan" | nil
    dragOffsetX = 0,
    dragOffsetY = 0,
    createStartX = 0,
    createStartY = 0,
    createCurrentX = 0,
    createCurrentY = 0,
    createAsPad = true,  -- default new platforms to landing pads (toggle with P)
    panStartMouseX = 0,
    panStartMouseY = 0,
    panStartCamX = 0,
    panStartCamY = 0,
}

local function snapVal(v)
    if not Editor.snap then return math.floor(v + 0.5) end
    return math.floor(v / Editor.gridSize + 0.5) * Editor.gridSize
end

local function screenToWorld(mx, my, cam)
    return mx + cam.x, my + cam.y
end

local function getRoutePanelRect()
    local sw = love.graphics.getWidth()
    return sw - 236, 14, 222, 260
end

local function isPointInRoutePanel(mx, my)
    local x, y, w, h = getRoutePanelRect()
    return mx >= x and mx <= x + w and my >= y and my <= y + h
end

local function getToolbarButtons()
    local x = 14
    local y = 52
    local bw, bh, gap = 96, 28, 6
    return {
        { id = "save",   label = "Save (Cmd+S)", x = x,                y = y, w = 112, h = bh },
        { id = "new",    label = "+ New Level",  x = x + 112 + gap,    y = y, w = 104, h = bh },
        { id = "toggle", label = Editor.createAsPad and "Draw: PAD" or "Draw: WALL",
                                                 x = x + 216 + gap*2,  y = y, w = 104, h = bh },
        { id = "snap",   label = Editor.snap and "Snap: ON" or "Snap: OFF",
                                                 x = x + 320 + gap*3,  y = y, w = bw,  h = bh },
    }
end

local function isPointInToolbar(mx, my)
    for _, b in ipairs(getToolbarButtons()) do
        if mx >= b.x and mx <= b.x + b.w and my >= b.y and my <= b.y + b.h then
            return b.id
        end
    end
    return nil
end

local function cyclePadId(levelData, currentId)
    local pads = Level.getPads(levelData)
    if #pads == 0 then return currentId end
    for i, p in ipairs(pads) do
        if p.id == currentId then
            local nextPad = pads[(i % #pads) + 1]
            return nextPad.id
        end
    end
    return pads[1].id
end

function Editor.enter(levelData)
    Editor.active = true
    Editor.selected = nil
    Editor.selectedLight = nil
    Editor.mode = nil
end

function Editor.exit()
    Editor.active = false
    Editor.selected = nil
    Editor.selectedLight = nil
    Editor.mode = nil
end

function Editor.cleanupInvalidPassengers(levelData)
    for i = #levelData.passengers, 1, -1 do
        local pax = levelData.passengers[i]
        if not Level.getPadById(levelData, pax.from)
           or not Level.getPadById(levelData, pax.to) then
            table.remove(levelData.passengers, i)
        end
    end
end

function Editor.addPassengerRoute(levelData, notify)
    local pads = Level.getPads(levelData)
    if #pads < 2 then
        if notify then notify("Need at least 2 landing pads to add a passenger") end
        return
    end
    local idx = (#levelData.passengers % #pads) + 1
    local toIdx = (idx % #pads) + 1
    table.insert(levelData.passengers, {
        from = pads[idx].id,
        to = pads[toIdx].id,
    })
end

function Editor.mousepressed(mx, my, button, levelData, cam, callbacks)
    if not Editor.active then return false end

    -- Middle or right mouse pans camera
    if button == 2 or button == 3 then
        Editor.mode = "pan"
        Editor.panStartMouseX = mx
        Editor.panStartMouseY = my
        Editor.panStartCamX = cam.x
        Editor.panStartCamY = cam.y
        return true
    end

    if button ~= 1 then return false end

    -- Toolbar clicks
    local btnId = isPointInToolbar(mx, my)
    if btnId then
        if btnId == "save" then
            local ok, msg = Level.save(levelData)
            callbacks.notify(ok and msg or ("Save failed: " .. msg))
        elseif btnId == "new" then
            callbacks.createNewLevel()
        elseif btnId == "toggle" then
            Editor.createAsPad = not Editor.createAsPad
        elseif btnId == "snap" then
            Editor.snap = not Editor.snap
        end
        return true
    end

    -- Passenger routes panel clicks
    if isPointInRoutePanel(mx, my) then
        local rx, ry, rw, rh = getRoutePanelRect()
        -- "+ Add" button at bottom of panel
        if mx >= rx + 10 and mx <= rx + rw - 10 and my >= ry + rh - 36 and my <= ry + rh - 10 then
            Editor.addPassengerRoute(levelData, callbacks.notify)
            return true
        end
        -- Route rows
        local startY = ry + 36
        for i, pax in ipairs(levelData.passengers) do
            local y = startY + (i - 1) * 26
            if y > ry + rh - 44 then break end
            if my >= y and my <= y + 22 then
                -- Click "from" badge
                if mx >= rx + 12 and mx <= rx + 68 then
                    pax.from = cyclePadId(levelData, pax.from)
                    return true
                -- Click "to" badge
                elseif mx >= rx + 92 and mx <= rx + 148 then
                    pax.to = cyclePadId(levelData, pax.to)
                    return true
                -- Click delete [x]
                elseif mx >= rx + rw - 34 and mx <= rx + rw - 10 then
                    table.remove(levelData.passengers, i)
                    return true
                end
            end
        end
        return true
    end

    local wx, wy = screenToWorld(mx, my, cam)

    -- Check aim/radius handle of currently selected light
    if Editor.selectedLight then
        local l = Editor.selectedLight
        local handleDist = math.min(110, (l.radius or 450) * 0.35)
        local hx = l.x + math.cos(l.angle or 1.571) * handleDist
        local hy = l.y + math.sin(l.angle or 1.571) * handleDist
        if (wx - hx) ^ 2 + (wy - hy) ^ 2 <= 14 * 14 then
            Editor.mode = "aimLight"
            return true
        end
    end

    -- Check if clicking an existing light source
    if levelData.lights then
        for i = #levelData.lights, 1, -1 do
            local l = levelData.lights[i]
            if (wx - l.x) ^ 2 + (wy - l.y) ^ 2 <= 16 * 16 then
                Editor.selectedLight = l
                Editor.selected = nil
                Editor.mode = "moveLight"
                Editor.dragOffsetX = wx - l.x
                Editor.dragOffsetY = wy - l.y
                return true
            end
        end
    end

    -- Check resize handle of currently selected platform
    if Editor.selected then
        local p = Editor.selected
        local hx, hy = p.x + p.w, p.y + p.h
        if math.abs(wx - hx) <= 12 and math.abs(wy - hy) <= 12 then
            Editor.mode = "resize"
            return true
        end
    end

    -- Check if clicking an existing platform (topmost first)
    for i = #levelData.platforms, 1, -1 do
        local p = levelData.platforms[i]
        if wx >= p.x and wx <= p.x + p.w and wy >= p.y and wy <= p.y + p.h then
            Editor.selected = p
            Editor.selectedLight = nil
            Editor.mode = "move"
            Editor.dragOffsetX = wx - p.x
            Editor.dragOffsetY = wy - p.y
            return true
        end
    end

    -- Empty space: start creating a new platform
    Editor.selected = nil
    Editor.selectedLight = nil
    Editor.mode = "create"
    Editor.createStartX = snapVal(wx)
    Editor.createStartY = snapVal(wy)
    Editor.createCurrentX = Editor.createStartX
    Editor.createCurrentY = Editor.createStartY
    return true
end

function Editor.mousemoved(mx, my, levelData, cam)
    if not Editor.active or not Editor.mode then return false end

    if Editor.mode == "pan" then
        cam.x = Editor.panStartCamX - (mx - Editor.panStartMouseX)
        cam.y = Editor.panStartCamY - (my - Editor.panStartMouseY)
        return true
    end

    local wx, wy = screenToWorld(mx, my, cam)

    if Editor.mode == "move" and Editor.selected then
        Editor.selected.x = snapVal(wx - Editor.dragOffsetX)
        Editor.selected.y = snapVal(wy - Editor.dragOffsetY)
        return true
    elseif Editor.mode == "resize" and Editor.selected then
        local p = Editor.selected
        p.w = math.max(40, snapVal(wx - p.x))
        p.h = math.max(20, snapVal(wy - p.y))
        return true
    elseif Editor.mode == "moveLight" and Editor.selectedLight then
        Editor.selectedLight.x = snapVal(wx - Editor.dragOffsetX)
        Editor.selectedLight.y = snapVal(wy - Editor.dragOffsetY)
        return true
    elseif Editor.mode == "aimLight" and Editor.selectedLight then
        local l = Editor.selectedLight
        local dx, dy = wx - l.x, wy - l.y
        l.angle = math.atan2(dy, dx)
        l.radius = math.max(120, math.min(1200, math.floor(math.sqrt(dx * dx + dy * dy) * 2.85)))
        return true
    elseif Editor.mode == "create" then
        Editor.createCurrentX = snapVal(wx)
        Editor.createCurrentY = snapVal(wy)
        return true
    end

    return false
end

function Editor.mousereleased(button, levelData)
    if not Editor.active then return false end

    if Editor.mode == "create" and button == 1 then
        local x = math.min(Editor.createStartX, Editor.createCurrentX)
        local y = math.min(Editor.createStartY, Editor.createCurrentY)
        local w = math.abs(Editor.createCurrentX - Editor.createStartX)
        local h = math.abs(Editor.createCurrentY - Editor.createStartY)
        if w >= 30 and h >= 14 then
            local isPad = Editor.createAsPad
            local newPlat = {
                id = isPad and Level.nextPadId(levelData) or Level.nextWallId(levelData),
                x = x,
                y = y,
                w = w,
                h = h,
                pad = isPad,
            }
            table.insert(levelData.platforms, newPlat)
            Level.assignPadColors(levelData)
            Editor.selected = newPlat
        end
    end

    Editor.mode = nil
    return true
end

function Editor.keypressed(key, levelData, cam, callbacks)
    if not Editor.active then return false end

    local cmd = love.keyboard.isDown("lgui", "rgui", "lctrl", "rctrl")
    if cmd and key == "s" then
        local ok, msg = Level.save(levelData)
        callbacks.notify(ok and msg or ("Save failed: " .. msg))
        return true
    end

    if key == "g" then
        Editor.snap = not Editor.snap
        callbacks.notify(Editor.snap and "Grid snap: ON" or "Grid snap: OFF")
        return true
    end

    if key == "p" then
        if Editor.selected then
            local p = Editor.selected
            p.pad = not p.pad
            p.id = p.pad and Level.nextPadId(levelData) or Level.nextWallId(levelData)
            Level.assignPadColors(levelData)
            Editor.cleanupInvalidPassengers(levelData)
            callbacks.notify(p.pad and ("Converted to Landing Pad " .. p.id) or ("Converted to Wall " .. p.id))
        else
            Editor.createAsPad = not Editor.createAsPad
            callbacks.notify(Editor.createAsPad and "Draw mode: Landing Pad" or "Draw mode: Obstacle Wall")
        end
        return true
    end

    if key == "s" then
        local mx, my = love.mouse.getPosition()
        local wx, wy = screenToWorld(mx, my, cam)
        levelData.spawn.x = snapVal(wx)
        levelData.spawn.y = snapVal(wy)
        callbacks.notify("Moved drone spawn point")
        return true
    end

    if key == "n" then
        Editor.addPassengerRoute(levelData, callbacks.notify)
        return true
    end

    if key == "l" then
        local mx, my = love.mouse.getPosition()
        local wx, wy = screenToWorld(mx, my, cam)
        levelData.lights = levelData.lights or {}
        local newLight = {
            x = snapVal(wx),
            y = snapVal(wy),
            radius = 520,
            angle = math.pi * 0.5,
            spread = 1.0,
            intensity = 1.05,
            color = { 1.0, 0.92, 0.76 },
        }
        table.insert(levelData.lights, newLight)
        Editor.selectedLight = newLight
        Editor.selected = nil
        callbacks.notify("Added light source (drag dot to aim, -/+ for cone width)")
        return true
    end

    if Editor.selectedLight and (key == "-" or key == "=" or key == "+") then
        local delta = (key == "-") and -0.12 or 0.12
        Editor.selectedLight.spread = math.max(0.25, math.min(math.pi * 2, (Editor.selectedLight.spread or 1.0) + delta))
        callbacks.notify(string.format("Light cone spread: %.0f deg", math.deg(Editor.selectedLight.spread)))
        return true
    end

    if (key == "backspace" or key == "delete") and Editor.selectedLight then
        for i, l in ipairs(levelData.lights or {}) do
            if l == Editor.selectedLight then
                table.remove(levelData.lights, i)
                break
            end
        end
        Editor.selectedLight = nil
        callbacks.notify("Deleted light source")
        return true
    end

    if (key == "backspace" or key == "delete") and Editor.selected then
        for i, p in ipairs(levelData.platforms) do
            if p == Editor.selected then
                table.remove(levelData.platforms, i)
                break
            end
        end
        Editor.selected = nil
        Level.assignPadColors(levelData)
        Editor.cleanupInvalidPassengers(levelData)
        return true
    end

    return false
end

function Editor.drawWorld(levelData)
    if not Editor.active then return end

    local ww, wh = levelData.world.width, levelData.world.height

    -- Grid lines
    love.graphics.setColor(1, 1, 1, 0.05)
    love.graphics.setLineWidth(1)
    for x = 0, ww, Editor.gridSize do
        love.graphics.line(x, 0, x, wh)
    end
    for y = 0, wh, Editor.gridSize do
        love.graphics.line(0, y, ww, y)
    end

    -- World boundary
    love.graphics.setColor(0.4, 0.65, 0.95, 0.45)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", 0, 0, ww, wh)

    -- Spawn point marker
    local sx, sy = levelData.spawn.x, levelData.spawn.y
    love.graphics.setColor(0.35, 0.95, 0.6, 0.9)
    love.graphics.circle("line", sx, sy, 14)
    love.graphics.line(sx - 20, sy, sx + 20, sy)
    love.graphics.line(sx, sy - 20, sx, sy + 20)
    love.graphics.print("SPAWN", sx - 20, sy - 30)

    -- Selected light highlight & aim handle
    if Editor.selectedLight then
        local l = Editor.selectedLight
        local ang = l.angle or (math.pi * 0.5)
        local handleDist = math.min(110, (l.radius or 450) * 0.35)
        local hx = l.x + math.cos(ang) * handleDist
        local hy = l.y + math.sin(ang) * handleDist
        love.graphics.setColor(1.0, 0.9, 0.3, 0.95)
        love.graphics.setLineWidth(2)
        love.graphics.circle("line", l.x, l.y, 16)
        love.graphics.line(l.x, l.y, hx, hy)
        love.graphics.circle("fill", hx, hy, 6)
    end

    -- Selected platform highlight & resize handle
    if Editor.selected then
        local p = Editor.selected
        love.graphics.setColor(1.0, 0.9, 0.3, 0.95)
        love.graphics.setLineWidth(2)
        love.graphics.rectangle("line", p.x - 2, p.y - 2, p.w + 4, p.h + 4, 3, 3)
        -- Resize handle (bottom-right)
        love.graphics.setColor(1.0, 0.9, 0.3, 1)
        love.graphics.rectangle("fill", p.x + p.w - 5, p.y + p.h - 5, 11, 11, 2, 2)
    end

    -- Creating new platform preview
    if Editor.mode == "create" then
        local x = math.min(Editor.createStartX, Editor.createCurrentX)
        local y = math.min(Editor.createStartY, Editor.createCurrentY)
        local w = math.abs(Editor.createCurrentX - Editor.createStartX)
        local h = math.abs(Editor.createCurrentY - Editor.createStartY)
        if Editor.createAsPad then
            love.graphics.setColor(0.3, 0.85, 1.0, 0.35)
        else
            love.graphics.setColor(0.8, 0.5, 0.4, 0.35)
        end
        love.graphics.rectangle("fill", x, y, w, h)
        love.graphics.setColor(1, 1, 1, 0.85)
        love.graphics.rectangle("line", x, y, w, h)
    end

    love.graphics.setLineWidth(1)
end

function Editor.drawUI(levelData, smallFont, uiFont)
    if not Editor.active then return end

    local mx, my = love.mouse.getPosition()

    -- Top-left Editor banner
    love.graphics.setColor(0.95, 0.72, 0.2, 0.95)
    love.graphics.setFont(uiFont)
    love.graphics.print("LEVEL EDITOR — " .. (levelData.filename or ""), 14, 18)

    -- Toolbar buttons
    love.graphics.setFont(smallFont)
    for _, b in ipairs(getToolbarButtons()) do
        local hover = mx >= b.x and mx <= b.x + b.w and my >= b.y and my <= b.y + b.h
        love.graphics.setColor(hover and 0.28 or 0.16, hover and 0.36 or 0.21, hover and 0.48 or 0.30, 0.95)
        love.graphics.rectangle("fill", b.x, b.y, b.w, b.h, 5, 5)
        love.graphics.setColor(0.75, 0.85, 0.98, 0.8)
        love.graphics.rectangle("line", b.x, b.y, b.w, b.h, 5, 5)
        love.graphics.setColor(0.95, 0.98, 1.0)
        love.graphics.printf(b.label, b.x, b.y + 7, b.w, "center")
    end

    -- Passenger routes panel (top-right)
    local rx, ry, rw, rh = getRoutePanelRect()
    love.graphics.setColor(0.07, 0.09, 0.14, 0.92)
    love.graphics.rectangle("fill", rx, ry, rw, rh, 8, 8)
    love.graphics.setColor(0.32, 0.42, 0.58, 0.85)
    love.graphics.rectangle("line", rx, ry, rw, rh, 8, 8)

    love.graphics.setFont(uiFont)
    love.graphics.setColor(0.92, 0.96, 1.0)
    love.graphics.print("Passengers (" .. #levelData.passengers .. ")", rx + 12, ry + 10)

    love.graphics.setFont(smallFont)
    local startY = ry + 36
    for i, pax in ipairs(levelData.passengers) do
        local y = startY + (i - 1) * 26
        if y > ry + rh - 44 then break end

        local fromPad = Level.getPadById(levelData, pax.from)
        local toPad = Level.getPadById(levelData, pax.to)
        local fc = (fromPad and fromPad.color) or { 0.7, 0.7, 0.7 }
        local tc = (toPad and toPad.color) or { 0.7, 0.7, 0.7 }

        -- From badge
        love.graphics.setColor(fc[1], fc[2], fc[3], 0.25)
        love.graphics.rectangle("fill", rx + 12, y, 54, 21, 4, 4)
        love.graphics.setColor(fc[1], fc[2], fc[3], 1)
        love.graphics.printf("Pad " .. pax.from, rx + 12, y + 3, 54, "center")

        -- Arrow
        love.graphics.setColor(0.75, 0.82, 0.9)
        love.graphics.printf("->", rx + 68, y + 3, 22, "center")

        -- To badge
        love.graphics.setColor(tc[1], tc[2], tc[3], 0.25)
        love.graphics.rectangle("fill", rx + 92, y, 54, 21, 4, 4)
        love.graphics.setColor(tc[1], tc[2], tc[3], 1)
        love.graphics.printf("Pad " .. pax.to, rx + 92, y + 3, 54, "center")

        -- Delete [x]
        love.graphics.setColor(0.85, 0.35, 0.35, 0.85)
        love.graphics.rectangle("fill", rx + rw - 32, y, 20, 21, 4, 4)
        love.graphics.setColor(1, 1, 1)
        love.graphics.printf("x", rx + rw - 32, y + 3, 20, "center")
    end

    -- "+ Add Passenger" button
    local bx, by, bw, bh = rx + 10, ry + rh - 36, rw - 20, 26
    local hoverAdd = mx >= bx and mx <= bx + bw and my >= by and my <= by + bh
    love.graphics.setColor(hoverAdd and 0.24 or 0.16, hoverAdd and 0.62 or 0.48, hoverAdd and 0.82 or 0.68)
    love.graphics.rectangle("fill", bx, by, bw, bh, 5, 5)
    love.graphics.setColor(1, 1, 1)
    love.graphics.printf("+ Add Passenger [N]", bx, by + 6, bw, "center")

    -- Bottom help bar
    local sw, sh = love.graphics.getDimensions()
    love.graphics.setColor(0.05, 0.07, 0.11, 0.88)
    love.graphics.rectangle("fill", 0, sh - 30, sw, 30)
    love.graphics.setColor(0.78, 0.85, 0.94)
    love.graphics.printf(
        "Drag: New/Move  |  P: Pad/Wall  |  L: Add Light (-/+ width)  |  S: Spawn  |  Del: Delete  |  Right-Drag: Pan  |  E: Play",
        10, sh - 22, sw - 20, "center"
    )
end

return Editor
