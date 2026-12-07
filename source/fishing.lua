local pd <const> = playdate
local gfx <const> = pd.graphics

Fishing = {}

class('Fishing').extends(gfx.sprite)

local timer = Timer(5)
local castTimer = Timer(0.5)
local fishingTimer = Timer(3)

local canCast = false         -- Allows player to cast line
local whoosh = false          -- True when line is cast
local reeling = false         -- True when player is reeling in fish
local fishOnHook = false      -- True when fish is caught
local reelHealth = 100.0      --
local prevGravityZ = 0
local reelCastPosition = -0.7 -- How far back the player needs to tilt the Playdate to cast line
local reelCastThreshold = 1.7 -- How fast the player needs to flip the Playdate to cast line
local gotEm = false           -- Win condition

local rod = nil               -- Fishing rod object
local arrowSine = 0           -- To oscillate arrow UI object

local fishPositionTracker =
{
    pos1 = { x = nil, y = nil },
    pos2 = { x = nil, y = nil },
    pos3 = { x = nil, y = nil }
}

local function dist(x1, y1, x2, y2)
    local dx = x2 - x1
    local dy = y2 - y1
    local distance = math.sqrt(dx * dx + dy * dy)
    return distance
end

--Source: Playdate API
local function screenShake(shakeTime, shakeMagnitude)
    -- Creating a value timer that goes from shakeMagnitude to 0, over
    -- the course of 'shakeTime' milliseconds
    local shakeTimer = pd.timer.new(shakeTime, shakeMagnitude, 0)
    -- Every frame when the timer is active, we shake the screen
    shakeTimer.updateCallback = function(_timer)
        -- Using the timer value, so the shaking magnitude
        -- gradually decreases over time
        local magnitude = math.floor(_timer.value)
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
    self.fishingStarted = false                        -- Runs once in update
    self.test = false
    rod = Rod()                                        -- Create rod
    for i = 1, 3 do
        local fish = Fish("images/fishing/medFish", i) -- Add fish
    end
    self:add()
end

function Fishing:update()
    if not self.test then
        print("WE OUTSIDE")
        self.test = true
    end

    -- Get crank information
    local crank = pd.getCrankPosition()
    local change, acceleratedChange = pd.getCrankChange()

    local gravityX, gravityY, gravityZ = pd.readAccelerometer()
    local castStrength = math.abs(gravityZ - prevGravityZ) -- How fast player flips Playdate on Z axis

    if timer.timeout and not self.canFish then
        self.canFish = true
    end

    -- check if playdate is pulled back (correct position while casting, wrong position while reeling)
    if not whoosh or fishOnHook then
        if (not fishOnHook and gravityZ < reelCastPosition) or (fishOnHook and gravityZ < -reelCastPosition) then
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
            -- check if playdate is facing forward (wrong position while casting, correct position while reeling)
        elseif (not fishOnHook and gravityZ > -reelCastPosition) or (fishOnHook and gravityZ > reelCastPosition) then
            if not castTimer.startTimer then
                -- start buffer timer to see if playdate remains in position
                castTimer.startTimer = true
                castTimer.targetTime = pd.getElapsedTime() + castTimer.totalTime
            end

            -- prevent action if playdate stays in wrong position too long
            if castTimer.timeout and canCast then
                canCast = false
                print("NO NO NO DONT DO THAT")
            end
        end

        -- update gravZ for next frame
        prevGravityZ = gravityZ

        -- if current GravZ and previous GravZ are distant enough, reel has been cast into water
        if (canCast and castStrength > reelCastThreshold and not whoosh and pd.buttonIsPressed('A')) or pd.buttonJustPressed('B') then
            print("WHOOSH")
            whoosh = true
            -- start timer to determine how long to wait for bite (*will randomize eventually*)
            castTimer.startTimer = false
            self.startTimer = false

            --fishingTimer.targetTime = pd.getElapsedTime() + fishingTimer.totalTime
            --fishingTimer.startTimer = true
        end

        if canCast and fishOnHook and castStrength > reelCastThreshold then
            GAME_MANAGER:fishScreen("Bass", 32, 0.7)
        end
    end

    -- alter player that fish has taken the bait
    --if fishingTimer.timeout and not reeling then
    if fishOnHook then
        --print("REEL 'EM IN")
        --reeling = true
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

