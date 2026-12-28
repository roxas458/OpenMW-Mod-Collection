# Dynamic NPC Jumping 0.1.0

Experimental Lua prototype targeting OpenMW 0.51.0. Requests a jump when a grounded NPC attempts forward movement without making progress. Standard AI remains enabled. No custom assets.

## Installation
Add this directory as a data directory in OpenMW Launcher and enable DynamicNPCJumping.omwscripts. Test on a separate save.

## Status
Not runtime tested. NPC physics may ignore jump requests or standard AI may override controls. Obstacle and landing safety checks are not implemented. Do not use in a normal playthrough yet.

## Test
Observe a walking NPC blocked by a low obstacle, check openmw.log for Lua errors, verify jump animation and movement, and confirm ordinary AI remains functional. Disable the script after testing.
