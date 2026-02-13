extends RefCounted
class_name GraphSerializer

static func write_json(path: String, data: Dictionary) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	return true

static func read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: return {}
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}

static func build_editor_v1(graph: GraphEdit) -> Dictionary:
	var nodes: Array = []
	for c in graph.get_children():
		if c is BaseDialogueNode:
			nodes.append(_node_to_v1(c))
		elif c is GroupFrame:
			var g := c as GroupFrame
			nodes.append({
				"kind":"group",
				"name": String(g.name),
				"group_id": g.group_id,
				"title_text": g.title_text,
				"notes": g.notes,
				"pos": {"x": g.position_offset.x, "y": g.position_offset.y},
				"size": {"x": g.size.x, "y": g.size.y}
			})

	var edge_effects: Dictionary = graph.get_meta("edge_effects") if graph.has_meta("edge_effects") else {}

	return {
		"version": 1,
		"nodes": nodes,
		"connections": graph.get_connection_list(),
		"edge_effects": edge_effects
	}

static func load_editor_v1(graph: GraphEdit, data: Dictionary) -> void:
	var nodes: Array = data.get("nodes", [])
	for nd in nodes:
		if typeof(nd) != TYPE_DICTIONARY:
			continue
		if nd.get("kind","") == "group":
			var g := GroupFrame.new()
			g.name = String(nd.get("name","Group"))
			g.group_id = String(nd.get("group_id",""))
			g.title_text = String(nd.get("title_text","Group"))
			g.notes = String(nd.get("notes",""))
			var p = nd.get("pos", {"x":0,"y":0})
			var s = nd.get("size", {"x":600,"y":300})
			g.position_offset = Vector2(float(p["x"]), float(p["y"]))
			g.size = Vector2(float(s["x"]), float(s["y"]))
			graph.add_child(g)
			continue

		_create_node_v1(graph, nd)

	var conns: Array = data.get("connections", [])
	for c in conns:
		graph.connect_node(c["from_node"], int(c["from_port"]), c["to_node"], int(c["to_port"]))

static func _node_to_v1(node: BaseDialogueNode) -> Dictionary:
	var fields: Dictionary = {}

	if node is LineNode:
		fields["speaker"] = (node as LineNode).speaker
		fields["line_text"] = (node as LineNode).line_text
		fields["speaker_key"] = (node as LineNode).speaker_key
		fields["text_key"] = (node as LineNode).text_key
	elif node is ChoiceNode:
		fields["choice_text"] = (node as ChoiceNode).choice_text
		fields["consume"] = (node as ChoiceNode).consume
		fields["text_key"] = (node as ChoiceNode).text_key
	elif node is ConditionNode:
		var cn = node as ConditionNode
		fields["kind"] = cn.kind
		fields["key"] = cn.key
		fields["op"] = cn.op
		fields["value"] = cn.value
		fields["flag_is_true"] = cn.flag_is_true

	return {
		"kind": "node",
		"name": String(node.name),
		"node_id": node.node_id,
		"node_type": int(node.node_type),
		"pos": {"x": node.position_offset.x, "y": node.position_offset.y},
		"size": {"x": node.size.x, "y": node.size.y},
		"fields": fields,
		"effects": node.effects_get()
	}

static func _create_node_v1(graph: GraphEdit, nd: Dictionary) -> void:
	var t = int(nd.get("node_type", int(BaseDialogueNode.NodeType.LINE)))
	var n = NodeFactory.make_node(t as BaseDialogueNode.NodeType, graph, Vector2.ZERO)
	n.name = String(nd.get("name", n.name))
	n.node_id = String(nd.get("node_id", n.node_id))
	var p = nd.get("pos", {"x":0,"y":0})
	var s = nd.get("size", {"x":320,"y":200})
	n.position_offset = Vector2(float(p["x"]), float(p["y"]))
	n.size = Vector2(float(s["x"]), float(s["y"]))
	n._set_effects_raw((nd.get("effects", []) as Array).duplicate(true))
	#n.effects = (nd.get("effects", []) as Array).duplicate(true)

	var fields: Dictionary = nd.get("fields", {})
	if n is LineNode:
		var ln = n as LineNode
		ln.speaker = String(fields.get("speaker",""))
		ln.line_text = String(fields.get("line_text",""))
		ln.speaker_key = String(fields.get("speaker_key",""))
		ln.text_key = String(fields.get("text_key",""))
	elif n is ChoiceNode:
		var ch = n as ChoiceNode
		ch.choice_text = String(fields.get("choice_text",""))
		ch.consume = bool(fields.get("consume", false))
		ch.text_key = String(fields.get("text_key",""))
	elif n is ConditionNode:
		var cn = n as ConditionNode
		cn.kind = int(fields.get("kind", cn.kind))
		cn.key = String(fields.get("key",""))
		cn.op = int(fields.get("op", cn.op))
		cn.value = int(fields.get("value", cn.value))
		cn.flag_is_true = bool(fields.get("flag_is_true", cn.flag_is_true))

	n.call_deferred("refresh_ui_from_model")
	n._touch()

