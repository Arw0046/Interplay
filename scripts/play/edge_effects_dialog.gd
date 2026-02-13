extends AcceptDialog
class_name EdgeEffectsDialog

const EffectsListEditor = preload("res://scripts/play/effects_list_editor.gd")

var _ws: Node
var _graph: GraphEdit

var _edge_dd: OptionButton
var _info: Label
var _editor: EffectsListEditor

func setup(workspace: Node) -> void:
	_ws = workspace
	_graph = _ws.get_graph()
	title = "Edge Effects"
	if get_child_count() == 0:
		_build_ui()

func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.custom_minimum_size = Vector2(820, 520)
	add_child(root)

	var top := HBoxContainer.new()
	root.add_child(top)

	_edge_dd = OptionButton.new()
	_edge_dd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_edge_dd)

	var btn_refresh := Button.new()
	btn_refresh.text = "Refresh"
	btn_refresh.pressed.connect(_refresh_dropdown)
	top.add_child(btn_refresh)

	_info = Label.new()
	_info.modulate.a = 0.8
	root.add_child(_info)

	root.add_child(HSeparator.new())

	_editor = EffectsListEditor.new()
	_editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_editor)

	_edge_dd.item_selected.connect(func(_i: int):
		_load_selected_edge()
	)

func refresh_and_open() -> void:
	_refresh_dropdown()
	popup_centered()

func _refresh_dropdown() -> void:
	_edge_dd.clear()
	var conns := _graph.get_connection_list()
	if conns.is_empty():
		_edge_dd.add_item("(No connections)")
		_info.text = "Create connections first."
		_editor.set_effects([], func(_arr): pass)
		return

	for c in conns:
		var label := "%s:%d  →  %s:%d" % [
			String(c["from_node"]), int(c["from_port"]),
			String(c["to_node"]), int(c["to_port"])
		]
		_edge_dd.add_item(label)

	_edge_dd.select(0)
	_load_selected_edge()

func _load_selected_edge() -> void:
	var conns = _graph.get_connection_list()
	if conns.is_empty():
		return
	var idx = _edge_dd.selected
	if idx < 0 or idx >= conns.size():
		return

	var c = conns[idx]
	var from_node: StringName = c["from_node"]
	var to_node: StringName = c["to_node"]
	var fp = int(c["from_port"])
	var tp = int(c["to_port"])

	var k = _ws.edge_key(from_node, fp, to_node, tp)
	var dict: Dictionary = _ws.edge_effects
	var effects: Array = dict.get(k, [])

	_info.text = "Edge key: %s" % k
	_editor.set_effects(effects, func(new_arr: Array):_ws.set_edge_effects_for(k, new_arr))

	