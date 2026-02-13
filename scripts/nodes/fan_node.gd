extends BaseDialogueNode
class_name FanNode

func _ready() -> void:
	node_type = NodeType.FAN
	title = "Fan"
	resizable = false
	custom_minimum_size = Vector2(200, 120)
	#clear_all_slots()
	# flow in (0)
	set_slot(0, true, 0, Color.WHITE, true, 0, Color.WHITE)
	# extra flow outs: allow many, use ports 0..7
	for i in range(1, 8):
		add_child(Control.new()) # dummy to keep slot indices stable
		set_slot(i, false, 0, Color.WHITE, true, 0, Color.WHITE)

func get_input_kind(_port: int) -> int:
	return PORT_FLOW

func get_output_kind(_port: int) -> int:
	return PORT_FLOW

func input_pin_name(_port: int) -> String:
	return "flow"

func output_pin_name(port: int) -> String:
	return "flow_%d" % port