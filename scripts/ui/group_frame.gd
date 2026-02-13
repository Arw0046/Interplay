extends GraphNode
class_name GroupFrame

@export var group_id: String = ""
@export var title_text: String = "Group"
@export var notes: String = ""

var _title: LineEdit
var _notes: TextEdit
var _suppress := false

func _ready() -> void:
	resizable = true
	draggable = true
	z_index = -10
	title = "Group"

	if group_id == "":
		group_id = "g_%d" % Time.get_unix_time_from_system()

	var root := VBoxContainer.new()
	root.custom_minimum_size = Vector2(300, 180)
	add_child(root)

	_title = LineEdit.new()
	_title.placeholder_text = "Group title…"
	root.add_child(_title)

	_notes = TextEdit.new()
	_notes.custom_minimum_size = Vector2(0, 120)
	_notes.placeholder_text = "Notes…"
	_notes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_notes)

	_sync_ui()

	_title.focus_exited.connect(func():
		title_text = _title.text
	)
	_title.text_submitted.connect(func(_t: String):
		title_text = _title.text
	)

	_notes.focus_exited.connect(func():
		notes = _notes.text
	)

func _sync_ui() -> void:
	if _suppress: return
	_suppress = true
	_title.text = title_text
	_notes.text = notes
	_suppress = false