static func build_game_v2(graph: GraphEdit) -> Dictionary:
	# map graph name -> stable integer id
	var name_to_id: Dictionary = {}
	var nodes_arr: Array = []
	var i := 0

	for c in graph.get_children():
		if c is BaseDialogueNode:
			name_to_id[String(c.name)] = i
			i += 1

	for c in graph.get_children():
		if not (c is BaseDialogueNode):
			continue
		var n := c as BaseDialogueNode

		var fields: Dictionary = {}
		if n is LineNode:
			var ln = n as LineNode
			fields["speaker"] = ln.speaker
			fields["line_text"] = ln.line_text
			fields["speaker_key"] = ln.speaker_key
			fields["text_key"] = ln.text_key
		elif n is ChoiceNode:
			var ch = n as ChoiceNode
			fields["choice_text"] = ch.choice_text
			fields["consume"] = ch.consume
			fields["text_key"] = ch.text_key
		elif n is ConditionNode:
			var cn = n as ConditionNode
			fields["kind"] = cn.kind
			fields["key"] = cn.key
			fields["op"] = cn.op
			fields["value"] = cn.value
			fields["flag_is_true"] = cn.flag_is_true

		nodes_arr.append({
			"id": name_to_id[String(n.name)],
			"node_id": n.node_id,
			"type": int(n.node_type),
			"effects": n.effects_get(),
			"fields": fields
		})

	var ee: Dictionary = graph.get_meta("edge_effects") if graph.has_meta("edge_effects") else {}

	var edges: Array = []
	for c in graph.get_connection_list():
		var from_name := String(c["from_node"])
		var to_name := String(c["to_node"])
		var fp := int(c["from_port"])
		var tp := int(c["to_port"])

		var from_node = graph.get_node(NodePath(from_name)) as BaseDialogueNode
		var to_node = graph.get_node(NodePath(to_name)) as BaseDialogueNode

		var k := "%s|%d|%s|%d" % [from_name, fp, to_name, tp]
		var fx: Array = ee.get(k, [])

		edges.append({
			"from_id": name_to_id[from_name],
			"to_id": name_to_id[to_name],
			"from_pin": from_node.output_pin_name(fp),
			"to_pin": to_node.input_pin_name(tp),
			"effects": fx,
			"from_port": fp,
			"to_port": tp
		})

	return { "version": 2, "nodes": nodes_arr, "edges": edges }

# --- Delete snapshot helpers used by GraphWorkspace ---
static func snapshot_selection(graph: GraphEdit, selected: Array[GraphNode]) -> Dictionary:
	var names: Array[String] = []
	for n in selected:
		names.append(String(n.name))

	var node_data: Array = []
	for nname in names:
		var n := graph.get_node(NodePath(nname))
		if n is BaseDialogueNode:
			node_data.append(_node_to_v1(n))
		elif n is GroupFrame:
			var g = n as GroupFrame
			node_data.append({
				"kind":"group",
				"name": String(g.name),
				"group_id": g.group_id,
				"title_text": g.title_text,
				"notes": g.notes,
				"pos": {"x": g.position_offset.x, "y": g.position_offset.y},
				"size": {"x": g.size.x, "y": g.size.y}
			})

	var conns: Array = []
	for c in graph.get_connection_list():
		var fn := String(c["from_node"])
		var tn := String(c["to_node"])
		if names.has(fn) and names.has(tn):
			conns.append(c)

	var ee: Dictionary = graph.get_meta("edge_effects") if graph.has_meta("edge_effects") else {}
	var ee_sub: Dictionary = {}
	for c in conns:
		var key := "%s|%d|%s|%d" % [String(c["from_node"]), int(c["from_port"]), String(c["to_node"]), int(c["to_port"])]
		if ee.has(key):
			ee_sub[key] = ee[key]

	return {"names": names, "nodes": node_data, "conns": conns, "edge_effects": ee_sub}

static func apply_delete_snapshot(graph: GraphEdit, snapshot: Dictionary) -> void:
	for c in snapshot.get("conns", []):
		graph.disconnect_node(c["from_node"], int(c["from_port"]), c["to_node"], int(c["to_port"]))
	for nname in snapshot.get("names", []):
		var n := graph.get_node_or_null(NodePath(String(nname)))
		if n != null:
			n.queue_free()

static func apply_restore_snapshot(graph: GraphEdit, snapshot: Dictionary) -> void:
	for nd in snapshot.get("nodes", []):
		if typeof(nd) != TYPE_DICTIONARY:
			continue
		if nd.get("kind","") == "group":
			var g = GroupFrame.new()
			g.name = String(nd.get("name","Group"))
			g.group_id = String(nd.get("group_id",""))
			g.title_text = String(nd.get("title_text","Group"))
			g.notes = String(nd.get("notes",""))
			var p = nd.get("pos", {"x":0,"y":0})
			var s = nd.get("size", {"x":600,"y":300})
			g.position_offset = Vector2(float(p["x"]), float(p["y"]))
			g.size = Vector2(float(s["x"]), float(s["y"]))
			graph.add_child(g)
		else:
			_create_node_v1(graph, nd)

	for c in snapshot.get("conns", []):
		graph.connect_node(c["from_node"], int(c["from_port"]), c["to_node"], int(c["to_port"]))