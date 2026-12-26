#!/usr/bin/env python3
"""Zip one addon and upload it to CurseForge.

    python3 scripts/release.py JPlayBags-v1.8.1 [--dry-run]

The tag is <addon folder>-v<version> and must match the ## Version line in the
addon's .toc. The upload needs the CF_API_TOKEN environment variable and the
project ID in curseforge.json. --dry-run only builds the zip.
"""
import json, os, re, sys, urllib.error, urllib.request, uuid, zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
API = "https://wow.curseforge.com/api"


def fail(message):
    sys.exit(f"release: {message}")


def toc_field(toc, name):
    found = re.search(rf"^## {name}:\s*(.+?)\s*$", toc, re.M)
    return found.group(1) if found else fail(f"the .toc has no ## {name} line")


def client_version(interface):
    n = int(interface)  # 16001 -> 1.60.1
    return f"{n // 10000}.{n // 100 % 100}.{n % 100}"


def changelog(addon, version):
    path = ROOT / addon / "CHANGELOG.md"
    text = path.read_text(encoding="utf-8") if path.exists() else ""
    found = re.search(rf"^## {re.escape(version)}\s*$(.*?)(?=^## |\Z)", text, re.M | re.S)
    if not found or not found.group(1).strip():
        fail(f"add a '## {version}' section to {addon}/CHANGELOG.md")
    return found.group(1).strip()


def build(addon, version):
    out = ROOT / "dist" / f"{addon}-{version}.zip"
    out.parent.mkdir(exist_ok=True)
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        for path in sorted((ROOT / addon).rglob("*")):
            if path.is_file() and not path.name.startswith("."):
                z.write(path, path.relative_to(ROOT).as_posix())
    return out


def call(url, token, data=None, content_type=None):
    headers = {"X-Api-Token": token, "User-Agent": "jplaywow-addons release"}
    if content_type:
        headers["Content-Type"] = content_type
    try:
        with urllib.request.urlopen(urllib.request.Request(url, data, headers), timeout=60) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        fail(f"CurseForge answered {e.code}: {e.read().decode(errors='replace')[:500]}")


def upload(zip_path, project, metadata, token):
    boundary = uuid.uuid4().hex
    body = b"".join([
        f'--{boundary}\r\nContent-Disposition: form-data; name="metadata"\r\n\r\n'.encode(),
        json.dumps(metadata).encode(),
        f'\r\n--{boundary}\r\nContent-Disposition: form-data; name="file"; filename="{zip_path.name}"\r\n'
        f"Content-Type: application/zip\r\n\r\n".encode(),
        zip_path.read_bytes(),
        f"\r\n--{boundary}--\r\n".encode(),
    ])
    return call(f"{API}/projects/{project}/upload-file", token, body, f"multipart/form-data; boundary={boundary}")


def main():
    args = [a for a in sys.argv[1:] if a != "--dry-run"]
    found = re.fullmatch(r"(\w+)-v(\d+\.\d+\.\d+)", args[0]) if len(args) == 1 else None
    if not found:
        fail("give a tag such as JPlayBags-v1.8.1")
    addon, version = found.groups()
    config = json.loads((ROOT / "curseforge.json").read_text(encoding="utf-8"))
    if addon not in config:
        fail(f"{addon} is not listed in curseforge.json")
    entry = config[addon]
    toc = (ROOT / addon / f"{addon}.toc").read_text(encoding="utf-8")
    if toc_field(toc, "Version") != version:
        fail(f"the tag says {version} but {addon}.toc says {toc_field(toc, 'Version')}")
    notes = changelog(addon, version)
    zip_path = build(addon, version)
    print(f"built {zip_path.relative_to(ROOT)}")
    if "--dry-run" in sys.argv:
        return

    token = os.environ.get("CF_API_TOKEN") or fail("CF_API_TOKEN is not set")
    project = entry.get("projectId") or fail(f"set the projectId of {addon} in curseforge.json")
    wanted = [client_version(i) for i in toc_field(toc, "Interface").split(",")]
    known = call(f"{API}/game/versions", token)
    ids = [v["id"] for v in known if v["name"] in wanted]
    missing = set(wanted) - {v["name"] for v in known}
    if missing:
        fail(f"CurseForge has no game version {', '.join(sorted(missing))}")
    metadata = {
        "displayName": f"{addon} {version}",
        "changelog": notes,
        "changelogType": "markdown",
        "gameVersions": ids,
        "releaseType": entry.get("releaseType", "beta"),
    }
    if entry.get("requires"):
        metadata["relations"] = {"projects": [{"slug": s, "type": "requiredDependency"} for s in entry["requires"]]}
    print(f"uploaded as file {upload(zip_path, project, metadata, token)['id']}")


if __name__ == "__main__":
    main()
