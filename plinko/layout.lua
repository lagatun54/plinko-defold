local config = require("plinko.config")

-- Физика и отрисовка используют одну и ту же геометрию поля.
local count = config.SLOT_COUNT
local half_span = config.BOARD_HALF_WIDTH - 12
local step = half_span * 2 / (count - 1)
local width = math.min(24, step - 3)
local radius = math.min(config.BALL_RADIUS, width * 0.5)

local M = {
    ball_radius = radius,
    slot_width = width,
    slot_y = config.FLOOR_Y + radius + 1,
    pins = {},
}

for row = 1, config.ROWS do
    for column = 0, row - 1 do
        local id = #M.pins + 1
        M.pins[id] = {
            id = id,
            x = (column - (row - 1) * 0.5) * config.COLUMN_STEP,
            y = config.BOARD_TOP - row * config.ROW_STEP,
        }
    end
end

function M.slot_x(slot)
    return (slot - 1 - (count - 1) * 0.5) * step
end

function M.slot_at(x)
    local nearest = math.floor(x / step + count * 0.5) + 1
    return math.max(1, math.min(count, nearest))
end

return M
