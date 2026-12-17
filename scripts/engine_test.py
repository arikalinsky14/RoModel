#!/usr/bin/env python3
"""Run RoModel's in-engine specs on Roblox servers through Open Cloud. No Studio, no PC.

Steps:
  1. Build the test place with Rojo: the normal game tree plus the specs in tests/engine,
     which go into ServerStorage.EngineTests (only in this test place, never in the game).
  2. Save it as a new version of the dedicated test place (Open Cloud Place Publishing,
     versionType=Saved, so nothing goes live).
  3. Run scripts/engine/task.luau against that exact version (Open Cloud Luau Execution).
  4. Print the task logs and a summary. Exit 0 when every spec passes.

Usage:
  python3 scripts/engine_test.py                 build, upload, run every spec
  python3 scripts/engine_test.py --filter Room   only specs whose name contains "Room"
  python3 scripts/engine_test.py --version 12    skip build and upload, rerun on version 12
  python3 scripts/engine_test.py --dry-run       build only, no network (checks the setup)

Settings (see docs/engine-tests.md):
  ROBLOX_TEST_UNIVERSE_ID, ROBLOX_TEST_PLACE_ID  env vars, or universeId and placeId in
                                                 scripts/engine/config.json
  ROBLOX_API_KEY  optional. Leave it unset when the key is saved as a network secret for
                  apis.roblox.com (header x-api-key): the cloud proxy adds it to each request.

Exit codes: 0 all passed, 1 a spec failed, 2 setup or API error.
Standard library only, so it runs anywhere Python 3.9+ runs.
"""

from __future__ import annotations

import argparse
import copy
import json
import os
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CACHE = ROOT / ".cache"
CONFIG = ROOT / "scripts" / "engine" / "config.json"
TASK_SCRIPT = ROOT / "scripts" / "engine" / "task.luau"
API = os.environ.get("ROMODEL_OPEN_CLOUD_BASE", "https://apis.roblox.com")  # override only for the mock test
POLL_SECONDS = 3
TASK_TIMEOUT = "300s"  # Open Cloud maximum is 5 minutes


class SetupError(Exception):
    pass


def log(msg: str) -> None:
    print(msg, file=sys.stderr, flush=True)


# ---------- settings ----------


def load_ids() -> tuple[int, int]:
    cfg: dict = {}
    if CONFIG.exists():
        cfg = json.loads(CONFIG.read_text(encoding="utf-8"))
    universe = os.environ.get("ROBLOX_TEST_UNIVERSE_ID") or cfg.get("universeId")
    place = os.environ.get("ROBLOX_TEST_PLACE_ID") or cfg.get("placeId")
    if not universe or not place:
        raise SetupError(
            "Test place ids are missing. Set universeId and placeId in scripts/engine/config.json "
            "(or ROBLOX_TEST_UNIVERSE_ID and ROBLOX_TEST_PLACE_ID). See docs/engine-tests.md."
        )
    return int(universe), int(place)


def auth_headers() -> dict[str, str]:
    key = os.environ.get("ROBLOX_API_KEY", "").strip()
    return {"x-api-key": key} if key else {}


# ---------- build ----------


def rewrite_paths(node: object) -> object:
    """Project paths are relative to the project file; the generated file lives in .cache/."""
    if isinstance(node, dict):
        out = {}
        for k, v in node.items():
            if k == "$path" and isinstance(v, str):
                out[k] = "../" + v
            else:
                out[k] = rewrite_paths(v)
        return out
    if isinstance(node, list):
        return [rewrite_paths(x) for x in node]
    return node


def write_engine_project() -> Path:
    base = json.loads((ROOT / "default.project.json").read_text(encoding="utf-8"))
    project = rewrite_paths(copy.deepcopy(base))
    assert isinstance(project, dict)
    project["name"] = base.get("name", "RoModel") + "EngineTests"
    tree = project["tree"]
    storage = tree.setdefault("ServerStorage", {"$className": "ServerStorage"})
    storage.setdefault("$className", "ServerStorage")
    storage["EngineTests"] = {
        "$className": "Folder",
        "T": {"$path": "../tests/T.luau"},
        "specs": {"$path": "../tests/engine"},
    }
    CACHE.mkdir(exist_ok=True)
    path = CACHE / "engine.project.json"
    path.write_text(json.dumps(project, indent=2), encoding="utf-8")
    return path