-- UI images for rod cast location
local arrowImg = gfx.image.new("images/fishing/fishingarrow")
local arrow = nil
local targetImg = gfx.image.new("images/fishing/fishingTarget")
local target = nil

local moveSpeed <const> = 4 -- UI move speed
local ticksPerRevolution <const> = 2

local verletRope = nil                    -- Line using verlet physics
local waitingForCatch = false
local lerpTargetX, lerpTargetY = 0, 0     -- Target positions for lure

local prevPositionX, prevPositionY = 0, 0 -- Tracks when target position has moved

local function map(value, minA, maxA, minB, maxB)
    local range = maxA - minA
    local valuePercent = (value - minA) / range

    local newRange = maxB - minB

    return valuePercent * newRange + minB
end

local function chooseDirection(x)
    local coinToss = math.random()
    x = coinToss >= 0.5 and -1 or 1
    return x
end

local wrongWay = false    -- Track when player is tilting Playdate the wrong way when fish is caught
local pullDirection = 1.7 -- Direction fish is pulling
local sineValue = 0
local canPullCatch = false

class('Rod').extends(gfx.sprite)

function Rod:init()
    self:setCenter(0.5, 0.5)
    self:moveTo(200, 140)
    self:setZIndex(10)
    self.timer = nil
    self.startTimer = false
    self.lineResistance = 10
    self:addUI()
    self:add()
end

function Rod:update()
    if arrow ~= nil and target ~= nil then
        -- Oscillate arrow
        local arrowY = math.sin(arrowSine) * 2.5
        arrow:moveTo(self.x, self.y + arrowY)
        arrowSine += 0.4
        target:moveTo(self.x, self.y)
    end

    -- Inputs for UI cast target movement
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

    -- Create rope when line has been cast
    if whoosh and verletRope == nil then
        verletRope = Verlet(200, 250, self.x, self.y, true)
        verletRope.goneFishing = true -- Oh, yeah!
    end

    if verletRope ~= nil then -- Make sure rope exists
        -- Run when rope is
        if verletRope.reeling and not waitingForCatch and not verletRope.latched and not reeling then
            waitingForCatch = true -- Change fish behavior
            if arrow ~= nil and target ~= nil then
                -- Update target and remove UI after rope is cast
                lerpTargetX, lerpTargetY = verletRope.goalX, verletRope.goalY
                arrow:remove()
                target:remove()
                arrow = nil
                target = nil
            end
        end

        -- Get direction to player
        local dirX = 200 - verletRope.goalX
        local dirY = 250 - verletRope.goalY
        local nearLure = false

        -- Change target based on direction
        local targetX = dirX > 0 and 0.6 or -0.6
        local targetY = dirY > 0 and 1 or -1

        if waitingForCatch then
            local crankTicks = pd.getCrankTicks(ticksPerRevolution)

            -- Slowly move lure while cranking
            if crankTicks == 1 then
                lerpTargetX += targetX * 10
                lerpTargetY += targetY * 10
            end

            -- Update rope position
            if verletRope.goalX ~= lerpTargetX then
                verletRope.goalX = pd.math.lerp(verletRope.goalX, lerpTargetX, 0.1)
            end
            if verletRope.goalY ~= lerpTargetY then
                verletRope.goalY = pd.math.lerp(verletRope.goalY, lerpTargetY, 0.1)
            end

            if verletRope.goalY > 240 then
                self:resetRod()
            end
        else
            local change, acceleratedChange = pd.getCrankChange()

            local pull = 1 -- Dampener for fish resistance strength

            if change > 0 then
                local clampedChange = math.max(math.min(change, 60), 0)         -- Clamp crank change
                verletRope.goalX += targetX * map(clampedChange, 0, 60, 0.3, 1) -- Update rope target while cranking

                local gravityX = pd.readAccelerometer()

                -- Ensure player is tilting Playdate toward current fish pull direction
                wrongWay = not ((pullDirection > 0 and gravityX >= 0.4) or (pullDirection < 0 and gravityX <= -0.4))

                if not wrongWay then
                    verletRope.goalY += targetY *
                        map(clampedChange, 0, 60, 0.3, 1) -- Move fish toward player if cranking and tilting successfully
                    if pull ~= 0.3 then pull = 0.3 end    -- Dampen fish pull strength
                else
                    self.lineResistance -= 1 * Delta
                end
            elseif pull ~= 1 then
                pull = 1 -- Reset fish pull strength
            end

            if verletRope.latched then
                verletRope.goalX += pullDirection * pull -- Move rope in fish pull direction
                verletRope.goalY -= 0.2 * pull           -- Move away from player

                -- Change fish pull direction if it reaches screen boundaries
                if verletRope.goalX > 370 or verletRope.goalX < 30 then
                    if self.timer ~= nil then -- Reset timer
                        self.timer:remove()
                        self.startTimer = false
                    end

                    self:changeDirection()
                    pullDirection *= -1 -- Switch direction
                end
            end

            -- Allow player to catch fish when it gets close to center bottom screen
            if verletRope.goalY > 200 and verletRope.goalX > 100 and verletRope.goalX < 300 then
                if not canPullCatch then
                    canPullCatch = true
                    fishOnHook = true
                end
            elseif canPullCatch then
                fishOnHook = false
                canPullCatch = false
            end
        end
    end
