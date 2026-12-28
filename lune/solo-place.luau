-- Usage: lune run solo-place. Play in Studio, K switches view, J changes angle.
-- Only this local preview starts with the observer camera.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local output = "build/solo-view.rbxl"
if not fs.isDir("build") then
	fs.writeDir("build")
end
local result = process.exec("rojo", { "build", "--output", output }, { stdio = "forward" })
assert(result.ok, "rojo build failed")
local place = roblox.deserializePlace(fs.readFile(output))
place:GetService("ReplicatedStorage").Client.SoloView:SetAttribute("StartInPreview", true)
fs.writeFile(output, roblox.serializePlace(place))
