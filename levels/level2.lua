-- Level 2: The Divide
return {
    name = "The Divide",
    world = { width = 1400, height = 800 },
    spawn = { x = 180, y = 590 },
    platforms = {
        { id = "A", x = 80,  y = 640, w = 200, h = 28, pad = true },
        { id = "B", x = 160, y = 260, w = 180, h = 28, pad = true },
        { id = "C", x = 1040, y = 260, w = 200, h = 28, pad = true },
        { id = "D", x = 1060, y = 620, w = 220, h = 28, pad = true },
        -- Central dividing wall with a gap above and below
        { id = "W1", x = 660, y = 180, w = 48, h = 380, pad = false },
        { id = "W2", x = 520, y = 680, w = 320, h = 32, pad = false },
    },
    passengers = {
        { from = "A", to = "C" },
        { from = "B", to = "D" },
        { from = "C", to = "A" },
        { from = "D", to = "B" },
    },
    lights = {
        { x = 250,  y = 60,  radius = 680, angle = 1.620, spread = 1.05, intensity = 1.05, color = { 1.00, 0.90, 0.72 } },
        { x = 1140, y = 60,  radius = 680, angle = 1.520, spread = 1.05, intensity = 1.05, color = { 0.78, 0.92, 1.00 } },
        { x = 440,  y = 320, radius = 560, angle = 0.280, spread = 1.00, intensity = 0.95, color = { 1.00, 0.78, 0.55 } },
        { x = 920,  y = 340, radius = 560, angle = 2.860, spread = 1.00, intensity = 0.95, color = { 0.72, 0.95, 0.85 } },
    },
}
