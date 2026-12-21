-- Run once in the Studio Command Bar in an empty, unsaved test place.
-- This creates one demonstration part and two editable tracks. It never publishes.
assert(game:GetService("RunService"):IsEdit() and game.PlaceId == 0, "Use a blank local place")
local loop = assert(_G.SwissLoop, "Load Swiss Loop first")
local fx = assert(_G.SwissVFX, "Load Swiss VFX first")
assert(not loop.current() and not fx.swiss.session, "Stop the current preview first")
local name = "SwissDemoBeacon"
local library = game:GetService("ServerStorage"):FindFirstChild("SwissVFX")
assert(not workspace:FindFirstChild(name) and not (library and library:FindFirstChild(name)), "Demo already exists")
local part = Instance.new("Part")
part.Name = name
part.Anchored = true
part.Position = Vector3.new(0, 5, 0)
part.Size = Vector3.new(3, 1, 3)
part.Color = Color3.fromRGB(24, 48, 84)
part.Parent = workspace
local ok, message = pcall(fx.swiss.apply, part, nil, {
    {
        name = "Pulse", kind = "ParticleEmitter", times = {0, 1}, count = 18,
        texture = "rbxasset://textures/particles/sparkles_main.dds",
        color = "#60F6FF", tint = "#9882FF", spread = 65, speed = 5,
        offset = {0, 0.6, 0}, lifetime = 0.7, size = 0.7, rate = 0, duration = 0,
    },
    {
        name = "Column", kind = "Beam", times = {0, 1}, duration = 0.35,
        offset = {0, 0.5, 0}, finish = {0, 3.5, 0}, color = "#77FFE1",
    },
})
if not ok then
    part:Destroy()
    error(message)
end
loop.widget.Enabled = true
fx.gui.Enabled = true
fx.execute("vfx_sync", {target = name, seconds = 2})
game:GetService("Selection"):Set({part})
print("Press F in the viewport to focus the beacon, then press Start in Swiss VFX.")
