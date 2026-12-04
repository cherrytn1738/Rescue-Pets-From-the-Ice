-- ClientMain: starts the client systems that are modules (the windows and the HUD start themselves).
local IceBlocks = require(script.Parent.IceBlocks)
local RescueMoment = require(script.Parent.RescueMoment)
local RescueReveal = require(script.Parent.RescueReveal)
local ToolFX = require(script.Parent.ToolFX)

IceBlocks.Start() -- every plot's ice block, drawn from the server's attributes
RescueReveal.Start() -- your rescue's cutscene: the ice shatters, the creature is revealed with "1 in X"
RescueMoment.Start() -- your rescues: the banner, the creature running to you; new layers; announcements
ToolFX.Start() -- the tools' extras on every player's tool, and your new tool's banner and flash

print("[Client] started")