end

function Rod:changeDirection()
    if not self.startTimer then
        self.startTimer = true
        local function onTimerCallback()
            pullDirection *= -1
            self.timer = pd.timer.new(math.random(2000, 9000), onTimerCallback)
        end
        self.timer = pd.timer.new(math.random(4000, 6000), onTimerCallback)
    end
end

function Rod:addUI()
    arrow = gfx.sprite.new(arrowImg)
    arrow:moveTo(self.x, self.y)
    arrow:setCenter(0.5, 0.8)
    arrow:add()
    target = gfx.sprite.new(targetImg)
    target:moveTo(self.x, self.y)
    target:setCenter(0.5, 0.75)
    target:add()
end

function Rod:resetRod()
    self.lineResistance = 10
    if verletRope ~= nil then
        verletRope:remove()
        verletRope = nil
    end
    waitingForCatch = false
    whoosh = false
    self:addUI()
end

Fish = {}

class('Fish').extends(gfx.sprite)

function Fish:init(img, index)
    self:setCenter(0.5, 0.5)
    local _x, _y

    -- Get initial positions for fish and make sure they don't spawn too close to each other
    if index == 1 then
        _x, _y = self:getNewPosition()
    elseif index == 2 then
        repeat
            _x, _y = self:getNewPosition()
        until dist(_x, _y, fishPositionTracker["pos" .. tostring(index - 1)].x, fishPositionTracker["pos" .. tostring(index - 1)].y) > 120
    elseif index == 3 then
        repeat
            _x, _y = self:getNewPosition()
        until dist(_x, _y, fishPositionTracker["pos" .. tostring(index - 1)].x, fishPositionTracker["pos" .. tostring(index - 1)].y) > 120
            and dist(_x, _y, fishPositionTracker["pos" .. tostring(index - 2)].x, fishPositionTracker["pos" .. tostring(index - 2)].y) > 120
    end

    local position = { x = _x, y = _y }
    fishPositionTracker["pos" .. tostring(index)].x = position.x
    fishPositionTracker["pos" .. tostring(index)].y = position.y

    self:moveTo(_x, _y)
    self.targetX, self.targetY = self.x, self.y
    self.anchorX, self.anchorY = self.x, self.y
    local fishImg = gfx.image.new(img)
    self:setImage(fishImg)
    self.startTimer = false
    self.playerDetected = false
    self.canLatch = false
    self.latched = false
    self.checkForRope = false
    self:add()
end

