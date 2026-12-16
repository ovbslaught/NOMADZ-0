# NOMADZ-0 Cosmic-Key Sync, Merge/Purge & Launch Handoff

> **UNTRACKED EPHEMERAL FILE** — Do NOT commit this file to git. Delete `HANDOFF_COSMIC_KEY_SYNC.md` after verification and launch complete.

## Handshake Header
- **Status:** `HANDOFF_READY / BLOCKED_WORKSPACE_MISSING`
- **Source Conversation:** `611111ad-0942-4f83-bf81-1905586cc524`
- **Timestamp:** `2026-12-09` (UTC `2026-12-10T03:24:42Z`)
- **Live Local Repo Path:** `C:\Users\NewUser\Documents\NOMADZ-0` (Godot 4.8 project `SolOS`, `run/main_scene="res://scenes/desert_world.tscn"`, `origin` = `https://github.com/ovbslaught/NOMADZ-0.git`)
- **Style Rule:** Caveman `full` intensity active globally via user rules. Keep responses terse caveman `full`, using auto-clarity for destructive branch-purge confirmation warnings.

---

## Hard Blocker
Bound conversation workspace CWD `d:\WORMHOLE\NOMADZ-0` does not exist on disk (`no such directory`). Every `run_command` call in source conversation fails immediately. Next agent must run in a conversation bound to `C:\Users\NewUser\Documents\NOMADZ-0` (or after restoring the `d:\WORMHOLE\NOMADZ-0` junction).

---

## Broken Syncs & Errors Audited

1. **Missing Bound Workspace Path:** `d:\WORMHOLE\NOMADZ-0` does not exist on disk (blocks all shell execution in source conversation).
2. **Stale Paths & Empty Token in `C:\Users\NewUser\.gemini\config\mcp_config.json`:**
   - `filesystem` points to `D:\WORMHOLE`
   - `python-mcp-hub` points to `d:\WORMHOLE\NOMADZ-0\mcp_hub.py`
   - `github` `GITHUB_PERSONAL_ACCESS_TOKEN` is `""`
3. **`godot-ai` MCP Disconnected:** Returns `PLUGIN_DISCONNECTED` (Godot editor not running / plugin not connected).
4. **Local vs Remote `Cosmic-key` Divergence in `C:\Users\NewUser\Documents\NOMADZ-0`:**
   - Local `HEAD` (`Cosmic-key`): `d84d19f1895a30262091fa6a9437b4129ce64c13` (`commit: new`, unpushed local commit atop `5b3d0b73`)
   - Local `origin/Cosmic-key`: `498c924b3248f9ce2aa4db5518e16cf39c9fd46a` (`2026-12-09T17:18:40Z`, `feat(lod-audio): add VoxelLodHysteresisDriver, AudioOcclusionLowPassSolver, NorfolkLodOcclusionRig, and gl_compat_lod_dither_fade shader for demo slice`)
   - Remote GitHub `Cosmic-key` HEAD: `1098653fcebe2c99037157f9125845b40457eefd` (`2026-12-10T03:13:07Z`, `feat(ecm): add SignalJammerPylon, HudStaticNoiseSampler, NorfolkJammerPylonRig, and gl_compat_ecm_jammer_wave shader for Cyber Norfolk demo slice`)
5. **Windows Case-Collision Ref Bug:** Both `origin/Cosmic-key` and `origin/cosmic-key` (`d4bc76b7`, `2026-10-06`) exist on GitHub while local git has `core.ignorecase = true`. Standard `git fetch` risks overwriting `refs/remotes/origin/Cosmic-key` or `cosmic-key` on case-insensitive Windows NTFS.
6. **Open PR #9 (`ovbslaught/NOMADZ-0`):** `Cosmic-key` -> `main` (reverse of target consolidation direction into `Cosmic-key`).
7. **Live Non-Default Remote Branches (8 total still present on `ovbslaught/NOMADZ-0`):** See audit table below.

---

## Live Remote Branch Audit (`ovbslaught/NOMADZ-0`)

