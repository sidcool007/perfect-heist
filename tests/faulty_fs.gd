## Fault-injecting filesystem for save-integrity tests. Wraps the real filesystem (so results are real files) and can:
##  * fail any operation via `hook` (Callable(op, path) -> "" | "error" | "torn" | "corrupt"),
##  * "crash" after N operations: that op and every later one does nothing and reports an error (process killed mid-save).
extends "res://src/app/fs.gd"

var hook: Callable = Callable()
var ops := 0
var crash_after := -1     # -1 = never; N = the (N+1)-th operation and later ones do not happen
var log: Array = []

func _decide(op: String, p: String) -> String:
	ops += 1
	log.append("%s %s" % [op, p.get_file()])
	if crash_after >= 0 and ops > crash_after:
		return "crashed"
	if hook.is_valid():
		return hook.call(op, p)
	return ""

func write_text(p: String, text: String) -> int:
	match _decide("write", p):
		"crashed":
			return ERR_UNAVAILABLE
		"error":
			return ERR_FILE_CANT_WRITE
		"torn":   # half the bytes reach the disk, then the write fails
			super.write_text(p, text.substr(0, text.length() / 2))
			return ERR_FILE_CANT_WRITE
		"corrupt":   # the write claims success but the stored bytes are wrong
			return super.write_text(p, text.substr(0, maxi(1, text.length() - 3)) + "###")
	return super.write_text(p, text)

func rename(from: String, to: String) -> int:
	match _decide("rename", to):
		"crashed", "error", "torn", "corrupt":
			return ERR_FILE_CANT_WRITE
	return super.rename(from, to)

func copy(from: String, to: String) -> int:
	match _decide("copy", to):
		"crashed", "error":
			return ERR_FILE_CANT_WRITE
		"torn":
			super.write_text(to, str(super.read_text(from)).substr(0, 10))
			return ERR_FILE_CANT_WRITE
		"corrupt":
			super.write_text(to, "garbage")
			return OK
	return super.copy(from, to)

func remove(p: String) -> int:
	match _decide("remove", p):
		"crashed", "error", "torn", "corrupt":
			return ERR_FILE_CANT_WRITE
	return super.remove(p)

func read_text(p: String) -> Variant:
	if crash_after >= 0 and ops >= crash_after:
		pass   # reads still work after a crash: only writers die
	return super.read_text(p)
