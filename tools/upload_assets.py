#!/usr/bin/env python3
"""Upload Pixel Mines assets to Roblox with Open Cloud and write the ids
into src/shared/AssetIds.luau.

  assets/textures/*.png  -> Decal  -> AssetIds.textures[<name>]
  assets/images/*.png    -> Decal  -> AssetIds.images[<name>]
  assets/audio/*.ogg     -> Audio  -> AssetIds.sounds[<name>]
  assets/models/*.fbx    -> Model  -> AssetIds.models[<name>]   (Blender meshes)
  assets/skies/*.png     -> Decal  -> AssetIds.skies[<sky>_<Face>]

Configuration lives in tools/.env (gitignored, never committed):

  ROBLOX_API_KEY=...        Open Cloud key with asset:read + asset:write
  ROBLOX_CREATOR_ID=123     your user id, or a group id
  ROBLOX_CREATOR_TYPE=user  user | group

Usage:
  python3 tools/upload_assets.py            # upload what is new or changed
  python3 tools/upload_assets.py --dry-run  # list what would be uploaded
  python3 tools/upload_assets.py --only sounds

The script remembers a content hash per file in build/asset_cache.json, so
re-running only uploads files that changed. Only the Python standard library
is used. Roblox moderates every upload; audio may take a while to be
approved before it plays in game.

Docs: https://create.roblox.com/docs/cloud/guides/usage-assets
"""
from __future__ import annotations

import argparse
import hashlib
import json
import mimetypes
import os
import sys
import time
import urllib.error
import urllib.request
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ENV_FILE = ROOT / "tools" / ".env"
CACHE_FILE = ROOT / "build" / "asset_cache.json"
OUT_FILE = ROOT / "src" / "shared" / "AssetIds.luau"
API = "https://apis.roblox.com/assets/v1"

GROUPS = {
    # group: (folder, extension, assetType)
    "textures": ("assets/textures", ".png", "Decal"),
    "images": ("assets/images", ".png", "Decal"),
    "sounds": ("assets/audio", ".ogg", "Audio"),
    "models": ("assets/models", ".fbx", "Model"),
    "skies": ("assets/skies", ".png", "Decal"),
}
CONTENT_TYPES = {".fbx": "model/fbx", ".ogg": "audio/ogg", ".png": "image/png"}


def read_env_text(path: Path) -> str:
    # Editors and shells on Windows often save with a BOM: PowerShell 5.1
    # writes UTF-16 with `>` and UTF-8 with a BOM with `-Encoding utf8`.
    # Without this, the first key name is garbled and the API key is "missing".
    raw = path.read_bytes()
    if raw.startswith((b"\xff\xfe", b"\xfe\xff")):
        return raw.decode("utf-16")
    return raw.decode("utf-8-sig")


def load_env() -> dict[str, str]:
    env = dict(os.environ)
    if ENV_FILE.exists():
        for line in read_env_text(ENV_FILE).splitlines():
            line = line.strip()
            if line and not line.startswith("#") and "=" in line:
                key, value = line.split("=", 1)
                env.setdefault(key.strip(), value.strip().strip('"').strip("'"))
    return env


def request(method: str, url: str, key: str, body: bytes | None = None, content_type: str | None = None) -> dict:
    headers = {"x-api-key": key, "User-Agent": "pixel-mines-asset-uploader"}
    if content_type:
        headers["Content-Type"] = content_type
    for attempt in range(6):
        req = urllib.request.Request(url, data=body, method=method, headers=headers)
        try:
            with urllib.request.urlopen(req, timeout=60) as response:
                return json.loads(response.read() or b"{}")
        except urllib.error.HTTPError as err:
            detail = err.read().decode(errors="replace")
            if err.code == 429 or err.code >= 500:
                wait = 2**attempt
                print(f"  {err.code}, retrying in {wait}s")
                time.sleep(wait)
                continue
            raise SystemExit(f"{method} {url} failed: {err.code} {detail}") from None
    raise SystemExit(f"{method} {url}: too many retries")


def multipart(fields: dict[str, str], file_name: str, file_bytes: bytes) -> tuple[bytes, str]:
    boundary = uuid.uuid4().hex
    mime = CONTENT_TYPES.get(Path(file_name).suffix.lower()) or mimetypes.guess_type(file_name)[0] or "application/octet-stream"
    parts: list[bytes] = []
    for name, value in fields.items():
        parts.append(f'--{boundary}\r\nContent-Disposition: form-data; name="{name}"\r\n\r\n{value}\r\n'.encode())
    parts.append(
        f'--{boundary}\r\nContent-Disposition: form-data; name="fileContent"; filename="{file_name}"\r\n'
        f"Content-Type: {mime}\r\n\r\n".encode()
    )
    parts.append(file_bytes)
    parts.append(f"\r\n--{boundary}--\r\n".encode())
    return b"".join(parts), f"multipart/form-data; boundary={boundary}"


