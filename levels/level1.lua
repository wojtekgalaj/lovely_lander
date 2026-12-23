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
}
