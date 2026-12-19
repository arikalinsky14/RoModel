# In-engine tests (Open Cloud Luau Execution)

Lune specs (`tests/**/*.spec.luau`) cover pure modules. Engine specs (`tests/engine/*.engine.luau`)
cover code that needs the real Roblox engine: Instances, CFrames, spatial queries, server
modules. They run on Roblox's own servers through Open Cloud, so a cloud Claude Code session
can run them with no Studio and no PC.

```
python3 scripts/engine_test.py                 # build, upload, run every engine spec
python3 scripts/engine_test.py --filter Room   # only specs whose name contains "Room"
python3 scripts/engine_test.py --version 12    # rerun on saved version 12, no upload
python3 scripts/engine_test.py --dry-run       # build only, no network
```

Exit code 0 means every spec passed, 1 means a spec failed, 2 means a setup or API error.
The full result is also written to `.cache/engine-test-results.json`.

## How it works

1. `scripts/engine_test.py` writes `.cache/engine.project.json`: the normal Rojo tree from
   `default.project.json`, plus `ServerStorage.EngineTests` holding `tests/T.luau` and every
   file in `tests/engine/`. Specs exist only in this test place, never in the game.
2. Rojo builds it to `.cache/engine.rbxl`.
3. The file is saved as a new version of the dedicated test place with
   `POST /universes/v1/{universe}/places/{place}/versions?versionType=Saved`. Saved, not
   published, so nothing goes live and nobody can join it.
4. `scripts/engine/task.luau` runs against that exact version with
   `POST /cloud/v2/universes/{universe}/places/{place}/versions/{version}/luau-execution-session-tasks`.
   It requires each spec, runs it with the same API as the Lune specs, and returns the counts.
5. The script polls the task, prints its logs (FAIL lines and anything a spec printed), then
   the summary line `ENGINE TESTS: N passed, M failed`.

`bash scripts/check.sh` builds the test place and type-checks the engine specs (no network),
so a broken spec is caught before anything is uploaded.

## Writing an engine spec

Same shape as a Lune spec. Require game modules by instance path:

```lua
--!strict
local T = require(script.Parent.Parent.T)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Assembler = require(ReplicatedStorage.Shared.furniture.Assembler) :: any

return function(t: T.Api)
	t.test("builds", function()
		t.ok(Assembler.build("cab_base60_oak", 1) ~= nil)
	end)
end
```

Things to know about the server a task runs on:

- It is a real Roblox server, with no players and no clients. Client code cannot be tested
  here; test the shared math under Lune instead.
- Physics does not step. Anchored parts and spatial queries are the safe ground.
- Each task gets a fresh server, and the place's own Scripts do not run on it
  (confirmed 2026-12-17: `ENV isRunning=false placeScriptsRan=false players=0`). Nothing
  from `Main.server.luau` exists, such as the remotes. Specs require the modules they test
  directly and set up anything else themselves.
- Meshes imported by hand in Studio (`ReplicatedStorage.Assets.Pieces`) are not in the Rojo
  build, so the assembler falls back to boxes here. Specs check structure, not looks.

## FullRound: a whole round

`tests/engine/FullRound.engine.luau` boots the real server (`Boot.start` with a human count of 1) and
lets `RoundService` run on its own Heartbeat with fast lengths. Four bots fill the houses; the lowest
slot is held (`BotService.hold`) and driven with the `RoundProbe` plan through `HouseService.state`
and `republish`. Phases are skipped with `RoundService.debug`, except the showcase, which runs in real
time (4 x 6 s). It checks the phase order, lobby names, roofs, the held house's model (doorway,
removed wall, repaint, furniture), the show timings, locked houses, 4 result rows with votes, and that
the bots and plots are gone in the next lobby. Any warn or error from RoundService, HouseService,
BotService, PlotService or ZoneSurprises fails it. Run: `python3 scripts/engine_test.py --filter FullRound`.
About 30 s of task time (45 s with upload).

Reading a failure: each problem prints `FULLROUND FAIL <what>` and the last line
`FULLROUND phases=... steps=... votes=... fails=N time=...s` summarizes the run. `run stopped:` means
a wait timed out (the message names what it waited for). `logged:` lines are game warnings. The test
boots the game once per task, so run it alone or with the other specs, never twice in one task. It
cannot call remote handlers (the remote path is for the Studio AutoPlay run).

## Limits (Open Cloud, December 2026)

