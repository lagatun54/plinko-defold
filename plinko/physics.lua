local config = require("plinko.config")
local layout = require("plinko.layout")

local M = {}

local function clamp(value, lo, hi)
    if value < lo then return lo end
    if value > hi then return hi end
    return value
end

local function route_x_for(ball, target_x, progress)
    local sway = ball.route_sway * math.sin(math.pi * progress)
    local wall = config.BOARD_HALF_WIDTH - ball.radius
    return clamp(target_x * progress + sway, -wall, wall)
end

local function guide_ball(ball, dt)
    if not ball.target_slot or ball.floor_contacted then return end
    local target_x = layout.slot_x(ball.target_slot)
    local last_pin_bottom = config.BOARD_TOP - config.ROWS * config.ROW_STEP - config.PIN_RADIUS - ball.radius
    if ball.y < last_pin_bottom and ball.vy < 0 and not ball.approach then
        local height = ball.y - (config.FLOOR_Y + ball.radius)
        local velocity = ball.vy + config.GRAVITY * dt * 0.5
        local duration = (velocity + math.sqrt(velocity * velocity
            - 2 * config.GRAVITY * math.max(0, height))) / -config.GRAVITY
        ball.approach = { x = ball.x, vx = ball.vx, elapsed = 0, duration = math.max(dt, duration) }
    end
    -- Ниже последнего ряда плавно доводим шар до центра выбранной корзины.
    if ball.approach then
        local path = ball.approach
        path.elapsed = math.min(path.duration, path.elapsed + dt)
        local t = path.elapsed / path.duration
        local t2, t3 = t * t, t * t * t
        local x = (2 * t3 - 3 * t2 + 1) * path.x
            + (t3 - 2 * t2 + t) * path.duration * path.vx
            + (-2 * t3 + 3 * t2) * target_x
        ball.vx = (x - ball.x) / dt
        return
    end
    local progress = clamp((config.BOARD_TOP - ball.y) / ((config.ROWS - 2) * config.ROW_STEP), 0, 1)
    local route_x = route_x_for(ball, target_x, progress)
    local reach = ball.radius + config.PIN_RADIUS
    if ball.guide_pin and ball.y < ball.guide_pin.y - reach then ball.guide_pin = nil end
    if not ball.guide_pin then
        local pins = layout.pins
        for i = 1, #pins do
            local pin = pins[i]
            local dy = ball.y - pin.y
            if dy >= 0 and dy < config.ROW_STEP and math.abs(ball.x - pin.x) < reach then
                ball.guide_pin, ball.guide_direction = pin, route_x < pin.x and -1 or 1
                if math.abs(pin.x + ball.guide_direction * (reach + 2))
                    > config.BOARD_HALF_WIDTH - ball.radius then
                    ball.guide_direction = -ball.guide_direction
                end
                break
            end
        end
    end
    if ball.guide_pin then route_x = ball.guide_pin.x + ball.guide_direction * (reach + 2) end
    local acceleration = clamp((route_x - ball.x) * 36 - ball.vx * 12, -600, 600)
    ball.vx = clamp(ball.vx + acceleration * dt, -180, 180)
end

local function bounce_from_pin(world, ball, pin)
    local dx, dy = ball.x - pin.x, ball.y - pin.y
    local minimum_distance = ball.radius + config.PIN_RADIUS
    if dx > minimum_distance or dx < -minimum_distance
        or dy > minimum_distance or dy < -minimum_distance then
        return
    end
    local distance = math.sqrt(dx * dx + dy * dy)
    if distance >= minimum_distance then return end
    local nx = distance > 0.001 and dx / distance or (world.random() < 0.5 and -1 or 1)
    local ny = distance > 0.001 and dy / distance or 0
    ball.x = ball.x + nx * (minimum_distance - distance)
    ball.y = ball.y + ny * (minimum_distance - distance)
    local normal_speed = ball.vx * nx + ball.vy * ny
    if normal_speed >= 0 then return end
    world.hit_pins[#world.hit_pins + 1] = pin.id
    local impulse = (1 + config.PIN_BOUNCINESS) * normal_speed
    ball.vx, ball.vy = ball.vx - nx * impulse, ball.vy - ny * impulse
    ball.vx = clamp(ball.vx, -config.PIN_MAX_HORIZONTAL_SPEED, config.PIN_MAX_HORIZONTAL_SPEED)
    ball.vy = math.min(ball.vy, config.PIN_MAX_UPWARD_SPEED)
    if ny > 0.8 and math.abs(ball.vx) < config.PIN_ROLL_SPEED * 0.8
        and math.abs(normal_speed) < config.PIN_REST_SPEED then
        local direction = math.abs(ball.vx) < 0.001 and (world.random() < 0.5 and -1 or 1)
            or (ball.vx < 0 and -1 or 1)
        ball.vx = direction * config.PIN_ROLL_SPEED
    end
    local speed = math.sqrt(ball.vx * ball.vx + ball.vy * ball.vy)
    if speed > config.MAX_BALL_SPEED then
        local scale = config.MAX_BALL_SPEED / speed
        ball.vx, ball.vy = ball.vx * scale, ball.vy * scale
    end
end

function M.initial_horizontal_velocity(ball)
    if not ball.target_slot then return 0 end
    return (route_x_for(ball, layout.slot_x(ball.target_slot), 0.22) - ball.x) / 0.5
end

function M.step(world, ball, dt)
    guide_ball(ball, dt)
    ball.vy = ball.vy + config.GRAVITY * dt
    ball.x, ball.y = ball.x + ball.vx * dt, ball.y + ball.vy * dt
    local pins = layout.pins
    for i = 1, #pins do bounce_from_pin(world, ball, pins[i]) end
    local wall = config.BOARD_HALF_WIDTH - ball.radius
    if ball.x < -wall then ball.x, ball.vx = -wall, math.abs(ball.vx) * config.BOUNCINESS
    elseif ball.x > wall then ball.x, ball.vx = wall, -math.abs(ball.vx) * config.BOUNCINESS end
    if ball.y > config.FLOOR_Y + ball.radius then return nil end
    ball.y = config.FLOOR_Y + ball.radius
    if ball.target_slot and not ball.floor_contacted then ball.floor_contacted, ball.vx = true, 0 end
    if ball.vy < 0 then
        ball.vy = math.min(-ball.vy * config.BOUNCINESS, config.FLOOR_MAX_UPWARD_SPEED)
        ball.vx = ball.vx * config.FLOOR_FRICTION
    end
    if ball.vy >= config.FLOOR_REST_SPEED then return nil end
    return layout.slot_at(ball.x)
end

return M
