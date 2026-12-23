-- Drone handling configuration.
-- You can edit these values directly here, or tweak them live in-game
-- by pressing [T] and clicking "Save to config.lua".

local Config = {}

Config.defaults = {
    gravity           = 340,   -- Downward acceleration (px/s^2)
    thrust            = 720,   -- Main upward thruster acceleration (px/s^2)
    sideThrust        = 520,   -- Horizontal thruster acceleration (px/s^2)
    dragX             = 1.4,   -- Horizontal air resistance (1/s)
    dragY             = 0.35,  -- Vertical air resistance (1/s)
    maxSpeedX         = 420,   -- Maximum horizontal speed (px/s)
    maxSpeedY         = 520,   -- Maximum vertical speed (px/s)
    hoverAssist       = 0.0,   -- Extra vertical damping when not thrusting (0..5)
    maxTilt           = 0.32,  -- Max visual/thrust bank angle in radians (~18 deg)
    tiltSpeed         = 8.0,   -- How quickly the drone banks into turns
    safeLandingSpeedY = 145,   -- Max vertical speed for a safe landing (px/s)
    safeLandingSpeedX = 110,   -- Max horizontal speed for a safe landing (px/s)
    crashSpeed        = 260,   -- Wall/ceiling impact speed that destroys the drone
    passengerWeight   = 0.14,  -- Extra gravity & reduced thrust fraction per passenger
    maxPassengers     = 2,     -- Max passengers carried at once
    ambientLight      = 0.18,  -- Global ambient light level (0 = pitch black, 1 = full bright)
    crtStrength       = 0.75,  -- CRT shader intensity (0 = off, 1 = full retro CRT)
}

-- Slider metadata for the in-game Tuning Panel ([T])
Config.fields = {
    { key = "gravity",           label = "Gravity",             min = 50,   max = 900,  step = 10   },
    { key = "thrust",            label = "Upward Thrust",       min = 150,  max = 1600, step = 10   },
    { key = "sideThrust",        label = "Side Thrust",         min = 100,  max = 1200, step = 10   },
    { key = "dragX",             label = "Horizontal Drag",     min = 0.0,  max = 6.0,  step = 0.1  },
    { key = "dragY",             label = "Vertical Drag",       min = 0.0,  max = 3.0,  step = 0.05 },
    { key = "maxSpeedX",         label = "Max Speed X",         min = 100,  max = 900,  step = 10   },
    { key = "maxSpeedY",         label = "Max Speed Y",         min = 150,  max = 1000, step = 10   },
    { key = "hoverAssist",       label = "Hover Assist",        min = 0.0,  max = 5.0,  step = 0.1  },
    { key = "maxTilt",           label = "Max Bank Tilt (rad)", min = 0.0,  max = 0.7,  step = 0.02 },
    { key = "tiltSpeed",         label = "Tilt Response",       min = 1.0,  max = 20.0, step = 0.5  },
    { key = "safeLandingSpeedY", label = "Safe Land Speed Y",   min = 40,   max = 350,  step = 5    },
    { key = "safeLandingSpeedX", label = "Safe Land Speed X",   min = 30,   max = 300,  step = 5    },
    { key = "crashSpeed",        label = "Wall Crash Speed",    min = 80,   max = 600,  step = 10   },
    { key = "passengerWeight",   label = "Passenger Weight",    min = 0.0,  max = 0.4,  step = 0.02 },
    { key = "maxPassengers",     label = "Max Passengers",      min = 1,    max = 4,    step = 1, integer = true },
    { key = "ambientLight",      label = "Ambient Light",       min = 0.0,  max = 1.0,  step = 0.02 },
    { key = "crtStrength",       label = "CRT Shader",          min = 0.0,  max = 1.0,  step = 0.05 },
}

-- Active live values (initialized from defaults; may be overridden by config_values.lua)
Config.values = {}

function Config.reset()
    for k, v in pairs(Config.defaults) do
        Config.values[k] = v
    end
end

function Config.load()
    Config.reset()
    -- Load saved overrides if present
    local chunk = love.filesystem.load("drone_tuning.lua")
    if chunk then
        local ok, data = pcall(chunk)
        if ok and type(data) == "table" then
            for k, v in pairs(data) do
                if Config.defaults[k] ~= nil and type(v) == "number" then
                    Config.values[k] = v
                end
            end
        end
    end
end

function Config.serialize()
    local lines = {
        "-- Saved drone handling values (auto-loaded on startup).",
        "-- Edit here or tune live in-game with [T].",
        "return {",
    }
    for _, f in ipairs(Config.fields) do
        local v = Config.values[f.key]
        if f.integer then
            table.insert(lines, string.format("    %-18s = %d,", f.key, math.floor(v + 0.5)))
        else
            table.insert(lines, string.format("    %-18s = %.3f,", f.key, v))
        end
    end
    table.insert(lines, "}")
    return table.concat(lines, "\n") .. "\n"
end

function Config.save()
    local content = Config.serialize()
    local source = love.filesystem.getSource()
    local path = source .. "/drone_tuning.lua"
    local file, err = io.open(path, "w")
    if file then
        file:write(content)
        file:close()
        return true, "Saved to drone_tuning.lua"
    end
    -- Fallback to Love's save directory (e.g. if packaged as .love)
    local ok, writeErr = love.filesystem.write("drone_tuning.lua", content)
    if ok then
        return true, "Saved to save dir (drone_tuning.lua)"
    end
    return false, tostring(err or writeErr)
end

Config.reset()
return Config