| What | Limit |
|---|---|
| Task run time | 5 minutes |
| Creating tasks | 5 per minute per key owner (the script waits and retries on HTTP 429) |
| Unfinished tasks per place | 10 |
| Script size, return value | 4 MB each |
| Logs kept per task | 450 KB |
| Place uploads | 10 per minute |

One run uses one upload and one task, so these only matter if several sessions run at once.

## One-time setup (Ari)

### 1. A test experience

Keep tests away from the real game, so a test upload can never touch it.

1. Go to [Creator Hub, Creations](https://create.roblox.com/dashboard/creations), pick
   **Load Bearing Games** in the owner menu at the top, and click **Create Experience**.
   Name it `RoModel Engine Tests`. Leave it private.
2. Open it. The number in the address bar after `/experiences/` is the **universe id**.
3. Open **Places** in its left menu and copy the start place's id (the number in the place's
   link, or **Copy Place ID** in its menu). That is the **place id**.
4. Put both numbers in `scripts/engine/config.json` (or paste them in the thread and Claude
   commits them). They are not secret.

### 2. An API key

1. Go to [Creator Hub, Open Cloud, API Keys](https://create.roblox.com/dashboard/credentials)
   on your own account (owner menu: you, not the group) and click **Create API Key**. A key you
   own can reach group experiences you manage, and Roblox recommends user keys over group
   keys for place uploads.
2. Name: `romodel-engine-tests`.
3. Under **Access Permissions**, add these two API systems. For each, pick the
   `RoModel Engine Tests` experience only, then the operations:
   - **universe-places**: Write
   - **luau-execution-sessions**: Read and Write
4. **Security**: leave IP restriction off (cloud sessions do not have a fixed address). No
   expiration date. Roblox expires a key on its own after 60 days without use.
5. **Save & Generate Key**, then copy the key. Do not paste it in a chat.

### 3. Give cloud sessions the key

In [Project settings](#project-settings/environment), open the **Cloud environment** menu
and click the gear beside the **RoModel** environment:

1. **Network access**: add `apis.roblox.com` under **Allowed domains**. Leave
   "Allow package managers" ticked. Without this the proxy blocks every request.
2. **Network secrets**: add one for host `apis.roblox.com`, header `x-api-key`, value: the key.
   The proxy adds the header to each request, so sessions never see the key itself.
   If your app has no Network secrets section, add an environment variable
   `ROBLOX_API_KEY` with the key instead; the script reads it.

Only sessions started after the secret is saved get it. A session that was already running
gets `HTTP 401 Invalid API Key` until it is restarted. To run it on your PC instead, set `ROBLOX_API_KEY` in
that terminal only (never commit it).

### Status

First live run passed 2026-12-17 in a fresh cloud session: 11 of 11 specs. The key in use is
a group key with universe-places Write and luau-execution-sessions Read and Write, limited
to RoModel Engine Tests; saving (not publishing) versions works with it.

Rokit may be missing in a cloud container. Then install rojo from its GitHub release
(`rojo-7.7.1-linux-x86_64.zip`) into `~/.rokit/bin`; the script also looks there.

## When it fails

| Message | Meaning |
|---|---|
| `Test place ids are missing` | Fill in `scripts/engine/config.json`. |
| `could not connect` or a proxy 403 | `apis.roblox.com` is not in the environment's allowed domains. |
| HTTP 401 | No key reached Roblox: a session started before the secret was saved, or a wrong `ROBLOX_API_KEY`. |
| HTTP 403 | The key lacks a scope, or is limited to another experience. |
| `task FAILED: SCRIPT_ERROR` | `task.luau` itself broke (a spec error is a FAIL line instead). |
| `DEADLINE_EXCEEDED` | The run took over 5 minutes; split specs with `--filter`. |

## Studio sync without clicking

Connecting the Rojo plugin needs clicks in Studio. Without them, build the place and open it:

```powershell
rojo build default.project.json -o $env:TEMP\romodel-storecheck.rbxlx
Start-Process "$env:LOCALAPPDATA\Roblox\Versions\<version>\RobloxStudioBeta.exe" -ArgumentList $env:TEMP\romodel-storecheck.rbxlx
```

It worked on 2026-12-19: a second Studio window opened about 40 seconds later and showed up in `list_roblox_studios`, and Play ran with
furniture and the store working. Never build over `RoModel.rbxlx`. Close the extra window without saving. Coordinate mouse clicks
through the MCP were offset from screenshot pixels, so click by `instance_path`.
