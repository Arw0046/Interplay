extends BaseDialogueNode
class_name BranchNode

func _ready() -> void:
	node_type = NodeType.BRANCH
	title = "Branch"
	resizable = false
	custom_minimum_size = Vector2(240, 150)

	_build_rows()
	clear_all_slots()
	# slot 0: flow in left, pass out right
	set_slot(0, true, 0, Color.WHITE, true, 0, Color.WHITE)
	set_slot_enabled_left(0, true)
	set_slot_enabled_right(0, true)
	# slot 1: condition in (data) left only
	set_slot(1, true, 1, Color.WHITE, false, 0, Color.WHITE)
	set_slot_enabled_left(1, true)
	set_slot_enabled_right(1, true)

func _build_rows() -> void:
	for c in get_children():
		if c is Control:
			c.queue_free()
		
	var root = VBoxContainer.new()
	root.name = "Rows"
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(root)

	var row0 = HBoxContainer.new()
	root.name = "Row0"
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row0.custom_minimum_size = Vector2(0, 32)
	add_child(row0)

	var row1 = HBoxContainer.new()
	root.name = "Row1"
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.custom_minimum_size = Vector2(0, 32)
	add_child(row1)

func get_input_kind(port: int) -> int:
	if port == 1:
		return PORT_DATA
	return PORT_FLOW

func get_output_kind(port: int) -> int:
	if port in [0, 1]:
		return PORT_FLOW
	return PORT_FLOW

func input_pin_name(port: int) -> String:
	return "cond" if port == 1 else "flow"

func output_pin_name(port: int) -> String:
	if port == 0: return "pass"
	if port == 1: return "fail"
	return "flow"