function Fish:update()
    if verletRope ~= nil then
        if not self.checkForRope then self.checkForRope = true end
    end

    if self.timer and verletRope == nil and self.checkForRope then
        self.checkForRope = false
        self.canLatch = false
        self.timer:remove()
        self.startTimer = false
    end

    if not self.latched and not self.canLatch then
        if self.playerDetected and verletRope ~= nil then
            if not self.startTimer then
                self.startTimer = true
                -- On timer end
                local function onTimerCallback()
                    -- Get nearby position for fish to move to
                    local updatedTargetX, updatedTargetY = self:updatePosition(true, self.x, self.y, self.anchorX,
                        self.anchorY)
                    self.targetX, self.targetY = updatedTargetX + self.x, updatedTargetY + self.y
                    self.timer = pd.timer.new(math.random(3000, 6000), onTimerCallback)
                    print("SETFFFDS")
                end
                -- Create timer
                self.timer = pd.timer.new(math.random(3000, 6000), onTimerCallback)
            end
        elseif not self.startTimer then
            self.startTimer = true
            local function onTimerCallback()
                self.targetX, self.targetY = self:updatePosition(false, nil, nil, self.anchorX, self.anchorY)
                self.timer = pd.timer.new(math.random(1500, 3500), onTimerCallback)
            end
            self.timer = pd.timer.new(math.random(1500, 3500), onTimerCallback)
        end

        -- Update position
        if self.x ~= self.targetX then
            local newX = pd.math.lerp(self.x, self.targetX, 0.1)
            self:moveTo(newX, self.y)
        end

        if self.y ~= self.targetY then
            local newY = pd.math.lerp(self.y, self.targetY, 0.1)
            self:moveTo(self.x, newY)
        end
    elseif self.latched then -- Follow the lure once latch onto hook
        if rod ~= nil then
            if rod.lineResistance <= 0 or self.y < -10 then
                rod:resetRod()
                self.latched = false
                self.startTimer = false
                if self.timer ~= nil then self.timer:remove() end
                return
            end
        end
        self:moveTo(verletRope.goalX, verletRope.goalY)
    end

    if verletRope ~= nil then
        if not self.playerDetected and self:playerNearby(self.x, self.y) then
            -- Start new timer
            self.startTimer = false
            self.timer:remove()
            self.playerDetected = true
        elseif self.playerDetected and self:checkCanLatch(self.x, self.y) then
            -- Start new timer
            if not self.canLatch then
                self.canLatch = true
                if self.startTimer then self.startTimer = false end
            end
            if not self.startTimer then
                self.startTimer = true
                self.timer:remove()

                local function onTimerCallback()
                    waitingForCatch = false
                    verletRope.latched = true
                    self.latched = true
                    self.timer:remove()
                    self.startTimer = false
                    Rod:changeDirection()
                    screenShake(500, 5)
                end
                self.timer = pd.timer.new(math.random(2000, 5000), onTimerCallback)
            end
        elseif self.canLatch and not self:checkCanLatch(self.x, self.y) then
            self.canLatch = false
            self.playerDetected = false
            self.startTimer = false
            self.timer:remove()
        elseif self.playerDetected and not self:playerNearby(self.x, self.y) then
            self.startTimer = false
            if self.timer ~= nil then self.timer:remove() end
            self.playerDetected = false
        end
    elseif self.playerDetected then
        self.startTimer = false
        if self.timer ~= nil then self.timer:remove() end
        self.canLatch = false
        self.playerDetected = false
    end
end

-- Get random position for fish
function Fish:getNewPosition()
    local _x, _y = math.min(math.random() + 0.1, 0.8) * 400, math.min(math.random() + 0.35, 0.9) * 180
    return _x, _y
end

-- Choose a random nearby position after timer ends, or move toward player if the lure is detected
function Fish:updatePosition(isLured, x, y, anchorX, anchorY)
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

-- Check distance for lure detection
function Fish:playerNearby(x, y)
    local dx = verletRope.goalX - x
    local dy = verletRope.goalY - y
    local distance = math.sqrt(dx * dx + dy * dy)

    return distance < 70
end

function Fish:checkCanLatch(x, y)
    if verletRope.latched then return end
    local dx = verletRope.goalX - x
    local dy = verletRope.goalY - y
    local distance = math.sqrt(dx * dx + dy * dy)

    return distance < 20
end
