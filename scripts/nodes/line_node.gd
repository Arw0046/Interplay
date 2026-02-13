extends BaseDialogueNode
class_name LineNode

@export var speaker: String = ""
@export var line_text: String = ""

# localization-ready fields
@export var speaker_key: String = ""
@export var text_key: String = ""

var _speaker_edit: LineEdit
var _text_edit: TextEdit
var _suppress_ui := false

func _ready() -> void:
	node_type = NodeType.LINE
	title = "Line"
	resizable = true
	custom_minimum_size = Vector2(340, 220)
	#clear_all_slots()
	# flow in (0) left, flow out (0) right
	set_slot(0, true, 0, Color.WHITE, true, 0, Color.WHITE)

func refresh_ui_from_model() -> void:
	if is_instance_valid(_speaker_edit):
		_speaker_edit.text = speaker
	if is_instance_valid(_text_edit):
		_text_edit.text = line_text

func input_pin_name(_port: int) -> String:
	return "flow"

func output_pin_name(_port: int) -> String:
	return "flow"

func bind_ui(speaker_edit: LineEdit, text_edit: TextEdit) -> void:
	_speaker_edit = speaker_edit
	_text_edit = text_edit

	_suppress_ui = true
	_speaker_edit.text = speaker
	_text_edit.text = line_text
	_suppress_ui = false

	# Speaker (debounced)
	_speaker_edit.focus_entered.connect(func():
		_speaker_edit.set_meta("_before_speaker", speaker)
	)

	_speaker_edit.focus_exited.connect(_commit_speaker)
	_speaker_edit.text_submitted.connect(func(_t: String): _commit_speaker())

	# Line text (debounced)
	_text_edit.focus_entered.connect(func():
		_text_edit.set_meta("_before_line_text", line_text)
	)

	_text_edit.focus_exited.connect(_commit_text)

func _get_undo_redo() -> UndoRedo:
	if has_meta("workspace"):
		var ws = get_meta("workspace")
		if ws != null and ws.has_method("get_undo_redo"):
			return ws.get_undo_redo()
	return null

func _commit_speaker() -> void:
	if _suppress_ui: return
	if not _speaker_edit.has_meta("_before_speaker"): return
	var before := String(_speaker_edit.get_meta("_before_speaker"))
	var after := String(_speaker_edit.text)
	if before == after: return
	var u := _get_undo_redo()
	if u != null:
		u.create_action("Edit speaker")
		u.add_do_method(_set_speaker_raw.bind(after))
		u.add_undo_method(_set_speaker_raw.bind(before))
		u.commit_action()
	else:
		_set_speaker_raw(after)

func _commit_text() -> void:
	if _suppress_ui: return
	if not _text_edit.has_meta("_before_line_text"): return
	var before := String(_text_edit.get_meta("_before_line_text"))
	var after := String(_text_edit.text)
	if before == after: return
	var u := _get_undo_redo()
	if u != null:
		u.create_action("Edit line text")
		u.add_do_method(_set_line_text_raw.bind(after))
		u.add_undo_method(_set_line_text_raw.bind(before))
		u.commit_action()
	else:
		_set_line_text_raw(after)

func _set_speaker_raw(v: String) -> void:
	speaker = v
	_touch()
	if _speaker_edit != null and not _suppress_ui and _speaker_edit.text != v:
		_suppress_ui = true
		_speaker_edit.text = v
		_suppress_ui = false

func _set_line_text_raw(v: String) -> void:
	line_text = v
	_touch()
	if _text_edit != null and not _suppress_ui and _text_edit.text != v:
		_suppress_ui = true
		_text_edit.text = v
		_suppress_ui = false