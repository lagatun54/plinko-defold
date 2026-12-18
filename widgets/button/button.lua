local M = {}

local NORMAL = hash("btn_green_normal")
local PRESSED = hash("btn_green_push")

function M.new(druid, template, label, on_click)
    local node = gui.get_node(template .. "/root")
    gui.set_text(gui.get_node(template .. "/text"), label)
    local button = druid:new_button(node, on_click)
    -- Состояние кнопки показывают текстуры из атласа.
    button:set_style({})
    button.on_pressed:subscribe(function()
        gui.play_flipbook(node, PRESSED)
    end)
    local function release()
        gui.play_flipbook(node, NORMAL)
    end
    button.on_click:subscribe(release)
    button.on_click_outside:subscribe(release)
    return button
end

return M
