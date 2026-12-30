class_name UpdateFiles
extends RefCounted
## The files of a new version: what a release offers, what is in the zip, and
## swapping old for new so that the game can start at every moment in between.
##
## Windows lets a running game rename its files, not overwrite them. The old
## ones get names under which Godot still finds them: it looks for
## "Bomber Co-op.exe.pck" when "Bomber Co-op.pck" is missing or broken, and
## "Bomber Co-op.exe.exe" looks for that one first. So after a power cut
## halfway, the old version starts and puts everything back.

const NAME := "Bomber Co-op"
const EXE := NAME + ".exe"
const PACK := NAME + ".pck"
const TEXTS := ["Credits.txt", "Godot license.txt", "How to play.txt"]
const OLD_EXE := EXE + ".exe"
const OLD_PACK := EXE + ".pck"
const WORK := NAME + " update"      # a folder inside the game's own
const ZIP := "Bomber-Co-op.zip"
const NOTE := "update.cfg"          # says which version goes to which
const UNUSED := "unused.exe"
const GOOD := ""
const STRANGE := "strange"          # not the zip we expect
const FULL := "full"                # could not write all of it


## What tools/build.py wrote into the game. Empty when it runs from the source.
static func version() -> String:
	return FileAccess.get_file_as_string("res://version.txt").strip_edges() if FileAccess.file_exists("res://version.txt") else ""


# --- versions and releases --------------------------------------------------

## v0.8 or v1.2.3. Builds made by hand have a date instead.
static func is_release(name: String) -> bool:
	return RegEx.create_from_string("^v\\d{1,6}(\\.\\d{1,6}){0,3}$").search(name) != null


static func is_newer(name: String, than: String) -> bool:
	if not is_release(name) or not is_release(than):
		return false
	var a := name.trim_prefix("v").split(".")
	var b := than.trim_prefix("v").split(".")
	for i in 4:
		var x := int(a[i]) if i < a.size() else 0
		var y := int(b[i]) if i < b.size() else 0
		if x != y:
			return x > y
	return false


