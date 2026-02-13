extends AcceptDialog
class_name FindDialog

var _ws: Node
var _query: LineEdit
var _results: ItemList

func setup(workspace: Node) -> void:
	_ws = workspace
	title = "Find"
	if get_child_count() == 0:
		_build()

func _build() -> void:
	var root := VBoxContainer.new()
	root.custom_minimum_size = Vector2(820, 520)
	add_child(root)

	var top := HBoxContainer.new()
	root.add_child(top)

	_query = LineEdit.new()
	_query.placeholder_text = "Search node name/id, speaker, text, effects…"
	_query.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_query)

	var btn := Button.new()
	btn.text = "Search"
	btn.pressed.connect(_do_search)
	top.add_child(btn)

	_results = ItemList.new()
	_results.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_results)

	_query.text_submitted.connect(func(_t: String): _do_search())
	_results.item_activated.connect(func(i: int):
		var node_name := String(_results.get_item_metadata(i))
		if node_name != "":
			_ws.focus_node_by_name(StringName(node_name))
	)

func refresh_and_open() -> void:
	_query.text = ""
	_results.clear()
	popup_centered()
	_query.grab_focus()

func _do_search() -> void:
	_results.clear()
	var q := _query.text.strip_edges().to_lower()
	if q.is_empty():
		return

	var graph: GraphEdit = _ws.get_graph()
	var count := 0

	for child in graph.get_children():
		if not (child is BaseDialogueNode):
			continue
		var n := child as BaseDialogueNode
		var hay := _blob(n).to_lower()
		if hay.find(q) != -1:
			_results.add_item("%s  (%s)" % [String(n.name), BaseDialogueNode.NodeType.keys()[n.node_type]])
			_results.set_item_metadata(_results.item_count - 1, String(n.name))
			count += 1

	if count == 0:
		_results.add_item("(No results)")
		_results.set_item_metadata(0, "")

func _blob(n: BaseDialogueNode) -> String:
	var parts: Array[String] = []
	parts.append(String(n.name))
	parts.append(n.node_id)
	parts.append(BaseDialogueNode.NodeType.keys()[n.node_type])

	if n is LineNode:
		parts.append((n as LineNode).speaker)
		parts.append((n as LineNode).line_text)
		parts.append((n as LineNode).text_key)
	elif n is ChoiceNode:
		parts.append((n as ChoiceNode).choice_text)
		parts.append((n as ChoiceNode).text_key)
	elif n is ConditionNode:
		var c := n as ConditionNode
		parts.append(ConditionNode.Kind.keys()[c.kind])
		parts.append(c.key)
		parts.append(ConditionNode.Op.keys()[c.op])
		parts.append(str(c.value))
		parts.append(str(c.flag_is_true))

	for e_any in n.effects_get():
		if typeof(e_any) == TYPE_DICTIONARY:
			var e: Dictionary = e_any
			parts.append(String(e.get("type","")))
			parts.append(String(e.get("key","")))
			parts.append(String(e.get("item_id","")))
			parts.append(String(e.get("quest_id","")))
	return " | ".join(parts)