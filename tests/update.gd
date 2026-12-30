extends "res://tests/keys.gd"
## The updater: comparing versions, reading a release, checking the zip, and
## swapping files, also when it stops halfway. With small files, no network.
##   godot --headless --path . -- --keys=update
##
## In a packed game it can also press the real buttons, against a pretend GitHub
## on this PC (tests/update_test.py does all of that):
##   ... -- --keys=update --update-server=http://127.0.0.1:8000 --do=install --out=folder
## --do can be look, install, cancel or later.

const START := "https://github.com/stephenlawson/bomber-coop/releases/download/"
const SUM := "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"

var _folder := OS.get_user_data_dir().path_join("update_test")


func _run() -> void:
	if Args.has("update-server"):
		await _press()
		return
	_versions()
	_releases()
	_zips()
	_swaps()
	await _quiet()
	print("version ", Updates.mine())
	print("UPDATE PASS" if _bad == 0 else "UPDATE FAIL: %d" % _bad)
	get_tree().quit(0 if _bad == 0 else 1)


func _versions() -> void:
	for pair: Array in [["v0.9", "v0.8"], ["v0.10", "v0.9"], ["v1.0", "v0.99"], ["v0.8.1", "v0.8"], ["v2", "v1.9.9"]]:
		_check(UpdateFiles.is_newer(pair[0], pair[1]) and not UpdateFiles.is_newer(pair[1], pair[0]), "%s is newer than %s" % pair)
	_check(not UpdateFiles.is_newer("v0.8", "v0.8") and not UpdateFiles.is_newer("v0.8.0", "v0.8"), "the same version is not newer")
	for name: String in ["2026-12-30-4b67691", "2026-12-30-4b67691-changed", "", "0.9", "v", "v0.9-beta", "v1.2.3.4.5", "v../9"]:
		_check(not UpdateFiles.is_release(name) and not UpdateFiles.is_newer(name, "v0.1") and not UpdateFiles.is_newer("v9", name), "\"%s\" is not a release" % name)


func _answer(change: Dictionary = {}) -> String:
	var file := {"name": UpdateFiles.ZIP, "size": 275822014, "digest": "sha256:" + SUM, "browser_download_url": START + "v0.9/" + UpdateFiles.ZIP}
	file.merge(change, true)
	return JSON.stringify({"tag_name": "v0.9", "body": "## Download\n\nHere.\n\n## New in v0.9\n\n- **Fog.** See `docs` or [the page](https://example.com).\r\n- Rain\n\nAll need it.\n\n## Start\n\nUnzip.",
		"assets": [{"name": "Source.zip", "size": 5}, file]})


func _releases() -> void:
	var good := UpdateFiles.read_release(_answer(), START)
	_check(good.version == "v0.9" and good.size == 275822014 and good.sum == SUM and good.url == START + "v0.9/Bomber-Co-op.zip", "reads a release")
	_check(good.news == "•  Fog. See docs or the page.\n•  Rain\n\nAll need it.", "and only what is new: %s" % good.news.c_escape())
	_check(UpdateFiles.news("No such part") == "", "notes without that part are no problem")
	_check(UpdateFiles.read_release(_answer({"digest": null}), START).sum == "" and UpdateFiles.read_release(_answer({"digest": "md5:123"}), START).sum == "", "no checksum, or a strange one, counts as none")
	for url: String in ["http://github.com/stephenlawson/bomber-coop/releases/download/v0.9/Bomber-Co-op.zip", "https://example.com/Bomber-Co-op.zip",
			START + "../../../../other/game/Bomber-Co-op.zip", START + "v0.7/Bomber-Co-op.zip"]:
		_check(UpdateFiles.read_release(_answer({"browser_download_url": url}), START).url == "", "will not download %s" % url)
	for text: String in ["", "[]", "<html>", "{\"message\": \"API rate limit exceeded\"}", "{\"tag_name\": 9}", "{\"tag_name\": \"../v9\"}"]:
		_check(UpdateFiles.read_release(text, START).is_empty(), "no news in %s" % text)
	_check(UpdateFiles.read_release("{\"tag_name\": \"v0.9\", \"assets\": [3, {\"name\": 4}]}", START).url == "", "a release without the zip has to be fetched by hand")
	_check(Updates.ASK.begins_with("https://") and Updates.FILES == START and Updates.PAGE.begins_with("https://github.com/stephenlawson/bomber-coop/"), "only the game's own addresses")


