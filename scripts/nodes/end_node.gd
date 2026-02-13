extends BaseDialogueNode
class_name EndNode

func _ready() -> void:
	node_type = NodeType.END
	title = "End"
	resizable = false

	#clear_all_slots()
	# Input FLOW on left slot 0
	set_slot(0, true, 0, Color.WHITE, false, 0, Color.WHITE)

func get_input_kind(_port: int) -> int:
	return PORT_FLOW

func get_output_kind(_port: int) -> int:
	return PORT_FLOW

func input_pin_name(_port: int) -> String:
	return "flow"