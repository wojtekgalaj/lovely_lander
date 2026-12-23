-- 2D Raycasted Cone Lighting with Platform Occlusion.
-- Renders all lights onto an offscreen lightCanvas (initialized to ambientLight),
-- then multiplies it over the world scene.

local Lighting = {
    canvas = nil,
    shader = nil,
}

local LIGHT_SHADER_CODE = [[
extern vec2 lightPos;        // Light position in lightCanvas pixel coordinates
extern float lightRadius;    // Reach of light in pixels
extern vec2 lightDir;        // Normalized cone direction (cos(angle), sin(angle))
extern float cosHalfSpread;  // cos(spread * 0.5)
extern float isOmni;         // 1.0 for 360-deg point light, 0.0 for cone
extern vec3 lightColor;
extern float lightIntensity;

vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen_coords)
{
    vec2 delta = screen_coords - lightPos;
    float dist = length(delta);
    float d = dist / max(lightRadius, 1.0);
    if (d >= 1.0) {
        return vec4(0.0);
    }

    // Smooth radial falloff
    float radial = clamp(1.0 - d, 0.0, 1.0);
    radial = radial * radial * (3.0 - 2.0 * radial); // smoothstep-like curve
    radial = pow(radial, 1.25);

    // Soft angular feather at the cone edges
    float angular = 1.0;
    if (isOmni < 0.5 && dist > 1.0) {
        float cosA = dot(delta / dist, lightDir);
        float feather = 0.06;
        angular = smoothstep(cosHalfSpread - 0.01, cosHalfSpread + feather, cosA);
    }

    float atten = radial * angular * lightIntensity;
    return vec4(lightColor * atten, 1.0);
}
]]

function Lighting.init()
    Lighting.shader = love.graphics.newShader(LIGHT_SHADER_CODE)
    Lighting.resize(love.graphics.getDimensions())
end

function Lighting.resize(w, h)
    w = math.max(1, math.floor(w))
    h = math.max(1, math.floor(h))
    if Lighting.canvas then
        Lighting.canvas:release()
    end
    Lighting.canvas = love.graphics.newCanvas(w, h)
end

-- Ray-segment intersection:
-- Ray origin (ox, oy), unit dir (dx, dy), max dist maxT
-- Segment (x1, y1) -> (x2, y2)
-- Returns distance t if hit within [0, maxT], else nil
local function intersectRaySegment(ox, oy, dx, dy, x1, y1, x2, y2, maxT)
    local sx = x2 - x1
    local sy = y2 - y1
    local denom = dx * sy - dy * sx
    if math.abs(denom) < 1e-8 then
        return nil
    end
    local qpx = x1 - ox
    local qpy = y1 - oy
    local t = (qpx * sy - qpy * sx) / denom
    if t < 0 or t > maxT then
        return nil
    end
    local u = (qpx * dy - qpy * dx) / denom
    if u < 0 or u > 1 then
        return nil
    end
    return t
end

-- Normalize angle difference into [-pi, pi]
local function wrapAngle(a)
    while a > math.pi do a = a - math.pi * 2 end
    while a < -math.pi do a = a + math.pi * 2 end
    return a
end

-- Compute visibility polygon (world coordinates) for one cone/omni light occluded by platforms
local function buildVisibilityPolygon(light, platforms)
    local ox, oy = light.x, light.y
    local radius = light.radius or 400
    local baseAngle = light.angle or (math.pi * 0.5)
    local spread = light.spread or 1.1
    local isOmni = spread >= (math.pi * 1.99)
    local halfSpread = isOmni and math.pi or (spread * 0.5)

    -- Collect occluding segments from platforms within light bounding radius
    local segs = {}
    local relAngles = {}

    -- Sample arc angles so the outer cone boundary is a smooth round curve
    local arcSteps = isOmni and 64 or math.max(18, math.floor(spread * 28))
    for i = 0, arcSteps do
        local rel = -halfSpread + (i / arcSteps) * (halfSpread * 2)
        table.insert(relAngles, rel)
    end

    local rPad = radius + 4
    for _, p in ipairs(platforms) do
        -- Quick AABB-circle reject
        local cx = math.max(p.x, math.min(ox, p.x + p.w))
        local cy = math.max(p.y, math.min(oy, p.y + p.h))
        local ddx, ddy = cx - ox, cy - oy
        if (ddx * ddx + ddy * ddy) <= rPad * rPad then
            local x1, y1 = p.x, p.y
            local x2, y2 = p.x + p.w, p.y + p.h

            -- Add the 4 edges of the platform
            table.insert(segs, { x1, y1, x2, y1 })
            table.insert(segs, { x2, y1, x2, y2 })
            table.insert(segs, { x2, y2, x1, y2 })
            table.insert(segs, { x1, y2, x1, y1 })

            -- Cast exact rays toward each corner (plus tiny +/- epsilon to graze past)
            local corners = {
                { x1, y1 }, { x2, y1 }, { x2, y2 }, { x1, y2 },
            }
            for _, c in ipairs(corners) do
                local ang = math.atan2(c[2] - oy, c[1] - ox)
                local rel = wrapAngle(ang - baseAngle)
                if rel >= -halfSpread and rel <= halfSpread then
                    table.insert(relAngles, rel)
                    if rel - 0.0004 >= -halfSpread then
                        table.insert(relAngles, rel - 0.0004)
                    end
                    if rel + 0.0004 <= halfSpread then
                        table.insert(relAngles, rel + 0.0004)
                    end
                end
            end
        end
    end

    table.sort(relAngles)

    -- Deduplicate very close angles and cast rays
    local verts = { { ox, oy } } -- triangle fan center
    local lastRel = -999
    for _, rel in ipairs(relAngles) do
        if rel - lastRel > 1e-5 then
            lastRel = rel
            local worldAng = baseAngle + rel
            local dx = math.cos(worldAng)
            local dy = math.sin(worldAng)
            local bestT = radius
            for _, s in ipairs(segs) do
                local t = intersectRaySegment(ox, oy, dx, dy, s[1], s[2], s[3], s[4], bestT)
                if t and t < bestT then
                    bestT = t
                end
            end
            table.insert(verts, { ox + dx * bestT, oy + dy * bestT })
        end
    end

    -- Close the fan for 360-degree omni lights
    if isOmni and #verts >= 2 then
        table.insert(verts, { verts[2][1], verts[2][2] })
    end

    return verts, isOmni, halfSpread
