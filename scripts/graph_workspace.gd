extends Control
signal graph_changed

@onready var graph: GraphEdit = %Graph

enum NodeType { START, LINE, FAN, CHOICE, CONDITION, BRANCH, END }

var undo_redo := UndoRedo.new()

var _find: FindDialog
var _issues: IssuesDialog
var _edge_fx_dialog: EdgeEffectsDialog
var _play_dialog: PlayDialog

var edge_effects: Dictionary = {} # key -> Array[Dictionary]

# drag/resize undo
var _dragging := false
var _drag_before_xform: Dictionary = {}

# last created for simple undo actions
var _last_added_name: StringName = ""
var _last_group_name: StringName = ""

func _ready() -> void:
	graph.connection_request.connect(_on_connection_request)
	graph.disconnection_request.connect(_on_disconnection_request)

	graph.set_meta("edge_effects", edge_effects)

	_find = FindDialog.new(); add_child(_find); _find.setup(self)
	_issues = IssuesDialog.new(); add_child(_issues); _issues.setup(self)
	_edge_fx_dialog = EdgeEffectsDialog.new(); add_child(_edge_fx_dialog); _edge_fx_dialog.setup(self)
	_play_dialog = PlayDialog.new(); add_child(_play_dialog); _play_dialog.setup(self)

	bind_workspace_to_all_nodes()

func get_undo_redo() -> UndoRedo:
	return undo_redo
	
func get_graph() -> GraphEdit:
	return graph

func _changed() -> void:
	emit_signal("graph_changed")

func _status(_t: String) -> void:
	pass

func bind_workspace_to_all_nodes() -> void:
	for child in graph.get_children():
		if child is GraphNode:
			child.set_meta("workspace", self)

func clear_graph() -> void:
	for c in graph.get_children():
		if c is GraphNode:
			c.queue_free()
	graph.clear_connections()
	edge_effects = {}
	graph.set_meta("edge_effects", edge_effects)
	_changed()

func spawn_node(t: int) -> void:
	# only one start
	if t == NodeType.START:
		for c in graph.get_children():
			if c is BaseDialogueNode and (c as BaseDialogueNode).node_type == BaseDialogueNode.NodeType.START:
				return

	var pos := graph.scroll_offset + graph.get_local_mouse_position()

	undo_redo.create_action("Add node")
	undo_redo.add_do_method(_do_add_node.bindv([t, pos]))
	undo_redo.add_undo_method(_undo_add_node_last.bind())
	undo_redo.commit_action()

func _do_add_node(t: int, pos: Vector2) -> void:
	var n := NodeFactory.make_node(t as BaseDialogueNode.NodeType, graph, pos)
	_last_added_name = n.name
	n.set_meta("workspace", self)
	n.node_changed.connect(func(): _changed())
	_changed()

func _undo_add_node_last() -> void:
	if _last_added_name == "":
		return
	var n := graph.get_node_or_null(NodePath(String(_last_added_name)))
	if n is GraphNode:
		for c in graph.get_connection_list():
			if c["from_node"] == _last_added_name or c["to_node"] == _last_added_name:
				graph.disconnect_node(c["from_node"], int(c["from_port"]), c["to_node"], int(c["to_port"]))
		n.queue_free()
	_changed()

func delete_selected_nodes() -> void:
	var sel := _get_selected_graph_nodes()
	if sel.is_empty(): return

	var snapshot := GraphSerializer.snapshot_selection(graph, sel)
	undo_redo.create_action("Delete nodes")
	undo_redo.add_do_method(_do_delete_selection.bind(snapshot))
	undo_redo.add_undo_method(_undo_delete_selection.bind(snapshot))
	undo_redo.commit_action()

func _do_delete_selection(snapshot: Dictionary) -> void:
	GraphSerializer.apply_delete_snapshot(graph, snapshot)
	# remove edge effects for internal edges
	for k in (snapshot.get("edge_effects", {}) as Dictionary).keys():
		edge_effects.erase(String(k))
	graph.set_meta("edge_effects", edge_effects)
	_changed()