def find_rojo() -> str:
    extra = [str(Path.home() / ".rokit" / "bin"), str(Path.home() / ".local" / "bin")]
    found = shutil.which("rojo", path=os.pathsep.join(extra + [os.environ.get("PATH", "")]))
    if not found:
        raise SetupError("rojo not found. Run `rokit install` (see CLAUDE.md, Stack).")
    return found


def build_place() -> Path:
    project = write_engine_project()
    out = CACHE / "engine.rbxl"
    log(f"Building test place with Rojo -> {out.relative_to(ROOT)}")
    result = subprocess.run(
        [find_rojo(), "build", str(project), "-o", str(out)],
        cwd=ROOT,
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        raise SetupError("rojo build failed:\n" + result.stdout + result.stderr)
    return out


def write_sourcemap() -> Path:
    """Sourcemap of the test place with repo-relative paths, for luau-lsp (scripts/check.sh)."""
    project = write_engine_project()
    result = subprocess.run(
        [find_rojo(), "sourcemap", str(project)], cwd=ROOT, capture_output=True, text=True
    )
    if result.returncode != 0:
        raise SetupError("rojo sourcemap failed:\n" + result.stderr)

    def fix(node: dict) -> None:
        node["filePaths"] = [p.removeprefix("../") for p in node.get("filePaths", [])]
        for child in node.get("children", []):
            fix(child)

    tree = json.loads(result.stdout)
    fix(tree)
    path = CACHE / "engine.sourcemap.json"
    path.write_text(json.dumps(tree), encoding="utf-8")
    return path


# ---------- Open Cloud ----------


def request(method: str, url: str, body: bytes | None = None, content_type: str | None = None) -> dict:
    headers = {"Accept": "application/json", **auth_headers()}
    if content_type:
        headers["Content-Type"] = content_type
    for attempt in range(6):
        req = urllib.request.Request(url, data=body, headers=headers, method=method)
        try:
            with urllib.request.urlopen(req, timeout=120) as resp:
                raw = resp.read()
                return json.loads(raw) if raw else {}
        except urllib.error.HTTPError as e:
            text = e.read().decode("utf-8", "replace")
            retryable = e.code == 429 or e.code >= 500
            if retryable and attempt < 5:
                wait = int(e.headers.get("Retry-After") or 0) or min(60, 5 * 2**attempt)
                log(f"  HTTP {e.code}, retrying in {wait}s")
                time.sleep(wait)
                continue
            hint = ""
            if e.code == 401:
                hint = (
                    "\n  401: no valid API key reached Roblox. In a cloud session, check the network "
                    "secret for apis.roblox.com (header x-api-key); locally, set ROBLOX_API_KEY."
                )
            elif e.code == 403:
                hint = (
                    "\n  403: the key lacks a scope or is not allowed on this experience. It needs "
                    "universe-places:write and universe.place.luau-execution-session:write on the "
                    "test experience. See docs/engine-tests.md."
                )
            raise SetupError(f"{method} {url} failed with HTTP {e.code}: {text}{hint}") from None
        except urllib.error.URLError as e:
            if attempt < 2:
                time.sleep(3)
                continue
            raise SetupError(
                f"{method} {url} could not connect: {e.reason}. In a cloud session, apis.roblox.com "
                "must be in the environment's allowed hosts."
            ) from None
    raise SetupError(f"{method} {url} kept failing")


def upload_version(universe: int, place: int, rbxl: Path) -> int:
    log(f"Saving a new version of test place {place} (not published)")
    data = request(
        "POST",
        f"{API}/universes/v1/{universe}/places/{place}/versions?versionType=Saved",
        body=rbxl.read_bytes(),
        content_type="application/octet-stream",
    )
    version = data.get("versionNumber")
    if not isinstance(version, int):
        raise SetupError(f"Upload gave no versionNumber: {data}")
    log(f"  saved as version {version}")
    return version


def run_task(universe: int, place: int, version: int, script: str) -> tuple[dict, list[str]]:
    url = f"{API}/cloud/v2/universes/{universe}/places/{place}/versions/{version}/luau-execution-session-tasks"
    task = request(
        "POST",
        url,
        body=json.dumps({"script": script, "timeout": TASK_TIMEOUT}).encode("utf-8"),
        content_type="application/json",
    )
    path = task["path"]
    log(f"Task created: {path}")
    started = time.time()
    while task.get("state") in (None, "QUEUED", "PROCESSING"):
        if time.time() - started > 420:
            raise SetupError("Task did not finish within 7 minutes")
        time.sleep(POLL_SECONDS)
        task = request("GET", f"{API}/cloud/v2/{path}")
    log(f"Task {task.get('state')} after {time.time() - started:.0f}s")
    return task, fetch_logs(path)


def fetch_logs(task_path: str) -> list[str]:
    lines: list[str] = []
    token = ""
    for _ in range(20):
        url = f"{API}/cloud/v2/{task_path}/logs?maxPageSize=10000"
        if token:
            url += f"&pageToken={token}"
        data = request("GET", url)
        for entry in data.get("luauExecutionSessionTaskLogs", []):
            lines.extend(entry.get("messages", []))
        token = data.get("nextPageToken") or ""
        if not token:
            break
    return lines


# ---------- main ----------


def task_script(filter_text: str | None) -> str:
    script = TASK_SCRIPT.read_text(encoding="utf-8")
    marker = "local FILTER: string? = nil -- engine_test.py: filter line"
    if marker not in script:
        raise SetupError(f"{TASK_SCRIPT.name} lost its filter line: {marker}")
    if filter_text:
        # JSON string escapes are valid Luau string escapes for this purpose.
        script = script.replace(marker, f"local FILTER: string? = {json.dumps(filter_text)}")
    return script


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--filter", help="only run specs whose name contains this text")
    parser.add_argument("--version", type=int, help="skip build and upload; run on this saved version")
    parser.add_argument("--dry-run", action="store_true", help="build the test place only, no network")
    args = parser.parse_args()

    try:
        if args.dry_run:
            rbxl = build_place()
            write_sourcemap()
            n = len(list((ROOT / "tests" / "engine").glob("**/*.engine.luau")))
            log(f"Dry run OK: {rbxl.stat().st_size} byte place with {n} engine spec file(s). Nothing uploaded.")
            return 0

        universe, place = load_ids()
        version = args.version if args.version else upload_version(universe, place, build_place())
        task, logs = run_task(universe, place, version, task_script(args.filter))
    except SetupError as e:
        log(f"ERROR {e}")
        return 2

    for line in logs:
        print(line)

    report = {"universeId": universe, "placeId": place, "version": version, "state": task.get("state")}
    if task.get("state") == "COMPLETE":
        results = (task.get("output") or {}).get("results") or [{}]
        summary = results[0] if results and isinstance(results[0], dict) else {}
        report.update(summary)
    else:
        report["error"] = task.get("error")
    CACHE.mkdir(exist_ok=True)
    (CACHE / "engine-test-results.json").write_text(json.dumps(report, indent=2), encoding="utf-8")

    if task.get("state") != "COMPLETE":
        err = task.get("error") or {}
        log(f"ERROR task {task.get('state')}: {err.get('code')} {err.get('message')}")
        return 2
    passed, failed = report.get("passed", 0), report.get("failed", 0)
    print(f"ENGINE TESTS: {passed} passed, {failed} failed (place version {version})")
    if report.get("files", 0) == 0:
        log("ERROR no engine spec ran (check --filter and tests/engine)")
        return 2
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
