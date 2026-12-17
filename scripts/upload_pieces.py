#!/usr/bin/env python3
"""Upload piece FBX files to Roblox as Model assets (Open Cloud Assets API).

Walks art/out/<family>/*.fbx (piece id = file stem, must be listed in art/out/pieces.json),
hashes each file, compares with art/out/uploads.json (pieceId -> {assetId, sha256}) and uploads
only new or changed pieces. Then rewrites uploads.json and src/shared/furniture/PieceAssets.luau.

Usage:
  python3 -I scripts/upload_pieces.py --dry-run          list what would upload, no network
  python3 -I scripts/upload_pieces.py --only a,b         only these piece ids
  python3 -I scripts/upload_pieces.py --limit 10         at most 10 uploads this run
  python3 -I scripts/upload_pieces.py --self-test        check the multipart builder, no network

Settings: groupId in scripts/upload_config.json (not secret). ROBLOX_API_KEY env var, optional:
leave it unset when the key is a network secret for apis.roblox.com (the cloud proxy adds the
x-api-key header). Standard library only.
Exit codes: 0 ok, 1 some uploads failed, 2 setup error.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import sys
import time
import urllib.error
import urllib.request
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "art" / "out"
PIECES_JSON = OUT / "pieces.json"
UPLOADS_JSON = OUT / "uploads.json"
CONFIG = ROOT / "scripts" / "upload_config.json"
LUAU = ROOT / "src" / "shared" / "furniture" / "PieceAssets.luau"
API = os.environ.get("ROMODEL_OPEN_CLOUD_BASE", "https://apis.roblox.com")
POLL_SECONDS = 2
POLL_LIMIT = 90
MAX_RETRIES = 6


class SetupError(Exception):
    pass


def log(msg: str) -> None:
    print(msg, file=sys.stderr, flush=True)


def sha256_of(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def known_piece_ids() -> set[str]:
    data = json.loads(PIECES_JSON.read_text())
    return {p["id"] for p in data["pieces"]}


def find_files() -> dict[str, Path]:
    """pieceId -> fbx path, only for ids listed in pieces.json."""
    known = known_piece_ids()
    found: dict[str, Path] = {}
    for path in sorted(OUT.glob("*/*.fbx")):
        if path.stem in known:
            found[path.stem] = path
    return found


def load_uploads() -> dict[str, dict]:
    if UPLOADS_JSON.exists():
        return json.loads(UPLOADS_JSON.read_text())
    return {}


def plan(files: dict[str, Path], uploads: dict[str, dict], only: list[str] | None, limit: int | None):
    """Return list of (pieceId, path, sha, action) where action is new or changed."""
    todo = []
    for pid in sorted(files):
        if only is not None and pid not in only:
            continue
        sha = sha256_of(files[pid])
        prev = uploads.get(pid)
        if prev is None or not prev.get("assetId"):
            todo.append((pid, files[pid], sha, "new"))
        elif prev.get("sha256") != sha:
            todo.append((pid, files[pid], sha, "changed"))
    if limit is not None:
        todo = todo[:limit]
    return todo


# ---------- http ----------


def multipart(fields: list[tuple[str, str, str | None, str, bytes]]) -> tuple[bytes, str]:
    """fields: (name, filename or None, content type, ..., data). Returns body and content type."""
    boundary = "romodel" + uuid.uuid4().hex
    body = b""
    for name, filename, ctype, _unused, data in fields:
        disp = f'form-data; name="{name}"'
        if filename:
            disp += f'; filename="{filename}"'
        body += f"--{boundary}\r\nContent-Disposition: {disp}\r\nContent-Type: {ctype}\r\n\r\n".encode()
        body += data + b"\r\n"
    body += f"--{boundary}--\r\n".encode()
    return body, f"multipart/form-data; boundary={boundary}"


def call(method: str, url: str, body: bytes | None = None, content_type: str | None = None):
    """One request with 429 backoff. Returns (status, parsed json or None)."""
    headers = {}
    if content_type:
        headers["Content-Type"] = content_type
    key = os.environ.get("ROBLOX_API_KEY")
    if key:
        headers["x-api-key"] = key
    for attempt in range(MAX_RETRIES):
        req = urllib.request.Request(url, data=body, method=method, headers=headers)
        try:
            with urllib.request.urlopen(req, timeout=120) as resp:
                raw = resp.read()
                return resp.status, (json.loads(raw) if raw else None)
        except urllib.error.HTTPError as e:
            raw = e.read()
            if e.code == 429 and attempt < MAX_RETRIES - 1:
                wait = e.headers.get("Retry-After")
                delay = float(wait) if wait and wait.replace(".", "", 1).isdigit() else 2.0 * (attempt + 1)
                log(f"  rate limited, waiting {delay:.0f}s")
                time.sleep(delay)
                continue
            try:
                parsed = json.loads(raw)
            except ValueError:
                parsed = {"raw": raw[:300].decode("utf-8", "replace")}
            return e.code, parsed
    return 429, None


def poll(operation_path: str) -> dict:
    """operation_path like operations/<id>. Returns the done Operation."""
    for _ in range(POLL_LIMIT):
        status, data = call("GET", f"{API}/assets/v1/{operation_path}")
        if status == 200 and data and data.get("done"):
            return data
        if status >= 400 and status != 429:
            raise RuntimeError(f"poll failed {status}: {data}")
        time.sleep(POLL_SECONDS)
    raise RuntimeError("operation timed out")


def finish(status: int, data: dict | None) -> str:
    if status >= 400 or not data:
        raise RuntimeError(f"HTTP {status}: {data}")
    op = data if data.get("done") else poll(data.get("path") or f"operations/{data['operationId']}")
    if "error" in op:
        raise RuntimeError(f"operation error: {op['error']}")
    return str(op["response"]["assetId"])


def create_asset(group_id: str, pid: str, path: Path) -> str:
    req = {
        "assetType": "Model",
        "displayName": pid,
        "description": "RoModel piece " + pid,
        "creationContext": {"creator": {"groupId": group_id}},
    }
    body, ctype = multipart(
        [
            ("request", None, "application/json", "", json.dumps(req).encode()),
            ("fileContent", path.name, "model/fbx", "", path.read_bytes()),
        ]
    )
    return finish(*call("POST", f"{API}/assets/v1/assets", body, ctype))


def update_asset(asset_id: str, path: Path) -> str | None:
    """PATCH new content onto an existing asset. Returns the id, or None when unsupported."""
    body, ctype = multipart(
        [
            ("request", None, "application/json", "", json.dumps({"assetId": asset_id}).encode()),
            ("fileContent", path.name, "model/fbx", "", path.read_bytes()),
        ]
    )
    status, data = call("PATCH", f"{API}/assets/v1/assets/{asset_id}?updateMask=", body, ctype)
    if status in (400, 404, 405, 501):
        log(f"  update not accepted ({status}), re-creating instead")
        return None
    finish(status, data)
    return asset_id


# ---------- output ----------


def write_luau(uploads: dict[str, dict]) -> None:
    lines = [
        "--!strict",
        "-- GENERATED by scripts/upload_pieces.py from art/out/uploads.json. Do not edit by hand.",
        "-- pieceId -> Roblox Model asset id. A piece missing here is drawn by the greybox fallback.",
        "",
    ]
    entries = [f"\t{pid} = {int(uploads[pid]['assetId'])}," for pid in sorted(uploads) if uploads[pid].get("assetId")]
    if entries:
        lines += ["local PieceAssets: { [string]: number } = {", *entries, "}"]
    else:
        lines.append("local PieceAssets: { [string]: number } = {}")
    lines += ["", "return table.freeze(PieceAssets)", ""]
    LUAU.write_text("\n".join(lines))


def save(uploads: dict[str, dict]) -> None:
    UPLOADS_JSON.write_text(json.dumps(uploads, indent=2, sort_keys=True) + "\n")
    write_luau(uploads)


def self_test() -> int:
    body, ctype = multipart([("request", None, "application/json", "", b"{}"), ("fileContent", "a.fbx", "model/fbx", "", b"XYZ")])
    boundary = ctype.split("boundary=")[1].encode()
    assert body.count(b"--" + boundary) == 3 and body.endswith(b"--\r\n")
    assert b'filename="a.fbx"' in body and b"model/fbx" in body
    print("self-test ok")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--only", help="comma separated piece ids")
    ap.add_argument("--limit", type=int)
    ap.add_argument("--self-test", action="store_true")
    args = ap.parse_args()
    if args.self_test:
        return self_test()

    only = [s for s in args.only.split(",") if s] if args.only else None
    files = find_files()
    uploads = load_uploads()
    if only:
        missing = [p for p in only if p not in files]
        if missing:
            log("unknown or missing pieces: " + ", ".join(missing))
            return 2
    todo = plan(files, uploads, only, args.limit)
    print(f"{len(files)} pieces on disk, {len(todo)} to upload")
    for pid, path, sha, action in todo:
        print(f"  {action:8} {pid}  {path.relative_to(ROOT)}  {sha[:10]}")
    if args.dry_run or not todo:
        return 0

    try:
        group_id = json.loads(CONFIG.read_text()).get("groupId")
    except (OSError, ValueError):
        group_id = None
    if not group_id:
        log("scripts/upload_config.json has no groupId. Set it to the group id that owns the assets.")
        return 2

    failed = 0
    for pid, path, sha, action in todo:
        try:
            asset_id = None
            if action == "changed":
                asset_id = update_asset(str(uploads[pid]["assetId"]), path)
            if asset_id is None:
                asset_id = create_asset(str(group_id), pid, path)
            uploads[pid] = {"assetId": int(asset_id), "sha256": sha}
            save(uploads)  # after each piece, so a crash loses nothing
            print(f"ok {pid} -> {asset_id}")
        except (RuntimeError, urllib.error.URLError) as e:
            failed += 1
            log(f"FAILED {pid}: {e}")
    save(uploads)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
