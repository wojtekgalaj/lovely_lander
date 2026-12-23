-- Level 3: Sky Dock
return {
    name = "Sky Dock",
    world = { width = 1600, height = 900 },
    spawn = { x = 200, y = 710 },
    platforms = {
        { id = "A", x = 100,  y = 760, w = 200, h = 28, pad = true },
        { id = "B", x = 560,  y = 580, w = 180, h = 28, pad = true },
        { id = "C", x = 1260, y = 720, w = 200, h = 28, pad = true },
        { id = "D", x = 700,  y = 240, w = 200, h = 28, pad = true },
        { id = "E", x = 140,  y = 320, w = 180, h = 28, pad = true },
        -- Overhangs & pillars
        { id = "W1", x = 420,  y = 400, w = 420, h = 28, pad = false },
        { id = "W2", x = 1020, y = 360, w = 44,  h = 320, pad = false },
        { id = "W3", x = 1020, y = 360, w = 300, h = 28, pad = false },
    },
    passengers = {
        { from = "A", to = "D" },
        { from = "E", to = "C" },
        { from = "B", to = "E" },
        { from = "C", to = "A" },
        { from = "D", to = "B" },
    },
    lights = {
        { x = 230,  y = 90,  radius = 740, angle = 1.571, spread = 1.00, intensity = 1.05, color = { 1.00, 0.90, 0.74 } },
        { x = 800,  y = 60,  radius = 720, angle = 1.571, spread = 1.25, intensity = 1.15, color = { 0.76, 0.90, 1.00 } },
        { x = 1360, y = 110, radius = 720, angle = 1.640, spread = 1.00, intensity = 1.05, color = { 1.00, 0.84, 0.65 } },
        { x = 640,  y = 460, radius = 440, angle = 1.571, spread = 1.20, intensity = 0.90, color = { 0.75, 0.98, 0.82 } },
    },
}
