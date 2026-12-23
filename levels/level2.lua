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
}
