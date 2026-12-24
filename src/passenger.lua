-- Passenger state machine: waiting -> boarding -> riding -> exiting -> delivered.

local Level = require("src.level")

local Passenger = {}
Passenger.__index = Passenger

function Passenger.createAll(levelData)
    local list = {}
    local padCounts = {}

    for idx, spec in ipairs(levelData.passengers) do
        local fromPad = Level.getPadById(levelData, spec.from)
        local toPad = Level.getPadById(levelData, spec.to)
        if fromPad and toPad then
            padCounts[spec.from] = (padCounts[spec.from] or 0) + 1
            local slot = padCounts[spec.from]
            local offsetX = 28 + (slot - 1) * 26
            if offsetX > fromPad.w - 20 then
                offsetX = fromPad.w * 0.5 + ((slot % 3) - 1) * 18
            end

            local p = setmetatable({
                id = idx,
                fromId = spec.from,
                toId = spec.to,
                fromPad = fromPad,
                toPad = toPad,
                destColor = toPad.color or { 1, 1, 1 },
                x = fromPad.x + offsetX,
                y = fromPad.y,
                state = "waiting", -- waiting | boarding | riding | exiting | delivered
                walkSpeed = 75,
                wavePhase = math.random() * math.pi * 2,
                exitTargetX = 0,
                fade = 1,
            }, Passenger)
            table.insert(list, p)
        end
    end

    return list
end

function Passenger:update(dt, drone, cfg)
    self.wavePhase = self.wavePhase + 5.5 * dt

    if self.state == "waiting" then
        -- If drone is safely landed on our pad and has room, start boarding
        if drone.landed and drone.landedPad == self.fromPad and drone.landedTime >= 0.25 then
            local cap = math.max(1, math.floor(cfg.maxPassengers + 0.5))
            if #drone.passengers < cap then
                -- Reserve seat immediately so multiple passengers don't overfill
                self.state = "boarding"
                table.insert(drone.passengers, self)
            end
        end

    elseif self.state == "boarding" then
        -- If drone takes off early, cancel boarding and return to waiting
        if not drone.landed or drone.landedPad ~= self.fromPad then
            self.state = "waiting"
            for i, pax in ipairs(drone.passengers) do
                if pax == self then
                    table.remove(drone.passengers, i)
                    break
                end
            end
            return
        end

        local dx = drone.x - self.x
        if math.abs(dx) <= 6 then
            self.x = drone.x
            self.state = "riding"
        else
            local dir = dx > 0 and 1 or -1
            self.x = self.x + dir * self.walkSpeed * dt
        end

    elseif self.state == "riding" then
        self.x = drone.x
        self.y = drone.y
        -- If drone lands on destination pad, disembark!
        if drone.landed and drone.landedPad == self.toPad and drone.landedTime >= 0.25 then
            self.state = "exiting"
            self.x = drone.x
            self.y = self.toPad.y
            -- Walk toward the further edge of the pad
            local leftDist = drone.x - (self.toPad.x + 24)
            local rightDist = (self.toPad.x + self.toPad.w - 24) - drone.x
            if rightDist >= leftDist then
                self.exitTargetX = self.toPad.x + self.toPad.w - 22
            else
                self.exitTargetX = self.toPad.x + 22
            end
            for i, pax in ipairs(drone.passengers) do
                if pax == self then
                    table.remove(drone.passengers, i)
                    break
                end
            end
            -- Celebration particles
            for i = 1, 14 do
                local ang = -math.pi * math.random()
                local spd = 40 + math.random() * 110
                drone:spawnParticle(
                    self.x, self.y - 12,
                    math.cos(ang) * spd, math.sin(ang) * spd - 30,
                    0.5 + math.random() * 0.4,
                    3.2,
                    self.destColor
                )
            end
        end

    elseif self.state == "exiting" then
        local dx = self.exitTargetX - self.x
        if math.abs(dx) <= 5 then
            self.fade = self.fade - 1.4 * dt
            if self.fade <= 0 then
                self.fade = 0
                self.state = "delivered"
            end
        else
            local dir = dx > 0 and 1 or -1
            self.x = self.x + dir * self.walkSpeed * dt
        end
    end
end

