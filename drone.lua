-- Drone entity: physics, collision, landing/crashing, particles, and rendering.

local Drone = {}
Drone.__index = Drone

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

function Drone.new(x, y)
    local self = setmetatable({}, Drone)
    self.w = 46
    self.h = 24
    self:reset(x, y)
    return self
end

function Drone:reset(x, y)
    self.x = x
    self.y = y
    self.vx = 0
    self.vy = 0
    self.tilt = 0
    self.rotorPhase = 0
    self.thrusting = false
    self.sideInput = 0
    self.landed = false
    self.landedPad = nil
    self.landedTime = 0
    self.crashed = false
    self.crashReason = nil
    self.passengers = {} -- array of Passenger objects currently aboard
    self.particles = {}
    self.shake = 0
end

function Drone:spawnParticle(x, y, vx, vy, life, size, color)
    table.insert(self.particles, {
        x = x, y = y,
        vx = vx, vy = vy,
        life = life,
        maxLife = life,
        size = size,
        color = color,
    })
end

function Drone:explode(reason)
    if self.crashed then return end
    self.crashed = true
    self.crashReason = reason or "Hard impact!"
    self.thrusting = false
    self.shake = 12
    for i = 1, 36 do
        local ang = math.random() * math.pi * 2
        local spd = 60 + math.random() * 240
        local col = (i % 3 == 0) and { 1.0, 0.85, 0.3 }
            or ((i % 3 == 1) and { 1.0, 0.42, 0.22 } or { 0.85, 0.85, 0.9 })
        self:spawnParticle(
            self.x, self.y,
            math.cos(ang) * spd, math.sin(ang) * spd,
            0.45 + math.random() * 0.5,
            3 + math.random() * 5,
            col
        )
    end
end

function Drone:updateParticles(dt)
    for i = #self.particles, 1, -1 do
        local p = self.particles[i]
        p.life = p.life - dt
        if p.life <= 0 then
            table.remove(self.particles, i)
        else
            p.x = p.x + p.vx * dt
            p.y = p.y + p.vy * dt
            p.vx = p.vx * (1 - 1.5 * dt)
            p.vy = p.vy + 120 * dt
        end
    end
end

