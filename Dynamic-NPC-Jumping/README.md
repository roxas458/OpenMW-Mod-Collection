# Dynamic NPC Jumping 0.1.0

Experimental Lua prototype targeting OpenMW 0.51–0.52. Detects blocked forward movement and probes low obstacles, overhead clearance and landing surfaces. Running NPCs react sooner. Standard AI remains enabled.

## Installation
Add this directory as a data directory in OpenMW Launcher and enable DynamicNPCJumping.omwscripts. Use a separate test save.

## Limitations
Not runtime tested. Ray probes are heuristic, not a guarantee of safe landing. NPC physics or AI may ignore jump requests. Combat-specific AI is not implemented. Test both engine versions, low obstacles, walls, cliffs, swimming, running and ordinary AI. Check openmw.log for errors.