func _zips() -> void:
	var good := UpdateFiles.needed().map(func(file: String) -> String: return "Bomber Co-op/" + file)
	_check(UpdateFiles.is_ours(PackedStringArray(good)) and UpdateFiles.is_ours(PackedStringArray(["Bomber Co-op/"] + good + ["Bomber Co-op/More.txt"])), "a proper zip")
	for name: String in ["../evil.txt", "Bomber Co-op/../evil.txt", "Bomber Co-op/..\\evil.txt", "/evil.txt", "C:/evil.txt", "Bomber Co-op/C:evil.txt", "Other/evil.txt", "evil.txt",
			"Bomber Co-op/sub/evil.txt", "Bomber Co-op/evil.dll", "Bomber Co-op/Credits.txt"]:
		_check(not UpdateFiles.is_ours(PackedStringArray(good + [name])), "refuses a zip that also has %s" % name)
	_check(not UpdateFiles.is_ours(PackedStringArray(good.slice(1))), "or lacks a file")
	if DirAccess.dir_exists_absolute("res://tools/package"):
		var texts := Array(DirAccess.get_files_at("res://tools/package")) + ["Credits.txt"]
		texts.sort()
		_check(texts == UpdateFiles.TEXTS, "tools/build.py packs the same texts: %s" % ", ".join(texts))


# --- swapping, with small files ------------------------------------------------

func _put(file: String, text: String) -> void:
	var out := FileAccess.open(_folder.path_join(file), FileAccess.WRITE)
	out.store_string(text)
	out.close()


func _in(file: String) -> String:
	return FileAccess.get_file_as_string(_folder.path_join(file)) if FileAccess.file_exists(_folder.path_join(file)) else "-"


func _wipe(folder: String) -> void:
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	for inner in DirAccess.get_directories_at(folder):
		_wipe(folder.path_join(inner))
	DirAccess.remove_absolute(folder)


## An old game, a new one unpacked beside it, and something of the player's.
func _fresh() -> void:
	if DirAccess.dir_exists_absolute(_folder):
		_wipe(_folder)
	DirAccess.make_dir_recursive_absolute(_folder.path_join(UpdateFiles.WORK))
	_put("my notes.txt", "mine")
	for file: String in UpdateFiles.needed():
		_put(file, "old")
		_put(UpdateFiles.WORK.path_join(file), "new")


func _is_all(text: String, files: Array) -> bool:
	return files.all(func(file: String) -> bool: return _in(file) == text)


func _is_clean() -> bool:
	return _in("my notes.txt") == "mine" and DirAccess.get_files_at(_folder).size() == 6 and DirAccess.get_directories_at(_folder).is_empty()


func _swaps() -> void:
	for new_exe: bool in [true, false]:
		_fresh()
		_check(UpdateFiles.swap(_folder, "v0.8", "v0.9", new_exe), "swap, with %s exe" % ("a new" if new_exe else "the same"))
		_check(_in(UpdateFiles.PACK) == "new" and _in(UpdateFiles.OLD_PACK) == "old" and _in(UpdateFiles.EXE) == ("new" if new_exe else "old"), "the old files wait beside the new ones")
		_check(UpdateFiles.state(_folder, "v0.9") == "done" and UpdateFiles.state(_folder, "v0.8") == "back", "both versions know what to do next")
		UpdateFiles.bring_texts(_folder)
		_check(_is_all("new", UpdateFiles.TEXTS) and UpdateFiles.clean(_folder, true) and _is_clean(), "then only the new version is left, and the player's own file")
		_check(UpdateFiles.state(_folder, "v0.9") == "", "nothing more to do")
	# The power goes after each step.
	var steps := [[UpdateFiles.PACK, UpdateFiles.OLD_PACK], [UpdateFiles.EXE, UpdateFiles.OLD_EXE],
		[UpdateFiles.WORK.path_join(UpdateFiles.EXE), UpdateFiles.EXE], [UpdateFiles.WORK.path_join(UpdateFiles.PACK), UpdateFiles.PACK]]
	for many in steps.size() + 1:
		_fresh()
		_put(UpdateFiles.WORK.path_join(UpdateFiles.NOTE), "[update]\nfrom=\"v0.8\"\nto=\"v0.9\"\n")
		for i in many:
			DirAccess.rename_absolute(_folder.path_join(steps[i][0]), _folder.path_join(steps[i][1]))
		var starts := _in(UpdateFiles.EXE) != "-" and (_in(UpdateFiles.PACK) != "-" or _in(UpdateFiles.OLD_PACK) != "-") or _in(UpdateFiles.OLD_EXE) != "-" and _in(UpdateFiles.OLD_PACK) != "-"
		var next := UpdateFiles.state(_folder, "v0.8")
		_check(starts and next == ("" if many == 0 else "back"), "cut off after step %d: a game that starts, and it knows (%s)" % [many, next])
		_check(UpdateFiles.roll_back(_folder, many == 2) and _is_all("old", UpdateFiles.needed()) and UpdateFiles.state(_folder, "v0.8") == "", "it puts the old version back")
		_check(UpdateFiles.clean(_folder) and _is_clean(), "and cleans up")
	# The note is lost too.
	_fresh()
	UpdateFiles.swap(_folder, "v0.8", "v0.9", false)
	DirAccess.remove_absolute(_folder.path_join(UpdateFiles.WORK).path_join(UpdateFiles.NOTE))
	_check(UpdateFiles.state(_folder, "v0.8") == "unsure" and UpdateFiles.clean(_folder) and _in(UpdateFiles.OLD_PACK) == "old", "without the note, the old files stay")
	# Something holds a file.
	for held: String in [UpdateFiles.PACK, UpdateFiles.WORK.path_join(UpdateFiles.PACK), UpdateFiles.WORK.path_join(UpdateFiles.EXE)]:
		_fresh()
		var hold := FileAccess.open(_folder.path_join(held), FileAccess.READ)
		_check(not UpdateFiles.swap(_folder, "v0.8", "v0.9", true) and _is_all("old", UpdateFiles.needed()) and _in(UpdateFiles.OLD_PACK) == "-" and _in(UpdateFiles.OLD_EXE) == "-", "%s in use: all as before" % held)
		hold.close()
	_wipe(_folder)


