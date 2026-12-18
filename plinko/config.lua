-- Значения игрового баланса задаются в [plinko] в game.project.
local function integer(key, min, max)
    local value = tonumber(sys.get_config_string("plinko." .. key))
    assert(value and value % 1 == 0 and value >= min and (not max or value <= max),
        "Invalid plinko." .. key .. " (expected integer from " .. min .. (max and " to " .. max or "") .. ")")
    return value
end

local function slot_values(key, count)
    local raw = sys.get_config_string("plinko." .. key) or ""
    if key == "slot_weights" and (raw:match("^%s*$") or raw:match("^%s*nil%s*$")) then
        return nil
    end

    local values = {}
    for token in (raw .. ","):gmatch("(.-),") do
        local value = tonumber(token)
        assert(value and value >= 0 and value < math.huge and (key ~= "slot_points" or value % 1 == 0),
            "Invalid plinko." .. key .. " at slot " .. (#values + 1))
        values[#values + 1] = value
    end
    assert(#values == count, "plinko." .. key .. " must contain " .. count .. " entries")
    return values
end

local slot_count = integer("slot_count", 2, 32)
local weights = slot_values("slot_weights", slot_count)
local weight_sum = 0
if weights then
    for _, weight in ipairs(weights) do weight_sum = weight_sum + weight end
    assert(weight_sum > 0 and weight_sum < math.huge, "plinko.slot_weights must have a positive finite sum")
end

local max_balls = integer("max_balls", 0)
local batch_min = integer("batch_min_balls", 1)

return {
    SLOT_COUNT = slot_count,
    SLOT_WEIGHTS = weights,
    WEIGHT_SUM = weight_sum,
    SLOT_POINTS = slot_values("slot_points", slot_count),
    START_BALLS = integer("start_balls", 0, max_balls),
    MAX_BALLS = max_balls,
    BALL_RESTORE_INTERVAL = integer("ball_restore_interval", 1),
    BATCH_MIN_BALLS = batch_min,
    BATCH_MAX_BALLS = integer("batch_max_balls", batch_min),

    -- Геометрия поля в локальных координатах
    BOARD_TOP = 142,
    BOARD_HALF_WIDTH = 124,
    FLOOR_Y = -158,
    ROWS = 8,
    ROW_STEP = 31,
    COLUMN_STEP = 28,
    BALL_RADIUS = 9,
    PIN_RADIUS = 3,

    -- Запуск и движение
    STARTS = { -75, 1, 76 },
    START_VERTICAL_SPEED = -12,
    START_HORIZONTAL_SPEED = 14,
    GRAVITY = -210,
    MAX_BALL_SPEED = 240,

    -- Столкновения со стенками, полом и штырьками
    BOUNCINESS = 0.62,
    FLOOR_FRICTION = 0.82,
    FLOOR_MAX_UPWARD_SPEED = 65,
    FLOOR_REST_SPEED = 45,
    PIN_ROLL_SPEED = 10,
    PIN_REST_SPEED = 15,
    PIN_BOUNCINESS = 0.58,
    PIN_MAX_UPWARD_SPEED = 65,
    PIN_MAX_HORIZONTAL_SPEED = 85,

    -- Время показа и исчезновения шара после попадания
    LANDED_DURATION = 1.5,
    FADE_DURATION = 0.35,
}
