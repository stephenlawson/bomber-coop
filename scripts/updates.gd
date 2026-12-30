extends Node
## Looks for a newer version of the game and installs it when the player says
## so. Autoloaded as Updates. The start screen shows it, see update_notice.gd.
##
## Asks GitHub once per start of the game, and never in a test, in a build
## without a version number or with any option after "--". The one exception is a
## pretend GitHub on this PC:   ... -- --update-server=http://127.0.0.1:8000

signal changed                 # there is something new to show

const ASK := "https://api.github.com/repos/stephenlawson/bomber-coop/releases/latest"
const FILES := "https://github.com/stephenlawson/bomber-coop/releases/download/"
const PAGE := "https://github.com/stephenlawson/bomber-coop/releases/latest"
const WHO := "User-Agent: bomber-coop-game"
const PATIENCE := 30000        # ms without a single byte
const KEEP_OLD := 20.0         # seconds the old files stay, until the new ones are surely on the disk

const LOST := "The download stopped. Check your internet connection and try again."
const DAMAGED := "The download arrived damaged, so nothing was changed. Try again, or get it from the download page."
const ODD := "The download is not what the game expected, so nothing was changed. Get it from the download page."
const NO_ROOM := "There is not enough room on this drive. Free %d MB and try again."
const NO_FOLDER := "The game cannot write in its own folder. Move the whole folder somewhere else, like your Documents, and try again."
const IN_USE := "Windows is still using one of the game's files, so the old version stays. Close other copies of the game and try again."
const BY_HAND := "This one cannot install itself. Get it from the download page and unzip it like the first time."

var release := {}              # the newer version, or empty
var later := false             # the player does not want it now
var busy := false
var note := ""                 # what is happening, or what went wrong
var got := 0                   # bytes so far

var _mine := UpdateFiles.version()
var _here := OS.get_executable_path().get_base_dir()
var _server := ""
var _asked := false
var _old := false             # the version before this one still lies there
var _stop := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var pretend := Args.text("update-server")
	if RegEx.create_from_string("^http://127\\.0\\.0\\.1:\\d{1,5}$").search(pretend):
		_server = pretend
	if UpdateFiles.is_release(_mine):
		_tidy()


## Finishes or undoes what an earlier start began.
func _tidy() -> void:
	match UpdateFiles.state(_here, _mine):
		"back":
			# Not before everything is loaded: this moves the file it comes from.
			for i in 3:
				await get_tree().process_frame
			if UpdateFiles.roll_back(_here, OS.get_executable_path().get_file() == UpdateFiles.OLD_EXE):
				_start_again()
				get_tree().quit()
			return                   # if a file is in use, the next start tries again
		"done":
			UpdateFiles.bring_texts(_here)
			_old = true
		"":
			_sweep()
	# Windows can hold a file for a while, so it tries more than once.
	for i in 5:
		await get_tree().create_timer(KEEP_OLD).timeout
		if not busy and _sweep():
			return


## Deletes what is left of the last update.
func _sweep() -> bool:
	var gone := UpdateFiles.clean(_here, _old)
	_old = _old and not gone
	return gone


## For the corner of the start screen.
func title() -> String:
	return "Version " + _mine.trim_prefix("v") if _mine != "" else "Running from the source"


func mine() -> String:
	return _mine


func _may_ask() -> bool:
	if not UpdateFiles.is_release(_mine) or not Prefs.of("updates"):
		return false
	return _server != "" or Args.values.is_empty() and DisplayServer.get_name() != "headless" and not OS.has_feature("movie")


## Whether the start screen has something to show.
func wanted() -> bool:
	return not release.is_empty() and not later


## Whether the game can do it alone. The exe must still have its own name.
func can_install() -> bool:
	return release.get("url", "") != "" and release.sum != "" and release.size > 0 and OS.get_executable_path().get_file() == UpdateFiles.EXE


## Quiet in every way: no answer, or a strange one, is just no news.
func check() -> void:
	if _asked or not _may_ask():
		return
	_asked = true
	var ask := HTTPRequest.new()
	ask.use_threads = true
	ask.timeout = 15.0
	ask.max_redirects = 0
	ask.body_size_limit = 1 << 20
	add_child(ask)
	if ask.request(_server + "/latest" if _server != "" else ASK, [WHO, "Accept: application/vnd.github+json"]) == OK:
		var answer: Array = await ask.request_completed
		if answer[0] == HTTPRequest.RESULT_SUCCESS and answer[1] == 200:
			var found := UpdateFiles.read_release(answer[3].get_string_from_utf8(), _server + "/" if _server != "" else FILES)
			if UpdateFiles.is_newer(found.get("version", ""), _mine):
				release = found
				changed.emit()
	ask.queue_free()


func put_off() -> void:
	later = true
	changed.emit()


func cancel() -> void:
	_stop = true


