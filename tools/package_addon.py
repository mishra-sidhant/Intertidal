"""Build dist/intertidal-addon.zip from the runtime folder using Python 3."""
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo


def main():
    project = Path(__file__).resolve().parents[1]
    runtime = project / "addons" / "intertidal"
    if (runtime / "LICENSE").read_bytes() != (project / "LICENSE").read_bytes():
        raise SystemExit("The runtime LICENSE must match the repository LICENSE.")
    if not (runtime / "THIRD_PARTY.txt").read_text(encoding="utf-8").strip():
        raise SystemExit("The addon archive needs its third-party notices.")
    destination = project / "dist" / "intertidal-addon.zip"
    destination.parent.mkdir(exist_ok=True)
    (destination.parent / ".gdignore").touch()
    temporary = destination.with_suffix(".tmp")
    with ZipFile(temporary, "w") as archive:
        for path in sorted(runtime.rglob("*")):
            if not path.is_file() or any(part.startswith(".") for part in path.relative_to(runtime).parts):
                continue
            entry = ZipInfo(path.relative_to(project).as_posix(), date_time=(1980, 1, 1, 0, 0, 0))
            entry.create_system = 3
            entry.external_attr = 0o100644 << 16
            archive.writestr(entry, path.read_bytes(), compress_type=ZIP_DEFLATED)
    temporary.replace(destination)
    print(f"{destination} ({destination.stat().st_size / 1048576:.1f} MiB)")


if __name__ == "__main__":
    main()
