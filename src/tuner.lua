-- Live in-game Drone Handling Tuner ([T] to toggle).
-- Allows tweaking every variable in Config.fields while flying.

local Config = require("src.config")

local Tuner = {
    open = false,
    draggingKey = nil,
    panelW = 310,
    rowH = 30,
    headerH = 40,
    footerH = 48,
}

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

function Tuner.getRect()
    local sw, sh = love.graphics.getDimensions()
    local x = sw - Tuner.panelW - 14
    local h = math.min(sh - 28, Tuner.headerH + #Config.fields * Tuner.rowH + Tuner.footerH + 8)
    local y = 14
    return x, y, Tuner.panelW, h
end

function Tuner.isPointInside(mx, my)
    if not Tuner.open then return false end
    local x, y, w, h = Tuner.getRect()
    return mx >= x and mx <= x + w and my >= y and my <= y + h
end

local function getSliderRect(index)
    local px, py, pw = Tuner.getRect()
    local ry = py + Tuner.headerH + (index - 1) * Tuner.rowH
    return px + 14, ry + 17, pw - 28, 10
end

local function getButtonRects()
    local px, py, pw, ph = Tuner.getRect()
    local by = py + ph - Tuner.footerH + 10
    local bw = (pw - 36) * 0.5
    local bh = 32
    return {
        reset = { x = px + 14, y = by, w = bw, h = bh },
        save  = { x = px + 22 + bw, y = by, w = bw, h = bh },
    }
end

local function setFieldFromMouse(field, sx, sw, mx)
    local t = clamp((mx - sx) / sw, 0, 1)
    local raw = field.min + t * (field.max - field.min)
    local stepped = math.floor(raw / field.step + 0.5) * field.step
    stepped = clamp(stepped, field.min, field.max)
    if field.integer then
        stepped = math.floor(stepped + 0.5)
    end
    Config.values[field.key] = stepped
end

function Tuner.mousepressed(mx, my, button, notify)
    if not Tuner.open or button ~= 1 then return false end
    if not Tuner.isPointInside(mx, my) then return false end

    -- Check sliders
    for i, field in ipairs(Config.fields) do
        local sx, sy, sw, sh = getSliderRect(i)
        if mx >= sx - 6 and mx <= sx + sw + 6 and my >= sy - 10 and my <= sy + sh + 8 then
            Tuner.draggingKey = field.key
            setFieldFromMouse(field, sx, sw, mx)
            return true
        end
    end

    -- Check buttons
    local btns = getButtonRects()
    local r = btns.reset
    if mx >= r.x and mx <= r.x + r.w and my >= r.y and my <= r.y + r.h then
        Config.reset()
        if notify then notify("Reset drone handling to defaults") end
        return true
    end
    local s = btns.save
    if mx >= s.x and mx <= s.x + s.w and my >= s.y and my <= s.y + s.h then
        local ok, msg = Config.save()
        if notify then notify(ok and msg or ("Save failed: " .. msg)) end
        return true
    end

    return true
end

function Tuner.mousemoved(mx, my)
    if not Tuner.open or not Tuner.draggingKey then return false end
    for i, field in ipairs(Config.fields) do
        if field.key == Tuner.draggingKey then
            local sx, _, sw = getSliderRect(i)
            setFieldFromMouse(field, sx, sw, mx)
            return true
        end
    end
    return false
end

function Tuner.mousereleased(button)
    if button == 1 and Tuner.draggingKey then
        Tuner.draggingKey = nil
        return true
    end
    return false
end

function Tuner.draw(smallFont, uiFont)
    if not Tuner.open then return end

    local px, py, pw, ph = Tuner.getRect()

    -- Panel background
    love.graphics.setColor(0.07, 0.09, 0.14, 0.92)
    love.graphics.rectangle("fill", px, py, pw, ph, 10, 10)
    love.graphics.setColor(0.32, 0.42, 0.58, 0.8)
    love.graphics.setLineWidth(1.5)
    love.graphics.rectangle("line", px, py, pw, ph, 10, 10)

    -- Header
    love.graphics.setFont(uiFont)
    love.graphics.setColor(0.92, 0.96, 1.0)
    love.graphics.print("Drone Handling Tuner", px + 14, py + 12)
    love.graphics.setFont(smallFont)
    love.graphics.setColor(0.55, 0.65, 0.78)
    love.graphics.printf("[T] Close", px, py + 15, pw - 14, "right")

    -- Sliders
    for i, field in ipairs(Config.fields) do
        local sx, sy, sw, sh = getSliderRect(i)
        local val = Config.values[field.key]
        local t = clamp((val - field.min) / (field.max - field.min), 0, 1)

        -- Label & formatted value
        love.graphics.setColor(0.82, 0.88, 0.95)
        love.graphics.print(field.label, sx, sy - 15)

        local valStr
        if field.integer then
            valStr = string.format("%d", math.floor(val + 0.5))
        elseif field.step < 0.1 then
            valStr = string.format("%.2f", val)
        elseif field.step < 1 then
            valStr = string.format("%.1f", val)
        else
            valStr = string.format("%.0f", val)
        end
        love.graphics.setColor(0.42, 0.86, 1.0)
        love.graphics.printf(valStr, sx, sy - 15, sw, "right")

        -- Track
        love.graphics.setColor(0.16, 0.21, 0.30)
        love.graphics.rectangle("fill", sx, sy + 2, sw, 6, 3, 3)

        -- Fill
        love.graphics.setColor(0.30, 0.76, 0.96)
        love.graphics.rectangle("fill", sx, sy + 2, sw * t, 6, 3, 3)

        -- Thumb
        local thumbX = sx + sw * t
        local active = (Tuner.draggingKey == field.key)
        love.graphics.setColor(active and 1.0 or 0.92, active and 0.96 or 0.96, 1.0)
        love.graphics.circle("fill", thumbX, sy + 5, active and 6.5 or 5.5)
    end

    -- Buttons
    local btns = getButtonRects()
    local mx, my = love.mouse.getPosition()

    local function drawBtn(r, text, bg, hoverBg)
        local hover = mx >= r.x and mx <= r.x + r.w and my >= r.y and my <= r.y + r.h
        local c = hover and hoverBg or bg
        love.graphics.setColor(c[1], c[2], c[3], 1)
        love.graphics.rectangle("fill", r.x, r.y, r.w, r.h, 6, 6)
        love.graphics.setColor(0.95, 0.98, 1.0)
        love.graphics.printf(text, r.x, r.y + 8, r.w, "center")
    end

    drawBtn(btns.reset, "Reset Defaults", { 0.22, 0.26, 0.35 }, { 0.30, 0.35, 0.46 })
    drawBtn(btns.save,  "Save Tuning",    { 0.16, 0.52, 0.72 }, { 0.22, 0.64, 0.86 })

    love.graphics.setLineWidth(1)
end

return Tuner