## GitHub's answer about the newest release. Empty if it makes no sense. Without
## "url" or "sum" the player has to fetch it by hand.
static func read_release(text: String, start: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {}
	var said: Dictionary = json.data
	if not said.get("tag_name") is String or not is_release(said.tag_name):
		return {}
	var out := {"version": said.tag_name, "news": news(said.body if said.get("body") is String else ""), "size": 0, "sum": "", "url": ""}
	for file: Variant in said.assets if said.get("assets") is Array else []:
		if not file is Dictionary or not file.get("name") is String or file.name != ZIP:
			continue
		if (file.get("size") is float or file.get("size") is int) and file.size > 0:
			out.size = int(file.size)
		var sum: String = file.digest if file.get("digest") is String else ""
		if RegEx.create_from_string("^sha256:[0-9a-fA-F]{64}$").search(sum):
			out.sum = sum.trim_prefix("sha256:").to_lower()
		if file.get("browser_download_url") is String and file.browser_download_url == "%s%s/%s" % [start, out.version, ZIP]:
			out.url = file.browser_download_url
	return out


## The "New in" part of the release notes, without the marks for bold and links.
static func news(notes: String) -> String:
	var lines: Array[String] = []
	var inside := false
	for line in notes.replace("\r", "").split("\n"):
		if line.begins_with("## "):
			if inside:
				break
			inside = line.begins_with("## New in")
		elif inside:
			lines.append("•  " + line.substr(2) if line.begins_with("- ") or line.begins_with("* ") else line)
	var text := "\n".join(lines).replace("**", "").replace("`", "")
	text = RegEx.create_from_string("!?\\[([^\\]]*)\\]\\([^)]*\\)").sub(text, "$1", true)
	return text.strip_edges().left(3000)


# --- the zip ----------------------------------------------------------------

## Whether the zip holds the game's own files in its one folder, and nothing
## that would land anywhere else. More texts are fine, they are left out.
static func is_ours(names: PackedStringArray) -> bool:
	var found: Array[String] = []
	for name in names:
		if name == NAME + "/":
			continue
		var file := name.trim_prefix(NAME + "/")
		if file == name or file in found or file.contains("/") or file.contains("\\") or file.contains(":") or file.contains(".."):
			return false
		if not file in needed() and file.get_extension() != "txt":
			return false
		found.append(file)
	return needed().all(func(file: String) -> bool: return file in found)


static func needed() -> Array:
	return [EXE, PACK] + TEXTS


## Takes the game's files out of the zip, into the work folder. Slow, so not on
## the main thread. Returns what went wrong, or GOOD.
static func unpack(folder: String, stop: Callable) -> String:
	var work := folder.path_join(WORK)
	var zip := ZIPReader.new()
	if zip.open(work.path_join(ZIP)) != OK:
		return STRANGE
	if not is_ours(zip.get_files()):
		zip.close()
		return STRANGE
	var wrong := GOOD
	for file: String in needed():
		if stop.call() or wrong != GOOD:
			break
		var data := zip.read_file("%s/%s" % [NAME, file])
		if data.is_empty():
			wrong = STRANGE
		elif not _write(work.path_join(file), data):
			wrong = FULL
	zip.close()
	return wrong


static func _write(path: String, data: PackedByteArray) -> bool:
	var out := FileAccess.open(path, FileAccess.WRITE)
	if out == null:
		return false
	var fine := out.store_buffer(data)
	out.close()
	return fine and FileAccess.get_size(path) == data.size()


# --- the swap ---------------------------------------------------------------

## Old files aside, new ones in. If any step fails, all of it is undone. Most
## versions come with the same exe, and then that one stays where it is.
static func swap(folder: String, from: String, to: String, new_exe: bool) -> bool:
	var work := folder.path_join(WORK)
	if FileAccess.file_exists(folder.path_join(OLD_EXE)) or FileAccess.file_exists(folder.path_join(OLD_PACK)):
		return false
	var note := ConfigFile.new()
	note.set_value("update", "from", from)
	note.set_value("update", "to", to)
	if note.save(work.path_join(NOTE)) != OK:
		return false
	var fine := _move(folder.path_join(PACK), folder.path_join(OLD_PACK))
	if new_exe:
		fine = fine and _move(folder.path_join(EXE), folder.path_join(OLD_EXE)) and _move(work.path_join(EXE), folder.path_join(EXE))
	fine = fine and _move(work.path_join(PACK), folder.path_join(PACK))
	if not fine:
		roll_back(folder)
	return fine


## Puts the old version back. Every step leaves a game that starts. Windows does
## not start an exe that was renamed while it runs. So if the player started the
## old one under its other name, it stays, and a copy takes its place.
static func roll_back(folder: String, runs_as_old := false) -> bool:
	var work := folder.path_join(WORK)
	DirAccess.make_dir_absolute(work)
	if runs_as_old and not FileAccess.file_exists(folder.path_join(EXE)):
		if DirAccess.copy_absolute(folder.path_join(OLD_EXE), work.path_join(UNUSED)) == OK and _move(work.path_join(UNUSED), folder.path_join(EXE)):
			return _put_back(folder, OLD_PACK, PACK, work.path_join(PACK)) and DirAccess.remove_absolute(work.path_join(NOTE)) == OK
	var fine := _put_back(folder, OLD_EXE, EXE, work.path_join(UNUSED)) and _put_back(folder, OLD_PACK, PACK, work.path_join(PACK))
	if fine:
		DirAccess.remove_absolute(work.path_join(NOTE))
	return fine


static func _put_back(folder: String, old: String, file: String, aside: String) -> bool:
	if not FileAccess.file_exists(folder.path_join(old)):
		return true
	if FileAccess.file_exists(folder.path_join(file)) and not _move(folder.path_join(file), aside):
		return false
	return _move(folder.path_join(old), folder.path_join(file))


## A virus scanner can hold a new file for a moment, so it tries a few times.
static func _move(from: String, to: String) -> bool:
	for i in 8:
		if DirAccess.rename_absolute(from, to) == OK:
			return true
		OS.delay_msec(120)
	return false


## What an earlier start left behind: "" for nothing, "back" for a swap that
## did not work out, "done" for one that did, "unsure" if the note is gone too.
static func state(folder: String, mine: String) -> String:
	var old := FileAccess.file_exists(folder.path_join(OLD_PACK))
	if old and not FileAccess.file_exists(folder.path_join(PACK)) or FileAccess.file_exists(folder.path_join(OLD_EXE)) and not FileAccess.file_exists(folder.path_join(EXE)):
		return "back"
	var note := ConfigFile.new()
	if note.load(folder.path_join(WORK).path_join(NOTE)) != OK:
		return "unsure" if old else ""
	if note.get_value("update", "from", "") == mine:
		return "back" if old else ""
	return "done"


## The texts can wait until the new version runs.
static func bring_texts(folder: String) -> void:
	for file: String in TEXTS:
		var fresh := folder.path_join(WORK).path_join(file)
		if FileAccess.file_exists(fresh):
			DirAccess.rename_absolute(fresh, folder.path_join(file))


## Deletes the work folder, and the old version if asked. Each file by its own
## name, so nothing else a player keeps there is ever touched. The note goes last.
static func clean(folder: String, old_too := false) -> bool:
	var work := folder.path_join(WORK)
	var paths := ([ZIP, UNUSED] + needed()).map(func(file: String) -> String: return work.path_join(file))
	# A spare exe is no use without its .pck.
	if old_too or not FileAccess.file_exists(folder.path_join(OLD_PACK)) and FileAccess.file_exists(folder.path_join(EXE)):
		paths += [folder.path_join(OLD_EXE), folder.path_join(OLD_PACK)]
	var gone := true
	for path: String in paths:
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
			gone = false
	if gone and DirAccess.dir_exists_absolute(work):
		if FileAccess.file_exists(work.path_join(NOTE)):
			DirAccess.remove_absolute(work.path_join(NOTE))
		if DirAccess.get_files_at(work).is_empty() and DirAccess.get_directories_at(work).is_empty():
			DirAccess.remove_absolute(work)
	return gone
