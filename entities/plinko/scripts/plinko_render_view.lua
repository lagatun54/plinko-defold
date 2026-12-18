local config = require("plinko.config")
local layout = require("plinko.layout")

local M = {}
M.__index = M

local BALL_TEXTURE_SIZE = 40
local PIN_TEXTURE_SIZE = 44
local BASKET_TEXTURE_SIZE = 64
local BASKET_HEIGHT = 24
local PIN_TINT = vmath.vector4(0.95, 0.95, 1, 0.9)
local BASKET_TINT = vmath.vector4(0.1, 0.7, 0.35, 0.45)

local function world_position(self, x, y)
    return vmath.vector3(self.center.x + x * self.scale, self.center.y + y * self.scale, 0)
end

function M.new()
    return setmetatable({
        pins = {},
        baskets = {},
        ball_pool = {},
        visible_balls = 0,
        ball_position = vmath.vector3(),
    }, M)
end

local function place_or_resize(self, instance, factory_url, x, y, scale, tint)
    local position = world_position(self, x, y)
    if not instance then
        instance = factory.create(factory_url, position, nil, nil, scale)
        msg.post(instance, "set_tint", { tint = tint })
    else
        go.set_position(position, instance)
        go.set_scale(scale, instance)
        msg.post(instance, "set_base_scale", { scale = scale })
    end
    return instance
end

function M.set_board_transform(self, position, scale)
    self.center, self.scale = position, scale
    local pin_size = config.PIN_RADIUS * 2 * scale / PIN_TEXTURE_SIZE
    local pin_scale = vmath.vector3(pin_size, pin_size, 1)
    for id, pin in ipairs(layout.pins) do
        self.pins[id] = place_or_resize(self, self.pins[id], "#pin_factory",
            pin.x, pin.y, pin_scale, PIN_TINT)
    end

    local basket_scale = vmath.vector3(layout.slot_width * scale / BASKET_TEXTURE_SIZE,
        BASKET_HEIGHT * scale / BASKET_TEXTURE_SIZE, 1)
    for slot = 1, config.SLOT_COUNT do
        self.baskets[slot] = place_or_resize(self, self.baskets[slot], "#basket_factory",
            layout.slot_x(slot), layout.slot_y, basket_scale, BASKET_TINT)
    end

    local ball_size = layout.ball_radius * 2 * scale / BALL_TEXTURE_SIZE
    self.ball_scale = vmath.vector3(ball_size, ball_size, 1)
    for _, sprite in ipairs(self.ball_pool) do go.set_scale(self.ball_scale, sprite.id) end
end

local function play_impacts(self, game)
    for index, id in ipairs(game.hit_pins) do
        msg.post(self.pins[id], "impact")
        game.hit_pins[index] = nil
    end
    for index, slot in ipairs(game.landed_slots) do
        msg.post(self.baskets[slot], "ball_landed")
        game.landed_slots[index] = nil
    end
end

local function set_alpha(sprite, alpha)
    if sprite.alpha == alpha then return end
    sprite.alpha = alpha
    msg.post(sprite.id, "set_alpha", { alpha = alpha })
end

function M.render(self, game)
    if not self.center then return end
    play_impacts(self, game)

    -- Все спрайты шаров одинаковы. Первые N показывают активные шары, остальные ждут в пуле.
    local position = self.ball_position
    for index, ball in ipairs(game.balls) do
        position.x = self.center.x + ball.x * self.scale
        position.y = self.center.y + ball.y * self.scale
        local sprite = self.ball_pool[index]
        if not sprite then
            sprite = { id = factory.create("#ball_factory", position, nil, nil, self.ball_scale) }
            self.ball_pool[index] = sprite
        else
            go.set_position(position, sprite.id)
        end
        local fading = math.max(0, ball.landed_for - config.LANDED_DURATION)
        set_alpha(sprite, math.max(0, 1 - fading / config.FADE_DURATION))
    end
    for index = #game.balls + 1, self.visible_balls do
        set_alpha(self.ball_pool[index], 0)
    end
    self.visible_balls = #game.balls
end

function M.final(self)
    for _, pin in ipairs(self.pins) do go.delete(pin) end
    for _, basket in ipairs(self.baskets) do go.delete(basket) end
    for _, sprite in ipairs(self.ball_pool) do go.delete(sprite.id) end
end

return M
