## Filesystem seam for SaveManager. Every operation returns an error code (OK on success) so callers can never ignore a
## failure by accident, and tests can substitute a fault-injecting implementation.
extends RefCounted

func exists(p: String) -> bool:
	return FileAccess.file_exists(p)

## Whole file as text, or null when missing/unreadable.
func read_text(p: String) -> Variant:
	if not FileAccess.file_exists(p):
		return null
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return null
	var t := f.get_as_text()
	f.close()
	return t

func write_text(p: String, text: String) -> int:
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(text)
	f.flush()
	var err := f.get_error()
	f.close()
	return err

func rename(from: String, to: String) -> int:
	return DirAccess.rename_absolute(from, to)

func copy(from: String, to: String) -> int:
	return DirAccess.copy_absolute(from, to)

func remove(p: String) -> int:
	return DirAccess.remove_absolute(p)