function Passenger:draw()
    if self.state == "riding" or self.state == "delivered" then
        return
    end

    local alpha = self.fade
    local x, y = self.x, self.y

    -- Body (little stylized person standing on pad)
    local c = self.destColor
    love.graphics.setColor(c[1], c[2], c[3], alpha)
    -- Torso
    love.graphics.rectangle("fill", x - 4, y - 15, 8, 9, 2, 2)
    -- Head
    love.graphics.setColor(0.96, 0.94, 0.9, alpha)
    love.graphics.circle("fill", x, y - 19, 3.8)

    -- Legs
    love.graphics.setColor(0.85, 0.88, 0.94, alpha)
    love.graphics.setLineWidth(2)
    local stride = (self.state == "boarding" or self.state == "exiting")
        and math.sin(self.wavePhase * 2.2) * 3 or 0
    love.graphics.line(x - 2, y - 6, x - 2 - stride, y)
    love.graphics.line(x + 2, y - 6, x + 2 + stride, y)

    -- Waving arm when waiting
    if self.state == "waiting" then
        local wave = math.sin(self.wavePhase) * 4
        love.graphics.line(x + 4, y - 13, x + 8, y - 18 + wave)
    end

    love.graphics.setLineWidth(1)
end

-- Well-lit comic-book speech bubble (drawn after lighting pass so it pops in the dark)
function Passenger:drawBubble(bubbleFont)
    if self.state ~= "waiting" then
        return
    end

    local alpha = self.fade
    local c = self.destColor
    local bob = math.sin(self.wavePhase * 0.85) * 1.8
    local cx = self.x
    local cy = self.y - 43 + bob
    local bw, bh = 30, 24
    local bx, by = cx - bw * 0.5, cy - bh * 0.5

    -- Soft warm outer halo so the bubble reads as well-lit even in deep shadow
    love.graphics.setBlendMode("add")
    love.graphics.setColor(1.0, 0.98, 0.90, 0.16 * alpha)
    love.graphics.ellipse("fill", cx, cy, bw * 0.82, bh * 0.82)
    love.graphics.setBlendMode("alpha")

    -- Comic drop shadow
    love.graphics.setColor(0.03, 0.04, 0.07, 0.55 * alpha)
    love.graphics.rectangle("fill", bx + 2, by + 2, bw, bh, 9, 9)

    -- Speech bubble fill (crisp comic paper cream-white)
    love.graphics.setColor(0.99, 0.98, 0.93, 0.98 * alpha)
    love.graphics.rectangle("fill", bx, by, bw, bh, 9, 9)

    -- Comic tail pointing down toward the passenger
    local tailX1, tailY1 = cx - 4, by + bh - 1
    local tailX2, tailY2 = cx + 4, by + bh - 1
    local tipX, tipY = cx - 1, by + bh + 8
    love.graphics.polygon("fill", tailX1, tailY1, tailX2, tailY2, tipX, tipY)

    -- Bold comic ink outline
    love.graphics.setColor(0.08, 0.10, 0.14, 0.98 * alpha)
    love.graphics.setLineWidth(2.2)
    love.graphics.rectangle("line", bx, by, bw, bh, 9, 9)

    -- Tail outline (and paint over top seam with bubble fill)
    love.graphics.line(tailX1, tailY1 + 1, tipX, tipY, tailX2, tailY2 + 1)
    love.graphics.setColor(0.99, 0.98, 0.93, 0.98 * alpha)
    love.graphics.setLineWidth(2.5)
    love.graphics.line(tailX1 + 1, tailY1, tailX2 - 1, tailY2)

    -- Subtle colored accent inner ring matching the destination pad
    love.graphics.setColor(c[1], c[2], c[3], 0.85 * alpha)
    love.graphics.setLineWidth(1.5)
    love.graphics.rectangle("line", bx + 2.5, by + 2.5, bw - 5, bh - 5, 7, 7)

    -- Bold destination platform letter
    love.graphics.setFont(bubbleFont)
    local fh = bubbleFont:getHeight()
    local textY = cy - fh * 0.5
    -- Slight comic ink shadow behind letter for maximum legibility
    love.graphics.setColor(0.08, 0.10, 0.14, 0.95 * alpha)
    love.graphics.printf(self.toId, bx + 1, textY + 1, bw, "center")
    love.graphics.setColor(c[1] * 0.65, c[2] * 0.65, c[3] * 0.65, alpha)
    love.graphics.printf(self.toId, bx, textY, bw, "center")

    love.graphics.setLineWidth(1)
end

return Passenger
