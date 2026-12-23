#!/usr/bin/env python3
"""Install/update the shared Godot area camera. --check returns 1 for pending updates."""
import argparse
import hashlib
import json
from pathlib import Path
from tempfile import NamedTemporaryFile


def reject_links(path):
    for part in [*reversed(path.parents), path]:
        if part.is_symlink():
            raise ValueError(f"Refusing symlink: {part}")


def read(path):
    reject_links(path)
    return path.read_bytes() if path.exists() else None


def write(path, previous, content):
    reject_links(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    with NamedTemporaryFile(dir=path.parent, delete=False) as stream:
        temp = Path(stream.name)
    try:
        temp.write_bytes(content)
        temp.chmod(0o644)
        if read(path) != previous:
            raise ValueError(f"Changed during sync: {path}")
        temp.replace(path)
    finally:
        temp.unlink(missing_ok=True)


def sync(project, check):
    addon = Path("addons/area_camera")
    source = Path(__file__).resolve().parent / addon
    target = project / addon
    reject_links(source)
    reject_links(project / "project.godot")
    if not (project / "project.godot").is_file() or source == target.resolve():
        raise ValueError("Choose a separate Godot project containing project.godot")
    manifest = target / ".area_camera_sync.json"
    original = read(manifest)
    previous = json.loads(original) if original is not None else {}
    if not isinstance(previous, dict) or not all(
        isinstance(v, str) and len(v) == 64 for v in previous.values()
    ):
        raise ValueError(f"Invalid manifest: {manifest}")

    # Preflight the entire install. Ignore files no longer shipped by the module.
    files, pending = {}, []
    for path in sorted(source.rglob("*")):
        rel = path.relative_to(source)
        if any(p.startswith(".") for p in rel.parts):
            continue
        reject_links(path)
        if path.suffix != ".gd" or not path.is_file():
            continue
        data = path.read_bytes()
        key = rel.as_posix()
        files[key] = hashlib.sha256(data).hexdigest()
        current = read(target / rel)
        if current == data:
            continue
        if current is not None and hashlib.sha256(current).hexdigest() != previous.get(key):
            raise ValueError(f"Local changes, merge manually: {target / rel}")
        pending.append((target / rel, current, data))
    if not files:
        raise ValueError(f"No scripts in {source}")
    if files != previous:
        pending.append((manifest, original, (json.dumps(files, indent=2) + "\n").encode()))
    for path, old, new in pending:
        if not check:
            write(path, old, new)
        print("Pending" if check else "Updated", path)
    if not pending:
        print(f"Up to date: {target}")
    return int(check and bool(pending))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path, help="Godot project directory")
    parser.add_argument("--check", action="store_true", help="report changes without writing")
    args = parser.parse_args()
    try:
        raise SystemExit(sync(args.project.expanduser().absolute(), args.check))
    except (OSError, ValueError) as error:
        parser.error(str(error))
