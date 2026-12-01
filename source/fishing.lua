local pd <const> = playdate
local gfx <const> = pd.graphics

Fishing = {}

class('Fishing').extends(gfx.sprite)

local timer = Timer(5)
local castTimer = Timer(0.5)
local fishingTimer = Timer(3)
local canCast = false
local whoosh = false
local reeling = false
local fishOnHook = false
local reelHealth = 100.0
local prevGravityZ = 0
local reelCastPosition = -0.7
local reelCastThreshold = 1.7

local rod = nil
local yIndex = 0

--Source: Playdate API
local function screenShake(shakeTime, shakeMagnitude)
    -- Creating a value timer that goes from shakeMagnitude to 0, over
    -- the course of 'shakeTime' milliseconds
    local shakeTimer = pd.timer.new(shakeTime, shakeMagnitude, 0)
    -- Every frame when the timer is active, we shake the screen
    shakeTimer.updateCallback = function(timer)
        -- Using the timer value, so the shaking magnitude
        -- gradually decreases over time
        local magnitude = math.floor(timer.value)
        local shakeX = math.random(-magnitude, magnitude)
        local shakeY = math.random(-magnitude, magnitude)
        pd.display.setOffset(shakeX, shakeY)
    end
    -- Resetting the display offset at the end of the screen shake
    shakeTimer.timerEndedCallback = function()
        pd.display.setOffset(0, 0)
    end
end


function Fishing:init()
    self.fishingStarted = false
    self.test = false
    rod = Rod()
    for i = 1, 3 do
        --local fish = Fish()
    end
    local fish = Fish("images/fishing/medFish")
    self:add()
end

function Fishing:update()
    if rod ~= nil then

    end
    if not self.test then
        print("WE OUTSIDE")
        self.test = true
    end
    local crank = pd.getCrankPosition()
    local crankR = math.rad(crank)
    local change, acceleratedChange = pd.getCrankChange()

    local gravityX, gravityY, gravityZ = pd.readAccelerometer()
    local castStrength = math.abs(gravityZ - prevGravityZ)

    if timer.timeout and not self.canFish then
        self.canFish = true
    end

    -- check if playdate is pulled back (correct position)
    if gravityZ < reelCastPosition and not reeling then
        -- allow casting
        if not canCast then
            canCast = true
            print("SEND IT, DAWG")
        end

        -- reset timer for buffer check
        if castTimer.startTimer then
            castTimer.startTimer = false
            castTimer.timeout = false
        end
        -- check if playdate is facing forward (wrong position)
    elseif gravityZ > -reelCastPosition then
        if not castTimer.startTimer then
            -- start buffer timer to see if playdate remains in position
            castTimer.startTimer = true
            castTimer.targetTime = pd.getElapsedTime() + castTimer.totalTime
        end

        -- prevent action if playdate stays in wrong position too long
        if castTimer.timeout and canCast and not whoosh then
            canCast = false
            print("NO NO NO DONT DO THAT")
        end
    end

    -- update gravZ for next frame
    prevGravityZ = gravityZ

    -- if current GravZ and previous GravZ are distant enough, reel has been cast into water
    if canCast and castStrength > reelCastThreshold and not whoosh then
        print("WHOOSH")
        whoosh = true
        -- start timer to determine how long to wait for bite (*will randomize eventually*)
        fishingTimer.targetTime = pd.getElapsedTime() + fishingTimer.totalTime
        fishingTimer.startTimer = true
    end

    ---NOTE: currently there's no detection for reeling before fishing timer goes off---

    -- alter player that fish has taken the bait
    --if fishingTimer.timeout and not reeling then
    if fishOnHook then
        print("REEL 'EM IN")
        reeling = true
    end

    -- reduce Reel Health using crank speed
    if reeling then
        if reelHealth > 0 then
            if change < 0 then
                reelHealth += acceleratedChange * 0.005
            end
        elseif Dialogue == nil then
            local function exit()
                GAME_MANAGER:switchScene(Room(4, "images/rooms/day1/room4"), 250, 180, true, false)
            end
            -- reveal fish once Reel Health reaches 0
            Dialogue = StartDialogue("YOU CAUGHT A FISH!", exit)
            print("GOT 'EM")
        end
    end
end

Rod = {}

local arrowImg = gfx.image.new("images/fishing/fishingarrow")
local arrow = nil
local targetImg = gfx.image.new("images/fishing/fishingTarget")
local target = nil

local moveSpeed <const> = 4
local ticksPerRevolution <const> = 2

local verletRope = nil
local waitingForCatch = false
local lerpTargetX, lerpTargetY = 0, 0

local prevPositionX, prevPositionY = 0, 0

local function map(value, minA, maxA, minB, maxB)
    local range = maxA - minA
    local valuePercent = (value - minA) / range

    local newRange = maxB - minB

    return valuePercent * newRange + minB
end

class('Rod').extends(gfx.sprite)

function Rod:init()
    self:setCenter(0.5, 0.5)
    self:moveTo(200, 140)
    self:setZIndex(10)
    arrow = gfx.sprite.new(arrowImg)
    arrow:moveTo(self.x, self.y)
    arrow:setCenter(0.5, 0.8)
    arrow:add()
    target = gfx.sprite.new(targetImg)
    target:moveTo(self.x, self.y)
    target:setCenter(0.5, 0.75)
    target:add()
    self:add()
end

