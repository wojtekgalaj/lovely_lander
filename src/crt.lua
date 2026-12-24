-- Whole-screen CRT post-processing shader (curvature, scanlines, subtle chromatic aberration, vignette).

local CRT = {
    canvas = nil,
    shader = nil,
}

local SHADER_CODE = [[
extern vec2 screenSize;
extern float time;
extern float strength; // 0.0 = off, 1.0 = full CRT

vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen_coords)
{
    if (strength <= 0.001) {
        return Texel(tex, uv) * color;
    }

    // Center UV to [-1, 1]
    vec2 centered = uv * 2.0 - 1.0;

    // Barrel distortion (CRT glass curvature)
    float r2 = dot(centered, centered);
    float curve = 0.075 * strength;
    vec2 warped = centered * (1.0 + curve * r2);
    vec2 wuv = warped * 0.5 + 0.5;

    // Black bezel outside curved screen bounds
    if (wuv.x < 0.0 || wuv.x > 1.0 || wuv.y < 0.0 || wuv.y > 1.0) {
        return vec4(0.01, 0.012, 0.018, 1.0);
    }

    // Subtle chromatic aberration (stronger near edges)
    float ca = (0.0012 + 0.0018 * r2) * strength;
    float r = Texel(tex, wuv + vec2(ca, 0.0)).r;
    float g = Texel(tex, wuv).g;
    float b = Texel(tex, wuv - vec2(ca, 0.0)).b;
    vec3 col = vec3(r, g, b);

    // Horizontal scanlines
    float scanY = wuv.y * screenSize.y * 3.14159265;
    float scanline = 1.0 - (0.16 * strength) * (0.5 - 0.5 * cos(scanY * 2.0));
    col *= scanline;

    // Very faint aperture grille / vertical subpixel shimmer
    float grille = 1.0 - (0.04 * strength) * (0.5 - 0.5 * cos(wuv.x * screenSize.x * 3.14159265));
    col *= grille;

    // Subtle CRT phosphor lift to compensate for scanline darkening
    col *= (1.0 + 0.14 * strength);

    // Soft vignette around glass corners
    float vig = 1.0 - (0.28 * strength) * clamp(r2 * 0.55, 0.0, 1.0);
    col *= vig;

    // Subtle rolling refresh band (very gentle)
    float band = sin(wuv.y * 10.0 - time * 1.4) * 0.012 * strength;
    col += vec3(band);

    return vec4(max(col, 0.0), 1.0) * color;
}
]]

function CRT.init()
    CRT.shader = love.graphics.newShader(SHADER_CODE)
    CRT.resize(love.graphics.getDimensions())
end

function CRT.resize(w, h)
    w = math.max(1, math.floor(w))
    h = math.max(1, math.floor(h))
    if CRT.canvas then
        CRT.canvas:release()
    end
    CRT.canvas = love.graphics.newCanvas(w, h)
end

function CRT.beginScene()
    love.graphics.setCanvas(CRT.canvas)
    love.graphics.clear(0.06, 0.08, 0.13, 1.0)
end

function CRT.endScene(time, strength)
    love.graphics.setCanvas()
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.setBlendMode("alpha")

    if CRT.shader and strength and strength > 0.001 then
        local w, h = CRT.canvas:getDimensions()
        CRT.shader:send("screenSize", { w, h })
        CRT.shader:send("time", time or 0)
        CRT.shader:send("strength", strength)
        love.graphics.setShader(CRT.shader)
        love.graphics.draw(CRT.canvas, 0, 0)
        love.graphics.setShader()
    else
        love.graphics.draw(CRT.canvas, 0, 0)
    end
end

return CRT
