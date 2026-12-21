# SwissVFX

Two local Roblox Studio plugins for rehearsing motion and building timed effects in **Edit mode**. Use a blank place or a project you control. No account keys, external server or particular place ID are required.

| Plugin | What it does |
| --- | --- |
| Swiss Loop | Pins a target, previews native animation clips or IDs, changes speed, loops, pauses, scrubs and restores the pose on stop. |
| Swiss VFX | Adds a timeline to Swiss Loop. Bind particles, beams, trails and lights to a target, time bursts, inspect budgets and export tracks. |

**Do I need Moon Animator?** No. Use a native `KeyframeSequence`, `CurveAnimation`, `Animation` or an animation ID available to your experience. Effects can run on their own. The optional **Create Moon** action requires a compatible, separately installed Moon Animator. Neither its code nor an MCP server is bundled.

## Install

Use [the AI and manual installation guide](INSTALL_AI.md). With Python 3.10+ and Studio on Windows or macOS, run these commands from the repository root.

```sh
python install.py --dry-run
python install.py
python install.py --check
```

Reload local plugins after saving your work. Open **Plugins → Swiss Loop** and **Swiss VFX**. The panels start closed. No Python process needs to remain running.

## Try a two-second pulse

1. Create an empty, local, unsaved place in Edit mode. Read [Pulse.luau](examples/Pulse.luau), then run it once in the Studio Command Bar. It creates a beacon and two editable tracks.
2. Press **F** in the viewport and **Start** in Swiss VFX. Look for a cyan beam and a violet particle burst each second. Pause, scrub, resume and stop. Start again to check that the effect does not double.
3. The beacon and timeline are authored data. Stop removes preview objects. Discard the test place to remove the entire example.

## Work on your own rig

1. Choose a uniquely named Model in Workspace. In Swiss Loop press **Select**. Keep target and clip names unique and avoid dots in object names used in paths.
2. For animation, use a compatible rig with an Animator. Select a native clip in Explorer and click **Load clip**, or enter its authorized asset ID. Put clips under the rig for automatic discovery. Close any other editor controlling the pose.
3. For effects alone, select a Part, turn **Animation** off and leave **VFX** on. Leave duration empty for the clip length or the default two seconds. Duration accepts 0.05–600 seconds and speed accepts 0.05–4.
4. Select a disabled ParticleEmitter on an attachment under the target. Click **+ Selection** in Swiss VFX. Select an attachment, bone or part on the target and press **Bind**. Enter event times in seconds, for example `0, 0.5, 1.25`. Use a decimal point. Check the timeline at normal speed.
5. Stop before changing targets. Each preview uses temporary objects. Already enabled emitters can run independently. For raw emitters outside the track editor use `EmitDelay`, `EmitDuration` and `EmitCount` attributes. A zero duration gives a single burst.

## Storage and integration

Tracks live under `ServerStorage/SwissVFX/<target>/<clip>` or `Free Preview`. Save the place to keep them. The optional export copies data into `ReplicatedStorage/SwissVFXExport`. A repeat export can replace a previous export from that timeline. Check missing texture IDs and confirm the destination first. Your game supplies its own runtime player. The plugins do not publish a place, upload assets or run in Play mode.

For scripting, see [AGENTS.md](AGENTS.md). The [test harness](tests/editor.mjs) checks plugin initialization and APIs using simulated Studio services. Always verify actual motion, rendering and asset permissions in Studio.
