extends BaseDialogueNode
class_name StartNode

func _ready() -> void:
	node_type = NodeType.START
	title = "Start"
	resizable = false

	#clear_all_slots()
	# Output FLOW on right slot 0
	set_slot(0, false, 0, Color.WHITE, true, 0, Color.WHITE)

func get_output_kind(_port: int) -> int:
	return PORT_FLOW

func get_input_kind(_port: int) -> int:
	return PORT_FLOW

func output_pin_name(_port: int) -> String:
	return "flow"