function Rod:update()
    if arrow ~= nil and target ~= nil then
        local arrowY = math.sin(yIndex) * 2.5
        arrow:moveTo(self.x, self.y + arrowY)
        yIndex += 0.4
        target:moveTo(self.x, self.y)
    end

    if pd.buttonIsPressed('Left') and self.x > 15 then
        self:moveBy(-moveSpeed, 0)
    end

    if pd.buttonIsPressed('Right') and self.x < 385 then
        self:moveBy(moveSpeed, 0)
    end

    if pd.buttonIsPressed('Up') and self.y > 20 then
        self:moveBy(0, -moveSpeed)
    end

    if pd.buttonIsPressed('Down') and self.y < 230 then
        self:moveBy(0, moveSpeed)
    end

    if whoosh and verletRope == nil then
        verletRope = Verlet(200, 250, self.x, self.y, true)
        verletRope.goneFishing = true
        print("WE OUT HERE")
    end

    if verletRope ~= nil then
        if verletRope.reeling and not waitingForCatch and not reeling then
            waitingForCatch = true
            if arrow ~= nil and target ~= nil then
                lerpTargetX, lerpTargetY = verletRope.goalX, verletRope.goalY
                arrow:remove()
                target:remove()
            end
        end

        local dirX = 200 - verletRope.goalX
        local dirY = 250 - verletRope.goalY
        local nearLure = false


        local targetX = dirX > 0 and 0.6 or -0.6
        local targetY = dirY > 0 and 1 or -1

        if waitingForCatch then
            local crankTicks = pd.getCrankTicks(ticksPerRevolution)

            if crankTicks == 1 then
                lerpTargetX += targetX * 10
                lerpTargetY += targetY * 10
            end

            if verletRope.goalX ~= lerpTargetX then
                verletRope.goalX = pd.math.lerp(verletRope.goalX, lerpTargetX, 0.1)
            end
            if verletRope.goalY ~= lerpTargetY then
                verletRope.goalY = pd.math.lerp(verletRope.goalY, lerpTargetY, 0.1)
            end
        else
            local change, acceleratedChange = pd.getCrankChange()

            if change > 0 then
                local clampedChange = math.max(math.min(change, 60), 0)
                verletRope.goalX += targetX * map(clampedChange, 0, 60, 0.3, 2)
                verletRope.goalY += targetY * map(clampedChange, 0, 60, 0.3, 2)
            end
        end
    end
end

Fish = {}

local targetX, targetY = 0, 0
local anchorX, anchorY = 0, 0

local function getNewPosition()
    local _x, _y = math.min(math.random() + 0.3, 0.6) * 400, math.min(math.random() + 0.25, 0.65) * 240
    return _x, _y
end

local function updatePosition(isLured, x, y)
    if not isLured then
        local _x, _y = math.min(0.5, math.random()) * 50, math.min(0.2, math.random()) * 30
        local dirX = math.random() > 0.5 and 1 or -1
        local dirY = math.random() > 0.5 and 1 or -1
        return anchorX + _x * dirX, anchorY + _y * dirX
    else
        local dirX = verletRope.goalX - x
        local dirY = verletRope.goalY - y

        local _targetX = dirX > 0 and 1 or -1
        local _targetY = dirY > 0 and 1 or -1

        return _targetX * math.min(0.4, math.random()) * 20, _targetY * math.min(0.4, math.random()) * 20
    end
end

local function playerNearby(x, y)
    local dx = verletRope.goalX - x
    local dy = verletRope.goalY - y
    local distance = math.sqrt(dx * dx + dy * dy)

    return distance < 70
end

local test = 0

class('Fish').extends(gfx.sprite)

function Fish:init(img)
    self:setCenter(0.5, 0.5)
    local _x, _y = getNewPosition()
    self:moveTo(_x, _y)
    targetX, targetY = self.x, self.y
    anchorX, anchorY = self.x, self.y
    local fishImg = gfx.image.new(img)
    self:setImage(fishImg)
    self.startTimer = false
    self.playerDetected = false
    self:add()
end

function Fish:update()
    if self.playerDetected then
        if not self.startTimer then
            self.startTimer = true
            local function onTimerCallback()
                local updatedTargetX, updatedTargetY = updatePosition(true, self.x, self.y)
                targetX, targetY = updatedTargetX + self.x, updatedTargetY + self.y
                self.timer = pd.timer.new(math.random(3000, 6000), onTimerCallback)
            end
            self.timer = pd.timer.new(math.random(3000, 6000), onTimerCallback)
        end
    elseif not self.startTimer then
        self.startTimer = true
        local function onTimerCallback()
            targetX, targetY = updatePosition()
            self.timer = pd.timer.new(math.random(1500, 3500), onTimerCallback)
        end
        self.timer = pd.timer.new(math.random(1500, 3500), onTimerCallback)
    end

    if self.x ~= targetX then
        local newX = pd.math.lerp(self.x, targetX, 0.1)
        self:moveTo(newX, self.y)
    end

    if self.y ~= targetY then
        local newY = pd.math.lerp(self.y, targetY, 0.1)
        self:moveTo(self.x, newY)
    end

    if verletRope ~= nil then
        if not self.playerDetected and playerNearby(self.x, self.y) then
            self.startTimer = false
            self.timer:remove()
            self.playerDetected = true
        elseif self.playerDetected and not playerNearby(self.x, self.y) then
            self.playerDetected = false
        end
    elseif self.playerDetected then
        self.playerDetected = false
    end
end
