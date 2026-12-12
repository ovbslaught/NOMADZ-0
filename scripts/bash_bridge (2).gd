# duplicate global class disabled 2026-12-10 (canonical file keeps it): class_name BashBridge
extends Node
## SolOS v1 — lets the world run PC shell commands through an allowlist.
## Paranoia rule: nothing runs unless its binary is on the list. No shell injection:
## commands are argv arrays, never strings. Disabled on export builds.

@export var enabled: bool = true

const ALLOWLIST := ["git", "ls", "dir", "echo", "python", "python3", "ollama"]

signal command_finished(command: PackedStringArray, exit_code: int, output: String)

func run(argv: PackedStringArray) -> int:
	if not enabled or OS.has_feature("release"):
		push_warning("[BashBridge] disabled")
		return -1
	if argv.is_empty() or not ALLOWLIST.has(argv[0]):
		push_warning("[BashBridge] blocked: %s" % str(argv[0] if not argv.is_empty() else "?"))
		return -1
	var out: PackedStringArray = []
	var code := OS.execute(argv[0], argv.slice(1), out, true)
	var text := "".join(out)
	command_finished.emit(argv, code, text)
	return code