end

local function drawSingleLight(light, platforms, camX, camY)
    local verts, isOmni, halfSpread = buildVisibilityPolygon(light, platforms)
    if #verts < 3 then return end

    local mesh = love.graphics.newMesh(verts, "fan", "stream")
    local baseAngle = light.angle or (math.pi * 0.5)
    local col = light.color or { 1.0, 0.92, 0.78 }

    Lighting.shader:send("lightPos", { light.x - camX, light.y - camY })
    Lighting.shader:send("lightRadius", light.radius or 400)
    Lighting.shader:send("lightDir", { math.cos(baseAngle), math.sin(baseAngle) })
    Lighting.shader:send("cosHalfSpread", math.cos(halfSpread))
    Lighting.shader:send("isOmni", isOmni and 1.0 or 0.0)
    Lighting.shader:send("lightColor", { col[1], col[2], col[3] })
    Lighting.shader:send("lightIntensity", light.intensity or 1.0)

    love.graphics.draw(mesh)
    mesh:release()
end

-- Build the lightmap onto Lighting.canvas (call while previous canvas is saved/restored)
function Lighting.renderLightmap(levelData, drone, camX, camY, ambientLight)
    local prevCanvas = love.graphics.getCanvas()
    local amb = math.max(0, math.min(1, ambientLight or 0.18))

    love.graphics.setCanvas(Lighting.canvas)
    love.graphics.clear(amb, amb, amb, 1.0)

    love.graphics.push()
    love.graphics.translate(-camX, -camY)
    love.graphics.setBlendMode("add")
    love.graphics.setShader(Lighting.shader)
    love.graphics.setColor(1, 1, 1, 1)

    -- Map light sources
    if levelData.lights then
        for _, light in ipairs(levelData.lights) do
            drawSingleLight(light, levelData.platforms, camX, camY)
        end
    end

    -- Subtle drone headlamp / cockpit glow so the drone stays readable in deep shadow
    if drone and not drone.crashed then
        drawSingleLight({
            x = drone.x,
            y = drone.y + 6,
            radius = 165,
            angle = math.pi * 0.5 + drone.tilt * 0.6,
            spread = 1.6,
            color = { 0.55, 0.85, 1.0 },
            intensity = 0.55,
        }, levelData.platforms, camX, camY)
    end

    love.graphics.setShader()
    love.graphics.setBlendMode("alpha")
    love.graphics.pop()

    love.graphics.setCanvas(prevCanvas)
end

-- Composite the lightmap over the currently bound canvas
function Lighting.apply()
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.setBlendMode("multiply", "premultiplied")
    love.graphics.draw(Lighting.canvas, 0, 0)
    love.graphics.setBlendMode("alpha")
end

-- Draw visible lamp fixtures in world space (drawn after lighting so bulbs glow brightly!)
function Lighting.drawFixtures(levelData)
    if not levelData.lights then return end
    for _, light in ipairs(levelData.lights) do
        local col = light.color or { 1.0, 0.92, 0.78 }
        local ang = light.angle or (math.pi * 0.5)

        love.graphics.push()
        love.graphics.translate(light.x, light.y)
        love.graphics.rotate(ang)

        -- Lamp housing (points along +X in local rotated space)
        love.graphics.setColor(0.22, 0.26, 0.34, 1)
        love.graphics.polygon("fill", -8, -7, 4, -10, 4, 10, -8, 7)
        love.graphics.setColor(0.55, 0.62, 0.74, 0.9)
        love.graphics.setLineWidth(1.2)
        love.graphics.polygon("line", -8, -7, 4, -10, 4, 10, -8, 7)

        -- Glowing emitter lens
        love.graphics.setColor(col[1], col[2], col[3], 0.35)
        love.graphics.circle("fill", 4, 0, 10)
        love.graphics.setColor(col[1], col[2], col[3], 0.95)
        love.graphics.ellipse("fill", 4, 0, 3.5, 7)

        love.graphics.pop()
    end
    love.graphics.setLineWidth(1)
end

return Lighting