# --- installing ---------------------------------------------------------------

func install() -> void:
	if busy or not can_install():
		return
	busy = true
	_stop = false
	got = 0
	_say("Downloading")
	var wrong := await _get_and_swap()
	if wrong == "" and not _stop:
		return                       # the new version is starting
	_sweep()
	busy = false
	_say(wrong if not _stop else "")


func _say(what: String) -> void:
	note = what
	changed.emit()


## Returns what to tell the player if it did not work out.
func _get_and_swap() -> String:
	var work := _here.path_join(UpdateFiles.WORK)
	_sweep()
	if not DirAccess.dir_exists_absolute(work) and DirAccess.make_dir_absolute(work) != OK:
		return NO_FOLDER
	# Room for the zip and for what is in it.
	var short: int = int(release.size * 3.2) - DirAccess.open(work).get_space_left()
	if short > 0:
		return NO_ROOM % ceili(short / 1e6)
	var zip := work.path_join(UpdateFiles.ZIP)
	var wrong := await _download(release.url, zip)
	if wrong != "" or _stop:
		return wrong
	_say("Checking")
	if FileAccess.get_size(zip) != release.size or await _aside(func() -> String: return FileAccess.get_sha256(zip)) != release.sum:
		return DAMAGED
	if _stop:
		return ""
	_say("Unpacking")
	match await _aside(UpdateFiles.unpack.bind(_here, func() -> bool: return _stop)):
		UpdateFiles.STRANGE:
			return ODD
		UpdateFiles.FULL:
			return NO_ROOM % ceili(release.size * 3.2 / 1e6)
	var new_exe: bool = await _aside(func() -> bool:
		return FileAccess.get_sha256(work.path_join(UpdateFiles.EXE)) != FileAccess.get_sha256(_here.path_join(UpdateFiles.EXE)))
	if _stop:
		return ""
	Prefs.save()
	# From here to the restart nothing waits: the game's own file has changed.
	if not UpdateFiles.swap(_here, _mine, release.version, new_exe):
		return IN_USE
	if not _start_again():
		UpdateFiles.roll_back(_here)
		return IN_USE
	return ""


func _download(url: String, to: String) -> String:
	for i in 5:
		var ask := HTTPRequest.new()
		ask.use_threads = true
		ask.max_redirects = 0         # we look where it leads first
		ask.accept_gzip = false
		ask.download_file = to
		ask.body_size_limit = release.size
		add_child(ask)
		var answer := await _wait_for(ask, url)
		ask.queue_free()
		if _stop:
			return ""
		if answer.is_empty():
			return LOST
		if answer[1] in [301, 302, 303, 307, 308]:
			url = _leads_to(answer[2])
			if url == "":
				return ODD
			continue
		match answer[0]:
			HTTPRequest.RESULT_SUCCESS:
				if answer[1] != 200:
					return LOST
				return "" if FileAccess.get_size(to) >= release.size else LOST
			HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED:
				return DAMAGED
			HTTPRequest.RESULT_DOWNLOAD_FILE_CANT_OPEN:
				return NO_FOLDER
			HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR:
				return NO_ROOM % ceili(release.size * 3.2 / 1e6)
		return LOST
	return LOST


## Like request_completed, but gives up when the player cancels or nothing has
## arrived for a while. Then it returns nothing.
func _wait_for(ask: HTTPRequest, url: String) -> Array:
	var answer := []
	ask.request_completed.connect(func(result: int, code: int, headers: PackedStringArray, _body: PackedByteArray) -> void:
		answer.assign([result, code, headers]))
	if ask.request(url, [WHO]) != OK:
		return []
	var last := Time.get_ticks_msec()
	while answer.is_empty():
		await get_tree().process_frame
		if ask.get_downloaded_bytes() != got:
			got = ask.get_downloaded_bytes()
			last = Time.get_ticks_msec()
		if _stop or Time.get_ticks_msec() - last > PATIENCE:
			ask.cancel_request()
			break
	return answer


## GitHub keeps the files at another address. Only a safe connection will do,
## and the checksum tells whether the right file came from there.
func _leads_to(headers: PackedStringArray) -> String:
	for line in headers:
		if line.to_lower().begins_with("location:"):
			var url := line.substr(9).strip_edges()
			if url.begins_with(_server + "/" if _server != "" else "https://"):
				return url
	return ""


## Runs something slow beside the game, so the screen does not freeze.
func _aside(work: Callable) -> Variant:
	var out := []
	var task := WorkerThreadPool.add_task(func() -> void: out.append(work.call()))
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	return out[0]


func _start_again() -> bool:
	var mine_ := OS.get_cmdline_user_args()
	if OS.create_process(_here.path_join(UpdateFiles.EXE), (["--"] + Array(mine_)) if not mine_.is_empty() else []) <= 0:
		return false
	get_tree().quit()
	return true
