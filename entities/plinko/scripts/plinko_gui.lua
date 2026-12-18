local druid = require("druid.druid")
local config = require("plinko.config")
local button_widget = require("widgets.button.button")
local transform_observer = require("entities.plinko.scripts.plinko_transform_observer")

local M = {}
M.__index = M

local function sync_board(self)
    if not self.renderer_url then return end
    local position = gui.get_screen_position(self.board)
    local buttons = gui.get_screen_position(self.buttons)
    local offset = gui.get_position(self.buttons).y - gui.get_position(self.board).y
    if offset == 0 then return end
    local scale = math.abs((buttons.y - position.y) / offset)
    if scale > 0 then
        msg.post(self.renderer_url, "set_board_transform", { position = position, scale = scale })
    end
end

local function add_button(self, template, label, message, ball_type)
    button_widget.new(self.druid, template, label, function()
        if self.renderer_url then
            msg.post(self.renderer_url, message, { ball_type = ball_type })
        end
    end)
end

function M.new(owner, options)
    local prefix = options and options.node_prefix or "plinko/"
    gui.set_enabled(gui.get_node(prefix .. "root"), true)
    local self = setmetatable({
        druid = druid.new(owner),
        board = gui.get_node(prefix .. "board"),
        buttons = gui.get_node(prefix .. "Buttons"),
        ball_count = gui.get_node(prefix .. "ball_count"),
        timer = gui.get_node(prefix .. "timer"),
    }, M)
    self.druid:new(transform_observer, function() sync_board(self) end)
    add_button(self, prefix .. "drop_1", "drop n", "launch_balls", 2)
    add_button(self, prefix .. "drop_2", "drop 1", "launch_ball", 2)
    add_button(self, prefix .. "drop_3", "+1", "add_test_ball")
    return self
end

function M.configure(self, renderer_url)
    self.renderer_url = renderer_url
    sync_board(self)
end

function M.update(self, dt)
    self.druid:update(dt)
end

function M.on_input(self, action_id, action)
    return self.druid:on_input(action_id, action)
end

function M.on_message(self, message_id, message, sender)
    if message_id == hash("set_ball_count") then
        local seconds = message.restore_remaining
        gui.set_text(self.ball_count, string.format("Balls: %d / %d", message.available, config.MAX_BALLS))
        gui.set_text(self.timer, string.format("%02d:%02d", math.floor(seconds / 60), seconds % 60))
    end
    self.druid:on_message(message_id, message, sender)
end

function M.final(self)
    self.druid:final()
end

return M
