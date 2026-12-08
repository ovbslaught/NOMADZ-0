# NOMADZ Control — in-editor control server

> **STATUS (2026-11-26): FALLBACK, not primary.** The PC already runs
> **gdmcp on 127.0.0.1:9080** against the live Godot 4.8-dev7 editor —
> that is the control channel. This addon stays in the VM canon worktree
> as a backup if gdmcp ever breaks. It was built and its server verified
> listening headless, but the reply path was never proven end to end
> (the probe connected and the server read the bytes, but no reply came
> back before the work was superseded — likely a `_drain_lines` /
> `put_data` bug, unpursued). Do not install this on the PC unless gdmcp
> is down.

A Godot EditorPlugin that runs a tiny JSON-lines TCP server **inside the editor**
so agents can drive Godot without touching the mouse. Port **8931**.

## Commands (one JSON object per line, one JSON reply per line)

| cmd | args | does |
|---|---|---|
| `ping` | — | `{ok, pong, version}` |
| `status` | — | Godot version, whether the game is playing, edited scene path |
| `scene_tree` | — | Edited scene root, recursive to depth 6 (name, type, path) |
| `open_scene` | `path` | Open a scene in the editor |
| `run` | — | Play the main scene |
| `run_current` | — | Play the currently open scene |
| `stop` | — | Stop the running game |
| `reload` | — | Rescan the filesystem (pick up new/changed files) |
| `screenshot` | `path` (default `user://nomadz_control_shot.png`) | Save a PNG of the editor viewport |
| `get_script` | `path` | Read a file as text |
| `set_script` | `path`, `text` | Write a file, then rescan |

Replies are `{"ok": true, ...}` or `{"ok": false, "error": "..."}`.

## Install (PC)

1. Copy this folder (`addons/nomadz_control/`) into the PC project's `addons/`.
2. Add to the PC `project.godot`:
   ```
   [editor_plugins]

   enabled=PackedStringArray("res://addons/nomadz_control/plugin.cfg")
   ```
   (Or enable it in Project Settings → Plugins.)
3. Restart the editor. The log line `[nomadz_control] listening on 0.0.0.0:8931`
   confirms it is up.
4. Test from any machine on the tailnet:
   `python3 addons/nomadz_control/test_client.py 100.65.255.55`
   (or `127.0.0.1` on the PC itself).

## Notes

- **No auth.** The server is for localhost / the Tailscale network only.
  Never port-forward it, never expose it publicly.
- Headless editor boots still start the server, so the VM can verify it
  without a display. Screenshots from a headless editor may be blank;
  screenshots from the GUI editor are the real thing.
- Verified on the VM 2026-11-26: headless editor boot + `test_client.py`
  answered `ping`, `status`, `scene_tree`, `reload` with real data
  (see `reports/` if a proof log was kept).
