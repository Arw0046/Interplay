extends BaseDialogueNode
class_name ConditionNode

enum Kind { SKILL, FLAG, ITEM }
enum Op { GE, GT, LE, LT, EQ, NE }

@export var kind: int = Kind.SKILL
@export var key: String = ""
@export var op: int = Op.GE
@export var value: int = 0
@export var flag_is_true: bool = true

var _kind_dd: OptionButton
var _key_edit: LineEdit
var _op_dd: OptionButton
var _value_spin: SpinBox
var _flag_true_check: CheckBox
var _suppress_ui := false

func _ready() -> void:
	node_type = NodeType.CONDITION
	title = "Condition"
	resizable = true
	custom_minimum_size = Vector2(320, 240)
	#clear_all_slots()
	# flow in/out
	set_slot(0, true, 0, Color.WHITE, true, 1, Color.WHITE)

func input_pin_name(_port: int) -> String:
	return "flow"

func output_pin_name(_port: int) -> String:
	return "flow"

func bind_ui(kind_dd: OptionButton, key_edit: LineEdit, op_dd: OptionButton, value_spin: SpinBox, flag_true_check: CheckBox) -> void:
	_kind_dd = kind_dd
	_key_edit = key_edit
	_op_dd = op_dd
	_value_spin = value_spin
	_flag_true_check = flag_true_check

	_sync_ui()

	var ur = func ur() -> UndoRedo:
		if has_meta("workspace"):
			var ws = get_meta("workspace")
			if ws != null and ws.has_method("get_undo_redo"):
				return ws.get_undo_redo()
		return null

	_kind_dd.item_selected.connect(func(i: int):
		if _suppress_ui: return
		var before := kind
		var after := i
		if before == after: return
		var u = ur.call()
		if u != null:
			u.create_action("Change condition kind")
			u.add_do_method(Callable(self, "_set_kind_raw").bind(after))
			u.add_undo_method(Callable(self, "_set_kind_raw").bind(before))
			u.commit_action()
		else:
			_set_kind_raw(after)
	)

	_op_dd.item_selected.connect(func(i: int):
		if _suppress_ui: return
		var before := op
		var after := i
		if before == after: return
		var u = ur.call()
		if u != null:
			u.create_action("Change condition op")
			u.add_do_method(Callable(self, "_set_op_raw").bind(after))
			u.add_undo_method(self, "_set_op_raw", before)
			u.commit_action()
		else:
			_set_op_raw(after)
	)

	_key_edit.focus_entered.connect(func():
		_key_edit.set_meta("_before_key", key)
	)

	var commit_key = func commit_key() -> void:
		if _suppress_ui: return
		if not _key_edit.has_meta("_before_key"): return
		var before := String(_key_edit.get_meta("_before_key"))
		var after := String(_key_edit.text)
		if before == after: return
		var u = ur.call()
		if u != null:
			u.create_action("Edit condition key")
			u.add_do_method(Callable(self, "_set_key_raw").bind(after))
			u.add_undo_method(Callable(self, "_set_key_raw").bind(before))
			u.commit_action()
		else:
			_set_key_raw(after)

	_key_edit.focus_exited.connect(commit_key)
	_key_edit.text_submitted.connect(func(_t: String): commit_key.call())

	_value_spin.value_changed.connect(func(_v: float):
		if _suppress_ui: return
		var before := value
		var after := int(_value_spin.value)
		if before == after: return
		var u = ur.call()
		if u != null:
			u.create_action("Edit condition value")
			u.add_do_method(Callable(self, "_set_value_raw").bind(after))
			u.add_undo_method(Callable(self, "_set_value_raw").bind(before))
			u.commit_action()
		else:
			_set_value_raw(after)
	)

	_flag_true_check.toggled.connect(func(v: bool):
		if _suppress_ui: return
		var before := flag_is_true
		var after := v
		if before == after: return
		var u = ur.call()
		if u != null:
			u.create_action("Toggle flag condition")
			u.add_do_method(Callable(self, "_set_flag_true_raw").bind(after))
			u.add_undo_method(Callable(self, "_set_flag_true_raw").bind(before))
			u.commit_action()
		else:
			_set_flag_true_raw(after)
	)

func _sync_ui() -> void:
	if _suppress_ui: return
	_suppress_ui = true
	_kind_dd.select(kind)
	_key_edit.text = key
	_op_dd.select(op)
	_value_spin.value = value
	_flag_true_check.button_pressed = flag_is_true
	_suppress_ui = false

func _set_kind_raw(v: int) -> void:
	kind = v; _touch(); _sync_ui()

func _set_key_raw(v: String) -> void:
	key = v; _touch(); _sync_ui()

func _set_op_raw(v: int) -> void:
	op = v; _touch(); _sync_ui()

func _set_value_raw(v: int) -> void:
	value = v; _touch(); _sync_ui()

func _set_flag_true_raw(v: bool) -> void:
	flag_is_true = v; _touch(); _sync_ui()

func get_output_kind(port: int) -> int:
	return PORT_DATA