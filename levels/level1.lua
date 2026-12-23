-- Level 1: Training Bay
-- Platforms with pad = true are landing pads where passengers wait and disembark.
-- Platforms with pad = false (or omitted) are solid obstacles / walls.
return {
    name = "Training Bay",
    world = { width = 1280, height = 720 },
    spawn = { x = 220, y = 510 },
    platforms = {
        { id = "A", x = 120, y = 560, w = 220, h = 28, pad = true },
        { id = "B", x = 530, y = 390, w = 220, h = 28, pad = true },
        { id = "C", x = 940, y = 520, w = 220, h = 28, pad = true },
    },
    passengers = {
        { from = "A", to = "B" },
        { from = "B", to = "C" },
        { from = "C", to = "A" },
    },
    lights = {
        { x = 230,  y = 90,  radius = 620, angle = 1.571, spread = 0.90, intensity = 1.05, color = { 1.00, 0.92, 0.76 } },
        { x = 640,  y = 60,  radius = 640, angle = 1.571, spread = 1.15, intensity = 1.10, color = { 0.80, 0.92, 1.00 } },
        { x = 1050, y = 90,  radius = 620, angle = 1.571, spread = 0.90, intensity = 1.05, color = { 1.00, 0.88, 0.72 } },
    },
}
