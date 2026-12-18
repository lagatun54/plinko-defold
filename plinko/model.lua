local config = require("plinko.config")
local layout = require("plinko.layout")
local physics = require("plinko.physics")

local M = {}

function M.new(random)
    local hits = {}
    for slot = 1, config.SLOT_COUNT do hits[slot] = 0 end
    return {
        random = random or math.random,
        available_balls = config.START_BALLS,
        restore_remaining = config.START_BALLS < config.MAX_BALLS and config.BALL_RESTORE_INTERVAL or 0,
        next_id = 0,
        balls = {},
        total_points = 0,
        total_hits = 0,
        bucket_hits = hits,
        hit_pins = {},
        landed_slots = {},
    }
end

local function choose_slot(random)
    if not config.SLOT_WEIGHTS then return nil end
    local threshold = random() * config.WEIGHT_SUM
    local cumulative = 0
    for slot, weight in ipairs(config.SLOT_WEIGHTS) do
        cumulative = cumulative + weight
        if threshold < cumulative then return slot end
    end
end

function M.launch(self, ball_type)
    local start_x = config.STARTS[ball_type]
    if not start_x then return nil, "invalid_ball_type" end
    if self.available_balls <= 0 then return nil, "capacity_reached" end

    self.available_balls = self.available_balls - 1
    if self.available_balls < config.MAX_BALLS and self.restore_remaining <= 0 then
        self.restore_remaining = config.BALL_RESTORE_INTERVAL
    end

    self.next_id = self.next_id + 1
    local ball = {
        id = self.next_id, ball_type = ball_type, state = "falling",
        x = start_x, y = config.BOARD_TOP,
        vx = (self.random() - 0.5) * config.START_HORIZONTAL_SPEED,
        vy = config.START_VERTICAL_SPEED, landed_for = 0,
        target_slot = choose_slot(self.random),
        radius = layout.ball_radius,
        route_sway = ((self.next_id - 1) % 3 - 1) * config.COLUMN_STEP * 1.15,
    }
    ball.vx = ball.vx + physics.initial_horizontal_velocity(ball)
    self.balls[#self.balls + 1] = ball
    return ball.id
end

function M.launch_many(self, ball_type)
    local maximum = math.min(config.BATCH_MAX_BALLS, self.available_balls)
    if maximum == 0 then return 0 end
    local minimum = math.min(config.BATCH_MIN_BALLS, maximum)
    local count = minimum + math.floor(self.random() * (maximum - minimum + 1))
    for i = 1, count do
        if not M.launch(self, ball_type) then return i - 1 end
    end
    return count
end

-- Кнопка +1 позволяет превысить предел автоматического пополнения.
function M.add_test_ball(self)
    self.available_balls = self.available_balls + 1
    if self.available_balls >= config.MAX_BALLS then self.restore_remaining = 0 end
end

local function replenish(self, dt)
    if self.available_balls >= config.MAX_BALLS then return false end
    self.restore_remaining = self.restore_remaining - dt
    local restored = false
    while self.restore_remaining <= 1e-12 do
        restored = true
        self.available_balls = self.available_balls + 1
        if self.available_balls >= config.MAX_BALLS then
            self.restore_remaining = 0
            break
        end
        self.restore_remaining = self.restore_remaining + config.BALL_RESTORE_INTERVAL
    end
    return restored
end

local function land(self, ball, slot)
    ball.vx, ball.vy = 0, 0
    ball.state, ball.slot = "landed", slot
    self.total_points = self.total_points + config.SLOT_POINTS[slot]
    self.total_hits = self.total_hits + 1
    self.bucket_hits[slot] = self.bucket_hits[slot] + 1
    self.landed_slots[#self.landed_slots + 1] = slot
end

function M.fixed_update(self, dt)
    local changed = replenish(self, dt)
    for index = #self.balls, 1, -1 do
        local ball = self.balls[index]
        if ball.state == "falling" then
            local slot = physics.step(self, ball, dt)
            if slot then
                land(self, ball, slot)
                changed = true
            end
        else
            ball.landed_for = ball.landed_for + dt
            if ball.landed_for >= config.LANDED_DURATION + config.FADE_DURATION then
                table.remove(self.balls, index)
            end
        end
    end
    return changed
end

return M
