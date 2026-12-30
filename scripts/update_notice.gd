class_name UpdateNotice
extends PanelContainer
## The sheet on the start screen that says there is a newer version, and what
## happens while it is fetched. The work itself is in updates.gd.

const PALE := Color(0.93, 0.90, 0.80)
const DIM := Color(0.75, 0.74, 0.65)
const WARN := Color(0.93, 0.70, 0.42)
const WIDE := 460.0

var _title := _line(28, PALE)
var _about := _line(16, DIM)
var _news := _line(16, Color(0.90, 0.88, 0.79))
var _roll := ScrollContainer.new()
var _friends := _line(16, DIM)
var _said := _line(16, WARN)
var _bar := ProgressBar.new()
var _go := Button.new()
var _page := Button.new()
var _not_now := Button.new()


func _ready() -> void:
	add_theme_stylebox_override("panel", SettingsPanel.back(24))
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	add_child(list)
	_roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_news.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roll.add_child(_news)
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 10
	_friends.text = "Everyone in a flight needs the same version, so your friends need this one too."
	var low := HBoxContainer.new()
	low.add_theme_constant_override("separation", 8)
	for b: Button in [_go, _page, _not_now]:
		b.custom_minimum_size.y = 42
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# The usual ones hardly show on this dark sheet.
		for look: Array in [["normal", 0.09], ["hover", 0.16], ["pressed", 0.05]]:
			var face := SettingsPanel.back(8)
			face.bg_color = Color(PALE, look[1])
			b.add_theme_stylebox_override(look[0], face)
		low.add_child(b)
	_page.text = "Download page"
	_go.pressed.connect(Updates.install)
	_page.pressed.connect(func() -> void: OS.shell_open(Updates.PAGE))
	_not_now.pressed.connect(func() -> void:
		if Updates.busy:
			Updates.cancel()
		else:
			Updates.put_off())
	for part: Control in [_title, _about, _roll, _friends, _said, _bar, low]:
		list.add_child(part)
	Updates.changed.connect(_show)
	get_viewport().size_changed.connect(_fit)
	_show()


func _line(size_: int, color: Color) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", color)
	return l


func _show() -> void:
	if Updates.release.is_empty():
		return
	var alone := Updates.can_install()
	var failed := Updates.note != "" and not Updates.busy
	_title.text = "NEW VERSION " + Updates.release.version.trim_prefix("v")
	_about.text = "You have version %s." % Updates.mine().trim_prefix("v")
	if Updates.release.size > 0:
		_about.text += " The download is %s MB." % _mb(Updates.release.size)
	_news.text = Updates.release.news
	_said.text = Updates.note if failed or Updates.busy else Updates.BY_HAND
	_said.visible = failed or Updates.busy or not alone
	_said.add_theme_color_override("font_color", PALE if Updates.busy else WARN)
	_bar.visible = Updates.busy
	_go.visible = alone and not Updates.busy
	_go.text = "Try again" if failed else "Update now"
	_page.visible = failed or not alone
	_not_now.text = "Cancel" if Updates.busy else "Later"
	_fit()


func _process(_delta: float) -> void:
	if not Updates.busy:
		return
	_bar.max_value = Updates.release.size
	_bar.value = Updates.got
	_said.text = "Downloading: %s of %s MB" % [_mb(Updates.got), _mb(Updates.release.size)] if Updates.note == "Downloading" else Updates.note + "..."


static func _mb(bytes: int) -> String:
	return "%d" % roundi(bytes / 1e6)


## In the lower right corner. The news scrolls if there is too much of it, and
## on a narrow screen the sheet leaves room for the menu.
func _fit() -> void:
	var room := get_viewport_rect().size
	custom_minimum_size.x = minf(WIDE, room.x - 570.0)
	_roll.visible = _news.text != ""
	_roll.custom_minimum_size.y = 0.0
	await get_tree().process_frame
	_roll.custom_minimum_size.y = minf(_news.get_minimum_size().y, room.y - 110.0 - get_combined_minimum_size().y)
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	reset_size()
	position = room - size - Vector2(40, 56)