func _undo_delete_selection(snapshot: Dictionary) -> void:
	GraphSerializer.apply_restore_snapshot(graph, snapshot)
	# restore edge effects
	for k in (snapshot.get("edge_effects", {}) as Dictionary).keys():
		edge_effects[String(k)] = (snapshot["edge_effects"][k] as Array).duplicate(true)
	graph.set_meta("edge_effects", edge_effects)
	bind_workspace_to_all_nodes()
	_changed()

func create_group_from_selection() -> void:
	var sel := _get_selected_graph_nodes()
	if sel.is_empty(): return

	var bounds := _selection_bounds(sel)
	var pos := bounds.position - Vector2(40,40)
	var group_size := bounds.size + Vector2(80,80)

	undo_redo.create_action("Create group")
	undo_redo.add_do_method(_do_create_group.bindv([pos, group_size]))
	undo_redo.add_undo_method(_undo_create_group_last.bind())
	undo_redo.commit_action()

func _do_create_group(pos: Vector2, group_size: Vector2) -> void:
	var g: GroupFrame = GroupFrame.new()
	g.name = "Group_%d" % Time.get_unix_time_from_system()
	g.position_offset = pos
	g.size = group_size
	graph.add_child(g)
	g.set_meta("workspace", self)
	_last_group_name = g.name
	_changed()

func _undo_create_group_last() -> void:
	if _last_group_name == "":
		return
	var g := graph.get_node_or_null(NodePath(String(_last_group_name)))
	if g != null:
		g.queue_free()
	_changed()

func open_find() -> void:
	_find.refresh_and_open()

func open_issues(result: Dictionary) -> void:
	_issues.show_result(result)

func open_edge_effects_editor() -> void:
	_edge_fx_dialog.refresh_and_open()

func open_play() -> void:
	_play_dialog.open_from_graph(graph)

func do_undo() -> void:
	if undo_redo.has_undo(): undo_redo.undo(); _changed()

func do_redo() -> void:
	if undo_redo.has_redo(): undo_redo.redo(); _changed()

func focus_node_by_name(node_name: StringName) -> void:
	var n := graph.get_node_or_null(NodePath(String(node_name)))
	if not (n is GraphNode): return
	for c in graph.get_children():
		if c is GraphNode:
			(c as GraphNode).selected = false
	(n as GraphNode).selected = true
	graph.scroll_offset = (n as GraphNode).position_offset - (graph.size * 0.5)

func edge_key(from_node: StringName, from_port: int, to_node: StringName, to_port: int) -> String:
	return "%s|%d|%s|%d" % [String(from_node), from_port, String(to_node), to_port]

func set_edge_effects_for(key: String, effects: Array) -> void:
	var before: Array = (edge_effects.get(key, []) as Array).duplicate(true)
	var after: Array = effects.duplicate(true)
	undo_redo.create_action("Edit edge effects")
	undo_redo.add_do_method(_set_edge_effects_raw.bindv([key, after]))
	undo_redo.add_undo_method(_set_edge_effects_raw.bindv([key, before]))
	undo_redo.commit_action()

func _set_edge_effects_raw(key: String, effects: Array) -> void:
	edge_effects[key] = effects.duplicate(true)
	graph.set_meta("edge_effects", edge_effects)
	_changed()

func _on_connection_request(from_node: StringName, from_port: int, to_node: StringName, to_port: int) -> void:
	undo_redo.create_action("Connect")
	undo_redo.add_do_method(_do_connect.bindv([from_node, from_port, to_node, to_port]))
	undo_redo.add_undo_method(_do_disconnect.bindv([from_node, from_port, to_node, to_port]))
	undo_redo.commit_action()

func _on_disconnection_request(from_node: StringName, from_port: int, to_node: StringName, to_port: int) -> void:
	undo_redo.create_action("Disconnect")
	undo_redo.add_do_method(_do_disconnect.bindv([from_node, from_port, to_node, to_port]))
	undo_redo.add_undo_method(_do_connect.bindv([from_node, from_port, to_node, to_port]))
	undo_redo.commit_action()

