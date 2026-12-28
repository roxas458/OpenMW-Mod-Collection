local self = require('openmw.self')
local Actor = require('openmw.types').Actor
local target = 'fargoth'
local clock, phase, count = 0, nil, 0
local disabled, failed = false, false
local function log(s) print('[DNJ TEST] '..s) end
local function restore()
    if disabled then
        self.controls.jump = false
        self:enableAI(true)
        disabled = false
    end
end
local function update(dt)
    if self.recordId ~= target or failed then return end
    if not self:isActive() or Actor.isDead(self.object) then
        restore()
        phase = nil
        return
    end
    clock = clock + dt
    if phase then
        self.controls.jump = false
        phase.peak = math.max(phase.peak,self.position.z-phase.z)
        phase.air = phase.air or not Actor.isOnGround(self.object)
        if clock-phase.start >= 2 then
            restore()
            log(string.format('RESULT %d peakZ=%.2f airborne=%s AI restored',count,phase.peak,tostring(phase.air)))
            phase = nil
        end
    elseif count < 3 and clock >= (count+1)*5 and Actor.isOnGround(self.object) then
        count = count+1
        self:enableAI(false)
        disabled = true
        self.controls.movement = 0
        self.controls.sideMovement = 0
        self.controls.sneak = false
        phase = {start=clock,z=self.position.z,peak=0,air=false}
        self.controls.jump = true
        log('REQUEST '..count..' AI disabled')
    end
end
return {engineHandlers={onUpdate=function(dt)
    local ok,err=pcall(update,dt)
    if not ok then
        failed=true
        pcall(restore)
        log(tostring(err))
    end
end}}
