extends AcceptDialog
class_name IssuesDialog

var _ws: Node
var _list: ItemList

func setup(workspace: Node) -> void:
	_ws = workspace
	title = "Issues"
	if get_child_count() == 0:
		_build()

func _build() -> void:
	var root := VBoxContainer.new()
	root.custom_minimum_size = Vector2(820, 520)
	add_child(root)

	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.allow_reselect = true
	root.add_child(_list)

	_list.item_activated.connect(func(i: int):
		var node_name := String(_list.get_item_metadata(i))
		if node_name != "":
			_ws.focus_node_by_name(StringName(node_name))
	)

func show_result(result: Dictionary) -> void:
	_list.clear()
	var issues: Array = result.get("issues", [])

	if issues.is_empty():
		_list.add_item("No issues.")
		_list.set_item_metadata(0, "")
		popup_centered()
		return

	for it in issues:
		var sev := String(it.get("severity","warning"))
		var msg := String(it.get("message",""))
		var node := String(it.get("node",""))

		var prefix := "[E] " if sev == "error" else "[W] "
		var suffix := ("  (node: %s)" % node) if node != "" else ""
		_list.add_item(prefix + msg + suffix)
		_list.set_item_metadata(_list.item_count - 1, node)

	popup_centered()