function Drone:update(dt, cfg, levelData, controlsEnabled)
    self:updateParticles(dt)
    if self.shake > 0 then
        self.shake = math.max(0, self.shake - 28 * dt)
    end

    if self.crashed then
        return
    end

    -- Read input
    local up = false
    local left = false
    local right = false
    if controlsEnabled then
        up    = love.keyboard.isDown("up", "w", "i", "space")
        left  = love.keyboard.isDown("left", "a", "j")
        right = love.keyboard.isDown("right", "d", "l")
    end

    local side = 0
    if left then side = side - 1 end
    if right then side = side + 1 end
    self.thrusting = up
    self.sideInput = side

    -- Weight penalty from passengers
    local loadFactor = 1 + (#self.passengers * cfg.passengerWeight)
    local effGravity = cfg.gravity * loadFactor
    local effThrust  = cfg.thrust / (1 + #self.passengers * cfg.passengerWeight * 0.5)

    -- Tilt animation
    local targetTilt = self.landed and 0 or (side * cfg.maxTilt)
    self.tilt = self.tilt + (targetTilt - self.tilt) * math.min(1, cfg.tiltSpeed * dt)

    -- Rotor spin speed
    local spinRate = self.thrusting and 42 or (self.landed and 10 or 24)
    self.rotorPhase = self.rotorPhase + spinRate * dt

    -- If landed and not thrusting upward, stay settled on the pad
    if self.landed and not up then
        self.vx = self.vx * math.max(0, 1 - 12 * dt)
        if math.abs(self.vx) < 2 then self.vx = 0 end
        self.vy = 0
        self.landedTime = self.landedTime + dt
        return
    end

    if up then
        self.landed = false
        self.landedPad = nil
        self.landedTime = 0
    end

    -- Forces
    local ax = side * cfg.sideThrust
    local ay = effGravity

    if up then
        -- Main thruster pushes slightly in the direction of tilt for natural feel
        ax = ax + math.sin(self.tilt) * effThrust * 0.35
        ay = ay - math.cos(self.tilt) * effThrust
    elseif cfg.hoverAssist > 0 then
        -- Optional hover assist damps vertical velocity when coasting
        ay = ay - self.vy * cfg.hoverAssist
    end

    -- Integrate velocity
    self.vx = self.vx + ax * dt
    self.vy = self.vy + ay * dt

    -- Air drag
    self.vx = self.vx * math.max(0, 1 - cfg.dragX * dt)
    self.vy = self.vy * math.max(0, 1 - cfg.dragY * dt)

    -- Clamp max speeds
    self.vx = clamp(self.vx, -cfg.maxSpeedX, cfg.maxSpeedX)
    self.vy = clamp(self.vy, -cfg.maxSpeedY, cfg.maxSpeedY)

    -- Thruster particles
    if up then
        for _, ox in ipairs({ -16, 16 }) do
            if math.random() < 0.75 then
                local cosT, sinT = math.cos(self.tilt), math.sin(self.tilt)
                local px = self.x + ox * cosT - 10 * sinT
                local py = self.y + ox * sinT + 10 * cosT
                self:spawnParticle(
                    px + (math.random() - 0.5) * 4,
                    py,
                    self.vx * 0.3 - sinT * (140 + math.random() * 60) + (math.random() - 0.5) * 30,
                    self.vy * 0.2 + cosT * (140 + math.random() * 60),
                    0.16 + math.random() * 0.12,
                    2.5 + math.random() * 2.5,
                    { 0.45, 0.85, 1.0 }
                )
            end
        end
    end

    -- Move & collide X
    local hw, hh = self.w * 0.5, self.h * 0.5
    self.x = self.x + self.vx * dt

    -- World horizontal bounds
    local worldW = levelData.world.width
    local worldH = levelData.world.height
    if self.x - hw < 0 then
        self.x = hw
        self.vx = math.abs(self.vx) * 0.3
    elseif self.x + hw > worldW then
        self.x = worldW - hw
        self.vx = -math.abs(self.vx) * 0.3
    end

    for _, p in ipairs(levelData.platforms) do
        if self.x + hw > p.x and self.x - hw < p.x + p.w
           and self.y + hh > p.y and self.y - hh < p.y + p.h then
            local impact = math.abs(self.vx)
            if self.vx > 0 then
                self.x = p.x - hw
            elseif self.vx < 0 then
                self.x = p.x + p.w + hw
            end
            if impact > cfg.crashSpeed then
                self:explode(string.format("Wall impact! (%.0f px/s)", impact))
                return
            end
            self.vx = -self.vx * 0.25
        end
    end

    -- Move & collide Y
    local prevVy = self.vy
    self.y = self.y + self.vy * dt

    -- World ceiling / floor bounds
    if self.y - hh < 0 then
        self.y = hh
        self.vy = math.abs(self.vy) * 0.25
    elseif self.y + hh > worldH then
        self.y = worldH - hh
        if prevVy > cfg.safeLandingSpeedY then
            self:explode(string.format("Hit ground too fast! (%.0f px/s)", prevVy))
            return
        end
        self.vy = 0
        self.landed = true
        self.landedPad = nil
    end

    for _, p in ipairs(levelData.platforms) do
        if self.x + hw > p.x and self.x - hw < p.x + p.w
           and self.y + hh > p.y and self.y - hh < p.y + p.h then
            if prevVy >= 0 then
                -- Landing on top of platform
                self.y = p.y - hh
                local speedY = math.abs(prevVy)
                local speedX = math.abs(self.vx)
                if speedY > cfg.safeLandingSpeedY then
                    self:explode(string.format("Hard landing! Vy %.0f > %.0f", speedY, cfg.safeLandingSpeedY))
                    return
                elseif speedX > cfg.safeLandingSpeedX then
                    self:explode(string.format("Skidded too fast! Vx %.0f > %.0f", speedX, cfg.safeLandingSpeedX))
                    return
                else
                    self.vy = 0
                    self.vx = self.vx * 0.2
                    self.landed = true
                    self.landedPad = p.pad and p or nil
                    self.landedTime = 0
                end
            else
                -- Hit underside of platform
                self.y = p.y + p.h + hh
                local impact = math.abs(prevVy)
                if impact > cfg.crashSpeed then
                    self:explode(string.format("Ceiling impact! (%.0f px/s)", impact))
                    return
                end
                self.vy = -prevVy * 0.25
            end
        end
    end
end

function Drone:isSafeToLand(cfg)
    return math.abs(self.vy) <= cfg.safeLandingSpeedY
       and math.abs(self.vx) <= cfg.safeLandingSpeedX
end

function Drone:draw(cfg)
    -- Particles first (behind drone)
    for _, p in ipairs(self.particles) do
        local alpha = clamp(p.life / p.maxLife, 0, 1)
        love.graphics.setColor(p.color[1], p.color[2], p.color[3], alpha * 0.9)
        love.graphics.circle("fill", p.x, p.y, p.size * (0.4 + 0.6 * alpha))
    end

    if self.crashed then
        return
    end

    love.graphics.push()
    love.graphics.translate(self.x, self.y)
    love.graphics.rotate(self.tilt)

    local safe = self:isSafeToLand(cfg)

    -- Landing skids (green when safe landing speed, red/orange when too fast)
    if self.landed then
        love.graphics.setColor(0.4, 0.95, 0.6, 1)
    elseif safe then
        love.graphics.setColor(0.45, 0.88, 0.58, 0.95)
    else
        love.graphics.setColor(0.98, 0.35, 0.32, 0.95)
    end
    love.graphics.setLineWidth(2.5)
    -- Left & right struts + skid bar
    love.graphics.line(-13, 6, -17, 12)
    love.graphics.line(13, 6, 17, 12)
    love.graphics.line(-22, 12, 22, 12)

    -- Rotor arms
    love.graphics.setColor(0.62, 0.68, 0.78)
    love.graphics.setLineWidth(3)
    love.graphics.line(-25, -4, 25, -4)

    -- Rotor hubs
    love.graphics.setColor(0.85, 0.9, 0.96)
    love.graphics.rectangle("fill", -27, -8, 6, 5, 1, 1)
    love.graphics.rectangle("fill", 21, -8, 6, 5, 1, 1)

    -- Spinning rotor blades
    local bladeW = 11 + math.sin(self.rotorPhase) * 6
    love.graphics.setColor(0.85, 0.95, 1.0, 0.85)
    love.graphics.setLineWidth(2)
    love.graphics.line(-24 - bladeW, -9, -24 + bladeW, -9)
    love.graphics.line(24 - bladeW, -9, 24 + bladeW, -9)

    -- Main chassis
    love.graphics.setColor(0.22, 0.27, 0.36)
    love.graphics.rectangle("fill", -17, -7, 34, 14, 5, 5)
    love.graphics.setColor(0.75, 0.84, 0.95)
    love.graphics.setLineWidth(1.5)
    love.graphics.rectangle("line", -17, -7, 34, 14, 5, 5)

    -- Canopy / cockpit
    love.graphics.setColor(0.35, 0.82, 0.98, 0.9)
    love.graphics.rectangle("fill", -9, -4, 18, 6, 3, 3)

    -- Passenger seat indicator dots on chassis
    local slots = math.max(1, math.floor(cfg.maxPassengers + 0.5))
    local spacing = 8
    local startX = -((slots - 1) * spacing) * 0.5
    for i = 1, slots do
        local px = startX + (i - 1) * spacing
        local pax = self.passengers[i]
        if pax and pax.destColor then
            love.graphics.setColor(pax.destColor[1], pax.destColor[2], pax.destColor[3], 1)
            love.graphics.circle("fill", px, 4, 2.7)
        else
            love.graphics.setColor(0.15, 0.18, 0.24, 1)
            love.graphics.circle("fill", px, 4, 2.2)
        end
    end

    -- Thruster glow
    if self.thrusting then
        love.graphics.setColor(0.45, 0.88, 1.0, 0.75)
        love.graphics.polygon("fill", -20, 6, -12, 6, -16, 15 + math.random() * 5)
        love.graphics.polygon("fill", 12, 6, 20, 6, 16, 15 + math.random() * 5)
    end

    love.graphics.pop()
    love.graphics.setLineWidth(1)
end

return Drone