func _do_connect(from_node: StringName, from_port: int, to_node: StringName, to_port: int) -> void:
	graph.connect_node(from_node, from_port, to_node, to_port)
	var k := edge_key(from_node, from_port, to_node, to_port)
	if not edge_effects.has(k): edge_effects[k] = []
	graph.set_meta("edge_effects", edge_effects)
	_changed()

func _do_disconnect(from_node: StringName, from_port: int, to_node: StringName, to_port: int) -> void:
	graph.disconnect_node(from_node, from_port, to_node, to_port)
	var k := edge_key(from_node, from_port, to_node, to_port)
	edge_effects.erase(k)
	graph.set_meta("edge_effects", edge_effects)
	_changed()

func run_validation() -> Dictionary:
	return GraphValidator.validate(graph)

func save_v1(path: String) -> bool:
	var data := GraphSerializer.build_editor_v1(graph)
	return GraphSerializer.write_json(path, data)

func load_v1(path: String) -> bool:
	var data := GraphSerializer.read_json(path)
	if data.is_empty(): return false
	clear_graph()
	GraphSerializer.load_editor_v1(graph, data)
	# restore edge effects
	edge_effects = data.get("edge_effects", {})
	if typeof(edge_effects) != TYPE_DICTIONARY: edge_effects = {}
	graph.set_meta("edge_effects", edge_effects)
	bind_workspace_to_all_nodes()
	_changed()
	return true

func export_v2(path: String) -> bool:
	var data := GraphSerializer.build_game_v2(graph)
	return GraphSerializer.write_json(path, data)

# --- selection helpers + drag/resize undo ---
func _get_selected_graph_nodes() -> Array[GraphNode]:
	var out: Array[GraphNode] = []
	for c in graph.get_children():
		if c is GraphNode and (c as GraphNode).selected:
			out.append(c as GraphNode)
	return out

func _selection_bounds(sel: Array[GraphNode]) -> Rect2:
	var minx := 999999.0
	var miny := 999999.0
	var maxx := -999999.0
	var maxy := -999999.0
	for n in sel:
		var p := n.position_offset
		var s := n.size
		minx = min(minx, p.x); miny = min(miny, p.y)
		maxx = max(maxx, p.x + s.x); maxy = max(maxy, p.y + s.y)
	return Rect2(Vector2(minx,miny), Vector2(maxx-minx, maxy-miny))

func _snapshot_selected_transforms() -> Dictionary:
	var snap: Dictionary = {}
	for n in _get_selected_graph_nodes():
		snap[String(n.name)] = {"pos": n.position_offset, "size": n.size}
	return snap

func _apply_transforms(snap: Dictionary) -> void:
	for k in snap.keys():
		var n := graph.get_node_or_null(NodePath(String(k)))
		if n is GraphNode:
			var d: Dictionary = snap[k]
			(n as GraphNode).position_offset = d.get("pos", (n as GraphNode).position_offset)
			(n as GraphNode).size = d.get("size", (n as GraphNode).size)
			if n is BaseDialogueNode:
				(n as BaseDialogueNode)._touch()
	_changed()

func _commit_transform_if_changed(before: Dictionary, after: Dictionary) -> void:
	var changed := false
	for k in before.keys():
		if not after.has(k): continue
		var b: Dictionary = before[k]
		var a: Dictionary = after[k]
		if b.get("pos") != a.get("pos") or b.get("size") != a.get("size"):
			changed = true; break
	if not changed: return

	undo_redo.create_action("Transform node(s)")
	undo_redo.add_do_method(_apply_transforms.bind(after))
	undo_redo.add_undo_method(_apply_transforms.bind(before))
	undo_redo.commit_action()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if graph.get_rect().has_point(graph.get_local_mouse_position()):
				var sel := _get_selected_graph_nodes()
				if sel.size() > 0:
					_dragging = true
					_drag_before_xform = _snapshot_selected_transforms()

		if mb.button_index == MOUSE_BUTTON_LEFT and (not mb.pressed) and _dragging:
			_dragging = false
			var after := _snapshot_selected_transforms()
			_commit_transform_if_changed(_drag_before_xform, after)
			_drag_before_xform = {}