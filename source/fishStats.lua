local pd <const> = playdate
local gfx <const> = pd.graphics

FishStats = {}

class('FishStats').extends(gfx.sprite)

function FishStats:init(fishType, fishSize, fishWeight)
    self:moveTo(200, 120)
    self:setSize(400, 240)
    self.fishType = fishType
    self.fishSize = fishSize
    self.fishWeight = fishWeight
    self.canSkip = false
    local function callback()
        self.canSkip = true
    end
    self.timer = pd.timer.new(1000, callback)
    self:add()
end

function FishStats:draw(x, y, width, height)
    gfx.drawText("You caught a " .. self.fishType .. "!", 220, 50)
    gfx.drawText("Size: " .. tostring(self.fishSize) .. "cm", 220, 80)
    gfx.drawText("Weight: " .. tostring(self.fishWeight) .. "lbs", 220, 105)

    if self.canSkip and pd.buttonJustPressed('A') then
        ---[[
        GAME_MANAGER:switchScene
        (
            Room(1, "images/rooms/day1/room1"), 200, 200, true, false
        ) --]]
        --GAME_MANAGER:cookingSwitch(Room(21, ""))
    end
end
