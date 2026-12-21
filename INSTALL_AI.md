# Installing SwissVFX as an AI agent

## 1. Inspect the destination

Read [AGENTS.md](AGENTS.md). Use a fresh checkout of this repository. No other repository or Moon Animator installation is required. Obtain the local Plugins folder from Roblox Studio if the user has a custom installation. Do not replace an existing plugin or interrupt a running session.

```sh
git clone https://github.com/roswiss/SwissVFX.git
cd SwissVFX
python --version
python install.py --self-test
python install.py --dry-run
```

Python 3.10+ uses only the standard library. Substitute `python3` on macOS or `py -3` on Windows if necessary. The self-test writes only to a temporary folder. Inspect the two SHA-256 hashes and the proposed destination.

## 2. Install both local plugins

```sh
python install.py
python install.py --check
```

For a custom location append `--dir "/absolute/path/to/Plugins"` to each install, check or uninstall command. The installer refuses conflicting files. A repeated install skips identical files. For updates, back up the previous pair outside Plugins, verify the backup, and move the old files only with permission.

Without Python, copy **only** [SwissLoop.lua](plugins/SwissLoop.lua) and [SwissVFX.lua](plugins/SwissVFX.lua) to the same local Plugins folder. Typical destinations are `%LOCALAPPDATA%\Roblox\Plugins` on Windows and `~/Documents/Roblox/Plugins` on macOS. Do not put scripts in the game's hierarchy. Reload local plugins or reopen Studio after saving work.

## 3. Verify in Edit mode

Check for both toolbar buttons. They open separate panels. In a new unsaved place use [the sample](examples/Pulse.luau) as described in the [quick start](README.md). The sample checks for active previews and refuses a saved online place or duplicate beacon. If the Command Bar cannot see the plugin globals, reload both plugins in the same Studio session and use the panel workflow. Keep client and server test consoles separate from the editor.

For an animation check, select a rig with a compatible Animator and a native clip. Load it in Swiss Loop, check two cycles, pause halfway, resume and stop. Confirm that the pose is restored and the source object still exists. Report missing permissions instead of uploading another copy.

## 4. Troubleshoot or remove

- Missing toolbar buttons usually mean the wrong local folder, Play mode or a plugin load error. Check Studio Output.
- If an asset ID fails, check ownership and rig compatibility. A native KeyframeSequence stored under the rig works without an uploaded ID.
- **Create Moon** is optional. It requires a compatible Moon Animator exposing its editor API, a closed timeline and the expected `ServerStorage.MoonAnimator2Saves` and `ReplicatedStorage.MoonClips` folders. Native playback needs neither folder.
- To remove this exact version use `python install.py --uninstall`. Modified files are protected. Authored data in saved places is unaffected.

## Optional automated checks

Node.js 22+ and npm are only needed for the Luau test harness. Run `npm ci --ignore-scripts` followed by `npm test`. It compiles the plugins and runs the sample against simulated services. It cannot verify pixels, live Studio plugin permissions, actual playback or Moon Animator compatibility.
