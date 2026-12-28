local self = require('openmw.self')
local types = require('openmw.types')
local Actor = types.Actor
local nearby = require('openmw.nearby')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local elapsed, blocked, cooldown = 0, 0, 0
local previous, previousCell
local flight, disabled
local function restore()
    if disabled then
        self:enableAI(true)
        disabled = false
        self.controls.jump = false
    end
    flight = nil
end
local anchor, attempts = nil, 0
local function ray(a,b)
    return nearby.castRay(a,b,{ignore=self.object})
end
local function jumpBudget()
    local fatigue = Actor.stats.dynamic.fatigue(self.object)
    local ratio = fatigue.current / math.max(1, fatigue.base)
    if ratio < 0.25 then return nil end
    local skill = types.NPC.stats.skills.acrobatics(self.object).modified
    local capacity = Actor.getCapacity(self.object)
    if capacity <= 0 or Actor.getEncumbrance(self.object) >= capacity then return nil end
    return math.min(48, 16 + math.max(0,math.min(100,skill))*0.32) * math.min(1,ratio)
end
local function clearLanding(pos, budget)
    local forward = self.rotation * util.vector3(0,1,0)
    local len = math.sqrt(forward.x^2+forward.y^2)
    if len < 0.01 then return false end
    local x,y = forward.x/len,forward.y/len
    local function point(d,h,w)
        w=w or 0
        return pos + util.vector3(x*d-y*w,y*d+x*w,h)
    end
    local obstacle = ray(point(0,12),point(64,12))
    if not obstacle.hit then return false end
    if obstacle.hitObject and Actor.objectIsInstance(obstacle.hitObject) then return false end
    for _,actor in ipairs(nearby.actors) do
        if actor ~= self.object then
            local delta = actor.position-pos
            local along = delta.x*x+delta.y*y
            local side = -delta.x*y+delta.y*x
            if along > 0 and along < 160 and math.abs(side)<40 and math.abs(delta.z)<128 then return false end
        end
    end
    if ray(point(0,budget),point(80,budget)).hit then return false end
    for _,w in ipairs({-16,0,16}) do
        if ray(point(0,96,w),point(112,96,w)).hit then return false end
        for _,d in ipairs({80,112,144,176}) do
            local ground = ray(point(d,64,w),point(d,-24,w))
            if not ground.hit or not ground.hitPos then return false end
            local dz = ground.hitPos.z-pos.z
            if dz < -24 or dz > budget then return false end
            if ray(point(d,dz+8,w),point(d,dz+128,w)).hit then return false end
        end
    end
    return true
end
local function inCombat()
    return I.AI and I.AI.getActivePackage and (function()
        local package = I.AI.getActivePackage()
        return package and package.type == 'Combat'
    end)()
end
local function update(dt)
    if dt <= 0 then return end
    cooldown = math.max(0,cooldown-dt)
    if flight then
        flight.time = flight.time + dt
        if not self:isActive() or Actor.isDead(self.object) or self.cell ~= flight.cell or Actor.isSwimming(self.object) then
            restore()
            return
        end
        local c = self.controls
        c.jump = false
        c.movement = flight.movement
        c.sideMovement = 0
        c.run = flight.run
        c.yawChange = 0
        local grounded = Actor.isOnGround(self.object)
        flight.air = flight.air or not grounded
        if (flight.air and grounded) or (not flight.air and flight.time >= 0.4) or flight.time >= 3 then
            print('[Dynamic NPC Jumping] Jump finished; airborne='..tostring(flight.air))
            restore()
            previous, previousCell, blocked = nil, nil, 0
        end
        return
    end
    elapsed = elapsed+dt
    if elapsed < 0.5 then return end
    local sample = math.min(elapsed,0.5)
    elapsed = 0
    if not self:isActive() then
        previous, previousCell, blocked = nil, nil, 0
        return
    end
    local pos, cell = self.position,self.cell
    local old, oldCell = previous,previousCell
    previous,previousCell = pos,cell
    if oldCell ~= cell then
        anchor, attempts, blocked = nil, 0, 0
    end
    if anchor and ((pos.x-anchor.x)^2 + (pos.y-anchor.y)^2) > 9216 then
        anchor, attempts = nil, 0
    end
    local c = self.controls
    if not old or oldCell ~= cell or Actor.isDead(self.object)
        or (Actor.canMove and not Actor.canMove(self.object))
        or not Actor.isOnGround(self.object) or Actor.isSwimming(self.object)
        or c.sneak or c.movement < 0.5 or math.abs(c.sideMovement)>0.25 then
        blocked=0
        return
    end
    local dx,dy=pos.x-old.x,pos.y-old.y
    if dx*dx+dy*dy<16 and math.abs(pos.z-old.z)<8 then
        blocked=blocked+sample
    else
        blocked=0
    end
    if blocked >= (inCombat() and 0.75 or 1.5) and cooldown==0 and attempts < 2 then
        blocked=0
        cooldown=2
        local budget = jumpBudget()
        if budget and clearLanding(pos,budget) then
            anchor = anchor or pos
            attempts = attempts + 1
            flight = {time=0,air=false,cell=cell,movement=c.movement,run=c.run}
            disabled = true
            self:enableAI(false)
            c.movement = flight.movement
            c.sideMovement = 0
            c.run = flight.run
            c.jump = true
            print('[Dynamic NPC Jumping] Native forward jump requested')
            cooldown=5
        end
    end
end
local failed = false
local function safeUpdate(dt)
    if failed then
        if disabled then pcall(restore) end
        return
    end
    local ok, err = pcall(update, dt)
    if not ok then
        failed = true
        local restored, restoreError = pcall(restore)
        if not restored then print('[Dynamic NPC Jumping] AI restore error: '..tostring(restoreError)) end
        print('[Dynamic NPC Jumping] Disabled for actor: '..tostring(err))
    end
end
local function reset()
    if disabled then
        local ok, err = pcall(restore)
        if not ok then print('[Dynamic NPC Jumping] Cleanup: '..tostring(err)) end
    end
    previous, previousCell, blocked = nil, nil, 0
    anchor, attempts, elapsed, cooldown = nil, 0, 0, 5
end
return {engineHandlers={
    onUpdate=safeUpdate,
    onInactive=reset,
    onActive=reset,
    onTeleported=reset,
    onSave=function() return {ownedAI=disabled == true} end,
    onLoad=function(data)
        disabled = data and data.ownedAI == true
        reset()
    end
}}
