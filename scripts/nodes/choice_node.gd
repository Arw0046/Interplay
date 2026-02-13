extends BaseDialogueNode
class_name ChoiceNode

@export var choice_text: String = ""
@export var consume: bool = false
@export var text_key: String = ""

var _choice_edit: LineEdit
var _consume_check: CheckBox
var _suppress_ui := false

func _ready() -> void:
	node_type = NodeType.CHOICE
	title = "Choice"
	resizable = true
	custom_minimum_size = Vector2(320, 200)
	#clear_all_slots()
	# flow in left slot 0; flow out right slot 0
	set_slot(0, true, 0, Color.WHITE, true, 0, Color.WHITE)

func refresh_ui_from_model() -> void:
	if is_instance_valid(_choice_edit):
		_choice_edit.text = choice_text
	if is_instance_valid(_consume_check):
		_consume_check.button_pressed = consume
	

func input_pin_name(_port: int) -> String:
	return "flow"

func output_pin_name(_port: int) -> String:
	return "flow"

func bind_ui(choice_edit: LineEdit, consume_check: CheckBox) -> void:
	_choice_edit = choice_edit
	_consume_check = consume_check

	_suppress_ui = true
	_choice_edit.text = choice_text
	_consume_check.button_pressed = consume
	_suppress_ui = false

	var ur = func ur() -> UndoRedo:
		if has_meta("workspace"):
			var ws = get_meta("workspace")
			if ws != null and ws.has_method("get_undo_redo"):
				return ws.get_undo_redo()
		return null

	# choice text (debounced)
	_choice_edit.focus_entered.connect(func():
		_choice_edit.set_meta("_before_choice_text", choice_text)
	)

	var commit_choice_text = func commit_choice_text() -> void:
		if _suppress_ui: return
		if not _choice_edit.has_meta("_before_choice_text"): return
		var before := String(_choice_edit.get_meta("_before_choice_text"))
		var after := String(_choice_edit.text)
		if before == after: return
		var u = ur.call()
		if u != null:
			u.create_action("Edit choice text")
			u.add_do_method(Callable(self, "_set_choice_text_raw").bind(after))
			u.add_undo_method(Callable(self, "_set_choice_text_raw").bind(before))
			u.commit_action()
		else:
			_set_choice_text_raw(after)

	_choice_edit.focus_exited.connect(commit_choice_text)
	_choice_edit.text_submitted.connect(func(_t: String): commit_choice_text.call())

	# consume toggle (single step)
	_consume_check.toggled.connect(func(v: bool):
		if _suppress_ui: return
		var before := consume
		var after := v
		if before == after: return
		var u = ur.call()
		if u != null:
			u.create_action("Toggle consume")
			u.add_do_method(Callable(self, "_set_consume_raw").bind(after))
			u.add_undo_method(Callable(self, "_set_consume_raw").bind(before))
			u.commit_action()
		else:
			_set_consume_raw(after)
	)

func _set_choice_text_raw(v: String) -> void:
	choice_text = v
	_touch()
	if _choice_edit != null and not _suppress_ui and _choice_edit.text != v:
		_suppress_ui = true
		_choice_edit.text = v
		_suppress_ui = false

func _set_consume_raw(v: bool) -> void:
	consume = v
	_touch()
	if _consume_check != null and not _suppress_ui and _consume_check.button_pressed != v:
		_suppress_ui = true
		_consume_check.button_pressed = v
		_suppress_ui = false