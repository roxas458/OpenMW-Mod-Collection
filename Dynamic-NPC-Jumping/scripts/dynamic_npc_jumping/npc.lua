local self = require('openmw.self')
local Actor = require('openmw.types').Actor
local nearby = require('openmw.nearby')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local elapsed, blocked, cooldown = 0, 0, 0
local previous, previousCell
local anchor, attempts = nil, 0
local function ray(a,b)
    return nearby.castRay(a,b,{ignore=self.object})
end
local function clearLanding(pos)
    local forward = self.rotation:apply(util.vector3(0,1,0))
    local function point(d,h)
        return pos + util.vector3(forward.x*d,forward.y*d,h)
    end
    if not ray(point(0,24),point(72,24)).hit then return false end
    if ray(point(0,72),point(112,72)).hit then return false end
    if ray(point(0,128),point(112,128)).hit then return false end
    for _,d in ipairs({96,112,128}) do
        local ground = ray(point(d,64),point(d,-24))
        if not ground.hit or not ground.hitPos then return false end
        local dz = ground.hitPos.z-pos.z
        if dz < -24 or dz > 32 then return false end
        if ray(point(d,dz+8),point(d,dz+128)).hit then return false end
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
    cooldown = math.max(0,cooldown-dt)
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
    if blocked >= (inCombat() and 1 or 1.5) and cooldown==0 and attempts < 2 then
        blocked=0
        cooldown=2
        if clearLanding(pos) then
            anchor = anchor or pos
            attempts = attempts + 1
            c.jump=true
            cooldown=5
        end
    end
end
local failed = false
local function safeUpdate(dt)
    if failed then return end
    local ok, err = pcall(update, dt)
    if not ok then
        failed = true
        print('[Dynamic NPC Jumping] Disabled for actor: '..tostring(err))
    end
end
return {engineHandlers={onUpdate=safeUpdate}}