| Branch | Live SHA | Commit Date | Archive Tag Status | Risk / Note |
|---|---|---|---|---|
| `sentinel/ai-gateway` | `b8efc513` | `2026-12-03` | **NONE — untagged** | "Add headless Gate 01 AI smoke test"; must tag before merge/purge |
| `cosmic-key` | `d4bc76b7` | `2026-10-06` | Stale tag `archive/cosmic-key-lowercase` points to `31e656bf` (NOT `d4bc76b7`) | Case-collision with `Cosmic-key`; "fix(engine): provision main scene redirect and safe input action checking" |
| `main` | `fdfa13b4` | `2026-08-31` | `archive/main` -> `fdfa13b4` | Target of open PR #9 (`Cosmic-key` -> `main`) |
| `feat/procedural-chunk-vertical-slice` | `fdfa13b4` | `2026-08-31` | `archive/feat-procedural-chunk` -> `fdfa13b4` | Same tip as `main` |
| `ovbslaught-patch-1` | `057cb5b0` | `2026-08-31` | `archive/ovbslaught-patch-1` -> `057cb5b0` | "Last Sync: 2026-08-31 01:43 (Mobile)" |
| `main-backup-before-godot-fixes-20260820-0316` | `fd696531` | `2026-08-18` | `archive/main-backup-20260820` -> `fd696531` | Backup branch |
| `fix/node-24-workflows` | `87e2f7f5` | `2026-08-18` | `archive/fix-node-24-workflows` -> `87e2f7f5` | Workflow fix branch |
| `master` | `c3ade699` | `2026-08-17` | `archive/master` -> `c3ade699` | Legacy default branch |

---

## Executable Runbook (Next Agent in `C:\Users\NewUser\Documents\NOMADZ-0`)

1. **Inspect Working Tree & Preserve Unpushed Local Commit:**
   - Run `git status` and `git show --stat d84d19f1895a30262091fa6a9437b4129ce64c13`.
   - Create local safety branch before any fetch/merge:
     ```bash
     git branch backup/local-d84d19f d84d19f1895a30262091fa6a9437b4129ce64c13
     ```
2. **Fetch Remote Safely Without Case-Collision Corruption:**
   - Run `git ls-remote --heads origin` to confirm live SHAs.
   - Fetch `Cosmic-key` explicitly by refspec and tags:
     ```bash
     git fetch origin +refs/heads/Cosmic-key:refs/remotes/origin/Cosmic-key --tags
     ```
   - Fetch each remaining branch by explicit SHA or non-colliding refspec (e.g., `refs/remotes/origin-lowercase/cosmic-key` for `refs/heads/cosmic-key`) so Windows NTFS does not collide `Cosmic-key` and `cosmic-key`.
3. **Reconcile Local `Cosmic-key` (`d84d19f`) with `origin/Cosmic-key` (`1098653f`):**
   - Inspect diff of `d84d19f` first so nothing is lost.
   - Merge or rebase local `d84d19f` onto/with `origin/Cosmic-key` (`1098653fcebe2c99037157f9125845b40457eefd`), verify project integrity, and push updated `Cosmic-key`.
4. **Create & Push Missing Safety Archive Tags BEFORE Any Merge/Purge:**
   ```bash
   git tag archive/sentinel-ai-gateway b8efc513
   git tag archive/cosmic-key-lowercase-20261006 d4bc76b7
   git push origin archive/sentinel-ai-gateway archive/cosmic-key-lowercase-20261006
   ```
5. **Audit & Safely Merge Non-Default Branches into `Cosmic-key`:**
   - For each of the 8 non-default branches (`<sha>`), check ancestry:
     ```bash
     git merge-base --is-ancestor <sha> Cosmic-key
     ```
   - For any branch NOT already an ancestor (especially `sentinel/ai-gateway` `b8efc513` and `cosmic-key` `d4bc76b7`), inspect commits and diff:
     ```bash
     git log Cosmic-key..<sha> --oneline
     git diff --stat Cosmic-key...<sha>
     ```
   - Safely merge non-regressing changes into `Cosmic-key` without overwriting newer `Cosmic-key` files.
6. **Confirm Destructive Remote Branch Purge & Handle PR #9:**
   - **STOP and obtain explicit user confirmation** before deleting any remote branches with `git push origin --delete <branch>`.
   - Address open PR #9 (`Cosmic-key` -> `main`) per user's confirmation (close PR #9 before deleting `main`, or handle as directed).
7. **Repair Stale MCP Config Paths (Only After User Confirms `D:\WORMHOLE` Retirement):**
   - Update `C:\Users\NewUser\.gemini\config\mcp_config.json` (`filesystem`, `python-mcp-hub`, and `GITHUB_PERSONAL_ACCESS_TOKEN` if needed) only if the user confirms `D:\WORMHOLE` is retired rather than temporarily unmounted.
8. **Launch Godot 4.8 Project:**
   - Locate Godot 4.8 binary on system and launch `C:\Users\NewUser\Documents\NOMADZ-0\project.godot`.
   - Check console/boot output for script/scene parse errors and verify `godot-ai` editor plugin connection (`editor_state`).
9. **Clean Up Handoff File:**
   - Delete `C:\Users\NewUser\Documents\NOMADZ-0\HANDOFF_COSMIC_KEY_SYNC.md` after verification passes.
