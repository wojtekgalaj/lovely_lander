-- Level discovery, loading, color assignment, and Lua serialization.

local Level = {}

Level.PAD_COLORS = {
    { 0.30, 0.78, 0.96 }, -- Cyan
    { 0.98, 0.68, 0.25 }, -- Amber
    { 0.45, 0.88, 0.52 }, -- Mint
    { 0.95, 0.42, 0.58 }, -- Coral
    { 0.72, 0.55, 0.98 }, -- Violet
    { 0.96, 0.88, 0.32 }, -- Yellow
}

function Level.listFiles()
    local files = {}
    local items = love.filesystem.getDirectoryItems("levels")
    for _, name in ipairs(items) do
        if name:match("%.lua$") then
            table.insert(files, name)
        end
    end
    table.sort(files, function(a, b)
        local na = tonumber(a:match("(%d+)"))
        local nb = tonumber(b:match("(%d+)"))
        if na and nb and na ~= nb then
            return na < nb
        end
        return a < b
    end)
    return files
end

function Level.assignPadColors(data)
    local idx = 1
    for _, p in ipairs(data.platforms) do
        if p.pad then
            p.color = Level.PAD_COLORS[((idx - 1) % #Level.PAD_COLORS) + 1]
            idx = idx + 1
        else
            p.color = nil
        end
    end
end

function Level.load(filename)
    local path = "levels/" .. filename
    local chunk, err = love.filesystem.load(path)
    if not chunk then
        error("Failed to load level " .. path .. ": " .. tostring(err))
    end
    local ok, data = pcall(chunk)
    if not ok or type(data) ~= "table" then
        error("Invalid level data in " .. path .. ": " .. tostring(data))
    end

    data.filename = filename
    data.name = data.name or filename:gsub("%.lua$", "")
    data.world = data.world or { width = 1280, height = 720 }
    data.spawn = data.spawn or { x = 200, y = 200 }
    data.platforms = data.platforms or {}
    data.passengers = data.passengers or {}
    data.lights = data.lights or {}

    Level.assignPadColors(data)
    return data
end

function Level.getPads(data)
    local pads = {}
    for _, p in ipairs(data.platforms) do
        if p.pad then
            table.insert(pads, p)
        end
    end
    return pads
end

function Level.getPadById(data, id)
    for _, p in ipairs(data.platforms) do
        if p.pad and p.id == id then
            return p
        end
    end
    return nil
end

function Level.nextPadId(data)
    local used = {}
    for _, p in ipairs(data.platforms) do
        if p.id then used[p.id] = true end
    end
    for i = 1, 26 do
        local letter = string.char(64 + i)
        if not used[letter] then
            return letter
        end
    end
    return "P" .. tostring(#data.platforms + 1)
end

function Level.nextWallId(data)
    local used = {}
    for _, p in ipairs(data.platforms) do
        if p.id then used[p.id] = true end
    end
    local i = 1
    while used["W" .. i] do
        i = i + 1
    end
    return "W" .. i
end

function Level.serialize(data)
    local lines = {
        string.format("-- Level: %s", data.name or "Untitled"),
        "return {",
        string.format("    name = %q,", data.name or "Untitled"),
        string.format("    world = { width = %d, height = %d },",
            math.floor(data.world.width + 0.5),
            math.floor(data.world.height + 0.5)),
        string.format("    spawn = { x = %d, y = %d },",
            math.floor(data.spawn.x + 0.5),
            math.floor(data.spawn.y + 0.5)),
        "    platforms = {",
    }

    for _, p in ipairs(data.platforms) do
        table.insert(lines, string.format(
            "        { id = %q, x = %d, y = %d, w = %d, h = %d, pad = %s },",
            p.id or "P",
            math.floor(p.x + 0.5),
            math.floor(p.y + 0.5),
            math.floor(p.w + 0.5),
            math.floor(p.h + 0.5),
            p.pad and "true" or "false"
        ))
    end
    table.insert(lines, "    },")
    table.insert(lines, "    passengers = {")
    for _, pax in ipairs(data.passengers) do
        table.insert(lines, string.format(
            "        { from = %q, to = %q },",
            pax.from, pax.to
        ))
    end
    table.insert(lines, "    },")
    table.insert(lines, "    lights = {")
    for _, l in ipairs(data.lights or {}) do
        local c = l.color or { 1.0, 0.92, 0.78 }
        table.insert(lines, string.format(
            "        { x = %d, y = %d, radius = %d, angle = %.3f, spread = %.3f, intensity = %.2f, color = { %.2f, %.2f, %.2f } },",
            math.floor(l.x + 0.5),
            math.floor(l.y + 0.5),
            math.floor((l.radius or 450) + 0.5),
            l.angle or (math.pi * 0.5),
            l.spread or 1.1,
            l.intensity or 1.0,
            c[1], c[2], c[3]
        ))
    end
    table.insert(lines, "    },")
    table.insert(lines, "}")
    return table.concat(lines, "\n") .. "\n"
end

function Level.save(data)
    local filename = data.filename or "custom.lua"
    local content = Level.serialize(data)
    local source = love.filesystem.getSource()
    local path = source .. "/levels/" .. filename
    local file, err = io.open(path, "w")
    if file then
        file:write(content)
        file:close()
        return true, "Saved levels/" .. filename
    end
    love.filesystem.createDirectory("levels")
    local ok, writeErr = love.filesystem.write("levels/" .. filename, content)
    if ok then
        return true, "Saved to save dir (levels/" .. filename .. ")"
    end
    return false, tostring(err or writeErr)
end

function Level.createBlank(index)
    local filename = string.format("level%d.lua", index)
    local data = {
        filename = filename,
        name = "Custom Level " .. index,
        world = { width = 1280, height = 720 },
        spawn = { x = 220, y = 510 },
        platforms = {
            { id = "A", x = 120, y = 560, w = 200, h = 28, pad = true },
            { id = "B", x = 940, y = 560, w = 200, h = 28, pad = true },
        },
        passengers = {
            { from = "A", to = "B" },
        },
        lights = {
            { x = 220, y = 100, radius = 560, angle = 1.571, spread = 0.95, intensity = 1.0, color = { 1.0, 0.92, 0.78 } },
            { x = 1040, y = 100, radius = 560, angle = 1.571, spread = 0.95, intensity = 1.0, color = { 1.0, 0.92, 0.78 } },
        },
    }
    Level.assignPadColors(data)
    return data
end

return Level
