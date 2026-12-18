local config = require("plinko.config")
local M = {}

local function save_path()
    return sys.get_save_file("com.hgpoint.plinko", "plinko-session.json")
end

local function nonnegative_int(value)
    return type(value) == "number" and value >= 0 and value % 1 == 0
end

-- В старом формате запас и таймер лежали в game, статистика — уровнем выше.
local function restore(game, data)
    if type(data) ~= "table" then return false end
    local state = data
    if data.version == 1 then
        state = data.game
        if type(state) ~= "table" or not nonnegative_int(state.version)
            or state.version < 1 or state.version > 4 then return false end
    elseif data.version ~= 2 then
        return false
    end

    if state.slot_count ~= config.SLOT_COUNT
        or not nonnegative_int(state.available_balls)
        or not nonnegative_int(state.next_id)
        or not nonnegative_int(data.total_points)
        or not nonnegative_int(data.total_hits)
        or type(data.bucket_hits) ~= "table" then return false end

    local hits = 0
    for slot = 1, config.SLOT_COUNT do
        local count = data.bucket_hits[slot]
        if not nonnegative_int(count) then return false end
        hits = hits + count
    end
    if hits ~= data.total_hits then return false end

    local remaining = state.restore_remaining
    if data.version == 1 and state.version < 3 then remaining = config.BALL_RESTORE_INTERVAL end
    if type(remaining) ~= "number" or not (remaining >= 0 and remaining < math.huge) then return false end
    if state.available_balls >= config.MAX_BALLS then
        remaining = 0
    elseif remaining == 0 or remaining > config.BALL_RESTORE_INTERVAL then
        remaining = config.BALL_RESTORE_INTERVAL
    end

    game.available_balls = state.available_balls
    game.restore_remaining = remaining
    game.next_id = state.next_id
    game.total_points = data.total_points
    game.total_hits = hits
    game.bucket_hits = data.bucket_hits
    return true
end

function M.load(game)
    local file = io.open(save_path(), "rb")
    if not file then return false end
    local contents = file:read("*a")
    file:close()
    local ok, data = pcall(json.decode, contents)
    return ok and restore(game, data)
end

function M.save(game)
    -- При выходе возвращаем в запас только шары, ещё не принёсшие очков.
    local available = game.available_balls
    for _, ball in ipairs(game.balls) do
        if ball.state == "falling" then available = available + 1 end
    end
    local ok, contents = pcall(json.encode, {
        version = 2,
        slot_count = config.SLOT_COUNT,
        available_balls = available,
        restore_remaining = available < config.MAX_BALLS and game.restore_remaining or 0,
        next_id = game.next_id,
        total_points = game.total_points,
        total_hits = game.total_hits,
        bucket_hits = game.bucket_hits,
    })
    if not ok then return false end
    local file = io.open(save_path(), "wb")
    if not file then return false end
    local written = file:write(contents)
    file:close()
    return written ~= nil
end

return M
