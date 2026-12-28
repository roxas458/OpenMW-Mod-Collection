local self = require('openmw.self')
local types = require('openmw.types')

local interval, cooldown = 0.5, 5
local elapsed, blocked, remaining = 0, 0, 0
local previous
local function update(dt)
    remaining = math.max(0, remaining - dt)
    elapsed = elapsed + dt
    if elapsed < interval then return end
    local sample = elapsed
    elapsed = 0
    local pos = self.position
    local old = previous
    previous = pos
    local c = self.controls
    if not old or types.Actor.isDead(self) or not types.Actor.isOnGround(self) or c.sneak or math.abs(c.movement) < 0.5 then
        blocked = 0
        return
    end
    local dx, dy = pos.x - old.x, pos.y - old.y
    if dx * dx + dy * dy < 16 and math.abs(pos.z - old.z) < 8 then
        blocked = blocked + sample
    else
        blocked = 0
    end
    if blocked >= 1.5 and remaining == 0 then
        c.jump = true
        blocked = 0
        remaining = cooldown
    end
end
return { engineHandlers = { onUpdate = update } }
