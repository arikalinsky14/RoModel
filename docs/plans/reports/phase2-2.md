# Phase 2 task 2 report: BLOCKED

The Wally registry is unreachable from this session. No package code was written or fetched another way.

- Wally CLI release downloaded fine from github.com (v0.3.2 linux zip, 6.2 MB, HTTP 200).
- Registry call failed:
  `curl -sS -m 20 https://api.wally.run/v1/package-metadata/jsdotlua/react`
  `curl: (56) CONNECT tunnel failed, response 403`
  `[agent-proxy] api.wally.run:443 - connect_rejected, HTTP 403 (this session's network settings don't allow this host)`
- Also: `gh release list -R UpliftGames/wally` and the GitHub API for that repo returned 403 (repo access not enabled), so the latest wally version was not confirmed (v0.3.2 assumed).

Needed to unblock: allow api.wally.run (and github.com access to UpliftGames/wally-index, which wally clones), or run `wally install` on Ari's PC session.

No repo files changed except this report. Tasks 3 to 13 do not need React.
