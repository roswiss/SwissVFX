# Agent instructions for SwissVFX

## Scope

Work with the two local Studio plugins in [plugins](plugins/). Read [INSTALL_AI.md](INSTALL_AI.md) before installation. No game repository, project-specific bridge, cloud credentials or Moon Animator license is needed for normal playback or effect design. Never install an external animation editor on the user's behalf without permission.

## Start safely

1. Identify the intended Studio instance, place and exact target. Stay in Edit mode. Use a fresh local test place for the first run.
2. Read the current selection, active preview and existing tracks. Do not stop someone else's preview, overwrite a clip, edit an unrelated rig or publish a place.
3. Use the panels or a trusted Studio Command Bar in the same editor context. First check that both globals exist. A separate MCP service is optional. The repository does not expose a network listener.
4. Prefer a native clip under the target. Use a unique target name and distinct clip and track names. Keep source effects disabled. Use only textures authorized for the destination.

## Read-only check

```lua
local loop = assert(_G.SwissLoop, "Open Swiss Loop in Edit mode")
local fx = assert(_G.SwissVFX, "Load Swiss VFX in the same editor")
print(loop.settings().target, loop.current() ~= nil)
print(fx.execute("vfx_status", {}))
```

## Author and test

Read [examples/Pulse.luau](examples/Pulse.luau) for a complete effects-only recipe. For native animation on a prepared rig, adapt the following names after inspection. Each call changes editor state. Run it only when the previous preview is stopped.

```lua
local loop, fx = _G.SwissLoop, _G.SwissVFX
assert(game:GetService("RunService"):IsEdit() and not loop.current() and not fx.swiss.session)
local rig = assert(workspace:FindFirstChild("Robot"))
local clip = assert(rig:FindFirstChild("RobotIdle"))
assert(clip:IsA("AnimationClip") or clip:IsA("Animation"))
loop.pin(rig)
loop.clip(clip)
loop.configure({animation=true, vfx=true, seconds=0, speed=1})
assert(loop.play(false), loop.ui.Status.Text)
```

Wait for the track to load before using `_G.SwissLoop.seek(0.5)`. Seeking pauses playback. Inspect `_G.SwissLoop.current().paused` before toggling `_G.SwissLoop.pause()`. Finish with `_G.SwissLoop.stop()`. For a path-based selection use `fx.execute("vfx_sync", {target="Robot", clip="RobotIdle"})` with unique names. Omitting the clip selects the free VFX timeline.

Check `fx.swiss.budget(rig, clip, {seconds=2})` against the actual duration. Inspect the first frame, an event, the loop seam, pause, resume, stop and replay. Check attachments while moving. Avoid duplicate bursts, persistent lights, orphaned preview objects and hidden or unlicensed textures.

Only after export approval use `fx.execute("vfx_export", {})` on the selected timeline. Inspect the returned data and missing texture IDs. Specify exactly what was saved locally, what remains in the editor and which checks were simulated.

## Maintenance

Keep the plugins self-contained, generic and in English. Use `python install.py --self-test`, then `npm ci --ignore-scripts` and `npm test`. Test changes in Studio before claiming visual verification. Never commit a place, a local plugin folder, licensed third-party plugin source, credentials or session data.