def upload(path: Path, asset_type: str, env: dict[str, str]) -> int:
    creator_key = "groupId" if env.get("ROBLOX_CREATOR_TYPE", "user").lower() == "group" else "userId"
    meta = {
        "assetType": asset_type,
        "displayName": f"PixelMines {path.stem}"[:50],
        "description": "Pixel Mines original asset",
        "creationContext": {"creator": {creator_key: env["ROBLOX_CREATOR_ID"]}},
    }
    body, content_type = multipart({"request": json.dumps(meta)}, path.name, path.read_bytes())
    operation = request("POST", f"{API}/assets", env["ROBLOX_API_KEY"], body, content_type)
    name = operation.get("path") or f"operations/{operation.get('operationId')}"
    for _ in range(60):
        if operation.get("done"):
            break
        time.sleep(2)
        operation = request("GET", f"{API}/{name}", env["ROBLOX_API_KEY"])
    if not operation.get("done"):
        raise SystemExit(f"{path.name}: operation {name} did not finish")
    if "error" in operation:
        raise SystemExit(f"{path.name}: {operation['error']}")
    return int(operation["response"]["assetId"])


def fetch(url: str, key: str | None = None) -> bytes:
    headers = {"User-Agent": "pixel-mines-asset-uploader"}
    if key:
        headers["x-api-key"] = key
    with urllib.request.urlopen(urllib.request.Request(url, headers=headers), timeout=30) as response:
        return response.read()


def decal_image_id(asset_id: int, key: str) -> int:
    """Textures and ImageLabels need an Image id, not a Decal id. Open Cloud
    normally answers a Decal upload with the Image id already; if the asset
    turns out to be a Decal wrapper (XML), follow it to the image inside.
    Needs the key's legacy-asset:manage scope; without it, keep the id."""
    try:
        info = json.loads(fetch(f"https://apis.roblox.com/asset-delivery-api/v1/assetId/{asset_id}", key))
        data = fetch(info["location"])
    except (urllib.error.URLError, KeyError, ValueError) as err:
        # Keeping a Decal id leaves Textures/ImageLabels blank in game.
        print(f"  warning: could not read asset {asset_id} ({err}); kept the Decal id. "
              "Give the key the legacy-asset:manage scope, or resolve it in Studio "
              "with InsertService:LoadAsset(id):FindFirstChildWhichIsA('Decal').Texture")
        return asset_id
    if data[:8] == b"\x89PNG\r\n\x1a\n":
        return asset_id  # already the image
    text = data.decode(errors="replace")
    for marker in ("rbxassetid://", "?id="):
        if marker in text:
            digits = "".join(ch for ch in text.split(marker, 1)[1][:20] if ch.isdigit())
            if digits:
                return int(digits)
    return asset_id


def write_luau(ids: dict[str, dict[str, int]]) -> None:
    lines = [
        "--!strict",
        "-- @generated by tools/upload_assets.py: maps asset keys (file names in",
        "-- assets/) to uploaded Roblox asset ids. Missing keys fall back to",
        "-- built-in materials, emoji icons and silence, so the game is fully",
        "-- playable before any upload. Do not edit by hand.",
        "",
        "return table.freeze({",
    ]
    for group in sorted(set(GROUPS) | set(ids)):
        entries = ids.get(group, {})
        if not entries:
            lines.append(f"\t{group} = {{}} :: {{ [string]: string }},")
            continue
        lines.append(f"\t{group} = {{")
        for name in sorted(entries):
            lines.append(f'\t\t["{name}"] = "rbxassetid://{entries[name]}",')
        lines.append("\t} :: { [string]: string },")
    lines += ["})", ""]
    OUT_FILE.write_text("\n".join(lines), encoding="utf-8", newline="\n")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--only", choices=sorted(GROUPS))
    args = parser.parse_args()

    env = load_env()
    cache: dict = json.loads(CACHE_FILE.read_text(encoding="utf-8")) if CACHE_FILE.exists() else {}
    todo: list[tuple[str, Path, str, str]] = []
    for group, (folder, ext, asset_type) in GROUPS.items():
        if args.only and group != args.only:
            continue
        for path in sorted((ROOT / folder).glob(f"*{ext}")):
            digest = hashlib.sha256(path.read_bytes()).hexdigest()
            entry = cache.get(group, {}).get(path.stem)
            if not entry or entry.get("sha") != digest:
                todo.append((group, path, asset_type, digest))

    print(f"{len(todo)} file(s) to upload")
    if args.dry_run:
        for group, path, asset_type, _ in todo:
            print(f"  {group:8s} {asset_type:5s} {path.relative_to(ROOT)}")
        return
    missing = [k for k in ("ROBLOX_API_KEY", "ROBLOX_CREATOR_ID") if not env.get(k)]
    if todo and missing:
        sys.exit(f"Set {', '.join(missing)} in {ENV_FILE.relative_to(ROOT)} (see the docstring).")

    CACHE_FILE.parent.mkdir(parents=True, exist_ok=True)
    for i, (group, path, asset_type, digest) in enumerate(todo, 1):
        print(f"[{i}/{len(todo)}] {path.relative_to(ROOT)}", flush=True)
        asset_id = upload(path, asset_type, env)
        if asset_type == "Decal":
            asset_id = decal_image_id(asset_id, env["ROBLOX_API_KEY"])
        cache.setdefault(group, {})[path.stem] = {"sha": digest, "id": asset_id}
        CACHE_FILE.write_text(json.dumps(cache, indent=1, sort_keys=True), encoding="utf-8")  # save progress as we go

    ids = {group: {name: entry["id"] for name, entry in entries.items()} for group, entries in cache.items()}
    write_luau(ids)
    print(f"wrote {OUT_FILE.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