## A test must not ask GitHub anything.
func _quiet() -> void:
	Updates.check()
	await _wait(0.5)
	_check(not Updates._asked and Updates.release.is_empty() and Updates.get_child_count() == 0, "no network in a test")
	_check(game._menu != null and game._menu._box.visible and not game._menu._notice.visible, "and no notice on the start screen")


# --- pressing the real buttons ----------------------------------------------------

func _tell(what: String) -> void:
	print(what)
	var path := Args.text("out").path_join("log.txt")
	var log_ := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	log_.seek_end()
	log_.store_line("%s: %s" % [Updates.mine(), what])
	log_.close()


func _picture(what: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await _wait(0.4)
	await RenderingServer.frame_post_draw
	var size := get_window().size
	get_viewport().get_texture().get_image().save_jpg(Args.text("out").path_join("%s_%dx%d.jpg" % [what, size.x, size.y]), 0.92)


func _press_on(button: Button) -> void:
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = get_viewport().get_final_transform() * button.get_global_rect().get_center()
		click.global_position = click.position
		Input.parse_input_event(click)
		await _wait(0.1)


func _press() -> void:
	await _wait(3.0)
	var sheet: UpdateNotice = game._menu._notice
	_tell("notice %s, %s" % ["shown" if sheet.visible else "not shown", Updates.release.get("version", "nothing newer")])
	await _picture("start_" + Updates.mine())
	match Args.text("do") if sheet.visible else "":
		"install", "cancel":
			if not sheet._go.visible:
				_tell("no button to install: %s" % sheet._said.text)
			else:
				await _press_on(sheet._go)
				if not Updates.busy:
					_tell("the click did nothing: button %s, sheet %s, on it %s" % [sheet._go.get_global_rect(), sheet.get_global_rect(), get_viewport().gui_get_hovered_control()])
					await _picture("no_click")
				await _follow(sheet)
		"later":
			await _press_on(sheet._not_now)
			_tell("later: notice %s, menu %s" % ["shown" if sheet.visible else "gone", "there" if game._menu._box.visible else "gone"])
		"":
			await _wait(Updates.KEEP_OLD)
	_tell("end")
	get_tree().quit()


func _follow(sheet: UpdateNotice) -> void:
	var pictured := false
	var cancelled := false
	var slowest := 0.0
	while Updates.busy:
		await get_tree().process_frame
		slowest = maxf(slowest, get_process_delta_time())
		if Updates.got > Updates.release.size * 0.3 and not pictured:
			pictured = true
			_tell("%s, menu %s" % [sheet._said.text, "there" if game._menu._box.visible else "away"])
			await _picture("download")
			if Args.text("do") == "cancel" and not cancelled:
				cancelled = true
				await _press_on(sheet._not_now)
		if Updates.note == "Unpacking" and Args.text("do") == "cancel" and not cancelled:
			cancelled = true
			await _press_on(sheet._not_now)
	await _wait(0.3)
	_tell("said: \"%s\", button \"%s\", slowest frame %.2f s" % [Updates.note, sheet._go.text, slowest])
	await _picture("after")
