extends GraphNode
class_name BaseDialogueNode

signal node_changed

const PORT_FLOW := 0
const PORT_DATA := 1

enum NodeType { START, LINE, FAN, CHOICE, CONDITION, BRANCH, END }

@export var node_id: String = ""
@export var node_type: NodeType = NodeType.LINE

# node-level effects (runtime + editor)
@export var effects: Array = [] # Array[Dictionary]

func _ready() -> void:
	if node_id == "":
		node_id = "n_%d" % Time.get_unix_time_from_system()

func _touch() -> void:
	emit_signal("node_changed")

func refresh_ui_from_model() -> void:
	pass

func effects_get() -> Array:
	return effects

func effects_copy() -> Array:
	return effects_get().duplicate(true)

func _set_effects_raw(arr: Array) -> void:
	effects = arr.duplicate(true)
	_touch()

# --- Port semantics ---
# Override in subclasses if needed.
func get_input_kind(_port: int) -> int:
	return PORT_FLOW

func get_output_kind(_port: int) -> int:
	return PORT_FLOW

func input_pin_name(port: int) -> String:
	# Used for export. Keep stable names.
	return "in_%d" % port

func output_pin_name(port: int) -> String:
	return "out_%d" % port

"""func clear_all_slots() -> void:
	for i in range(get_input_port_count()):
		set_slot_enabled_left(i, false)
		set_slot_enabled_right(i, false)"""