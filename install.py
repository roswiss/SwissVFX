"""Install both Swiss editor plugins with local files only."""
import argparse
import hashlib
import os
from pathlib import Path
import sys
import tempfile

ROOT = Path(__file__).resolve().parent
NAMES = ("SwissLoop.lua", "SwissVFX.lua")


def default_dir():
    if sys.platform == "win32" and os.getenv("LOCALAPPDATA"):
        return Path(os.environ["LOCALAPPDATA"]) / "Roblox" / "Plugins"
    if sys.platform == "darwin":
        return Path.home() / "Documents" / "Roblox" / "Plugins"
    return None


def sources():
    result = {}
    for name in NAMES:
        data = (ROOT / "plugins" / name).read_bytes()
        text = data.decode("utf-8")
        if ":IsEdit()" not in text or name[:-4] not in text:
            raise ValueError(f"Unexpected plugin source in {name}")
        print(f"{name}  {hashlib.sha256(data).hexdigest()}")
        result[name] = data
    return result


def install(dest, files, mode):
    dest = dest.expanduser().resolve()
    if dest == (ROOT / "plugins").resolve():
        raise ValueError("Choose the Studio plugins directory, not the source directory.")
    pending = []
    print(f"Destination: {dest}")
    for name, data in files.items():
        target = dest / name
        if target.is_symlink() or (target.exists() and not target.is_file()):
            raise ValueError(f"Refusing to modify {target}")
        if target.exists():
            if target.read_bytes() != data:
                raise ValueError(f"Different file at {target}. Back it up outside Plugins first.")
            print(f"Installed: {name}")
        else:
            pending.append(name)
            print(f"Missing: {name}")
    if mode == "check":
        return 1 if pending else 0
    if mode == "dry-run":
        return 0
    if mode == "uninstall":
        for name in files:
            target = dest / name
            if name not in pending and target.read_bytes() == files[name]:
                target.unlink()
                print(f"Removed: {name}")
        return 0
    dest.mkdir(parents=True, exist_ok=True)
    created = []
    try:
        for name in pending:
            target = dest / name
            with target.open("xb") as out:
                created.append(target)
                out.write(files[name])
            if target.read_bytes() != files[name]:
                raise OSError(f"Verification failed: {name}")
            print(f"Installed: {name}")
    except Exception:
        for target in created:
            target.unlink(missing_ok=True)
        raise
    print("Reload local plugins or reopen Studio. Look for Swiss Loop and Swiss VFX under Plugins.")
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dir", type=Path, default=default_dir(), help="Roblox Studio local plugins folder")
    group = parser.add_mutually_exclusive_group()
    for key in ("dry-run", "check", "uninstall", "self-test"):
        group.add_argument("--" + key, dest="mode", action="store_const", const=key)
    args = parser.parse_args()
    files = sources()
    if args.mode == "self-test":
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp) / "Plugins"
            assert install(folder, files, "dry-run") == 0 and not folder.exists()
            install(folder, files, None)
            install(folder, files, None)
            if install(folder, files, "check") != 0:
                raise RuntimeError("Verification failed")
            (folder / NAMES[1]).write_bytes(b"custom")
            try:
                install(folder, files, "uninstall")
            except ValueError:
                assert (folder / NAMES[0]).exists() and (folder / NAMES[1]).read_bytes() == b"custom"
            else:
                raise RuntimeError("Conflict protection failed")
            (folder / NAMES[1]).write_bytes(files[NAMES[1]])
            install(folder, files, "uninstall")
            assert not list(folder.iterdir())
        print("Self-test passed")
        return 0
    if not args.dir:
        parser.error("Specify --dir for a custom Studio installation.")
    return install(args.dir, files, args.mode)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError) as exc:
        sys.exit(str(exc))
