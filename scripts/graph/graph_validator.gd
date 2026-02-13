extends RefCounted
class_name GraphValidator

static func validate(graph: GraphEdit) -> Dictionary:
	var errors: Array[String] = []
	var warnings: Array[String] = []
	var issues: Array = []

	# collect nodes
	var nodes_by_name: Dictionary = {}
	var start_count := 0
	for c in graph.get_children():
		if c is BaseDialogueNode:
			nodes_by_name[c.name] = c
			if (c as BaseDialogueNode).node_type == BaseDialogueNode.NodeType.START:
				start_count += 1

	if start_count == 0:
		errors.append("Missing Start node.")
		issues.append({"severity":"error","message":"Missing Start node.","node":""})
	elif start_count > 1:
		errors.append("More than one Start node.")
		issues.append({"severity":"error","message":"More than one Start node.","node":""})

	# effects validation (nodes)
	for n in nodes_by_name.values():
		var dn := n as BaseDialogueNode
		var e0: Array[String] = []
		var w0: Array[String] = []
		EffectsValidator.validate_effects_array(dn.effects_get(), "Node '%s'" % String(dn.name), e0, w0)
		for msg in e0:
			errors.append(msg)
			issues.append({"severity":"error","message":msg,"node":String(dn.name)})
		for msg in w0:
			warnings.append(msg)
			issues.append({"severity":"warning","message":msg,"node":String(dn.name)})

	# edge effects validation
	var ee: Dictionary = graph.get_meta("edge_effects") if graph.has_meta("edge_effects") else {}
	for k in ee.keys():
		var e1: Array[String] = []
		var w1: Array[String] = []
		EffectsValidator.validate_effects_array(ee[k], "Edge '%s'" % String(k), e1, w1)
		for msg in e1:
			errors.append(msg)
			issues.append({"severity":"error","message":msg,"node":""})
		for msg in w1:
			warnings.append(msg)
			issues.append({"severity":"warning","message":msg,"node":""})

	# structure checks (branch must have cond input, pass/fail outs)
	_validate_structure(graph, nodes_by_name, errors, warnings, issues)

	# reachability
	_validate_reachability(graph, nodes_by_name, issues, warnings)

	return {"errors": errors, "warnings": warnings, "issues": issues}

static func _validate_structure(graph: GraphEdit, nodes_by_name: Dictionary, errors: Array[String], warnings: Array[String], issues: Array) -> void:
	var conns := graph.get_connection_list()

	var has_in = func(name: StringName, port: int) -> bool:
		for c in conns:
			if c["to_node"] == name and int(c["to_port"]) == port:
				return true
		return false

	var has_out = func(name: StringName, port: int) -> bool:
		for c in conns:
			if c["from_node"] == name and int(c["from_port"]) == port:
				return true
		return false

	for n in nodes_by_name.values():
		var dn := n as BaseDialogueNode
		if dn.node_type == BaseDialogueNode.NodeType.BRANCH:
			# must have condition in on port 1
			if not has_in.call(dn.name, 1):
				var msg := "Branch missing Condition(DATA) input."
				errors.append("%s: %s" % [String(dn.name), msg])
				issues.append({"severity":"error","message":msg,"node":String(dn.name)})
			# should have pass(0) and fail(2)
			if not has_out.call(dn.name, 0):
				var msg2 := "Branch missing PASS output."
				warnings.append("%s: %s" % [String(dn.name), msg2])
				issues.append({"severity":"warning","message":msg2,"node":String(dn.name)})
			if not has_out.call(dn.name, 1):
				var msg3 := "Branch missing FAIL output."
				warnings.append("%s: %s" % [String(dn.name), msg3])
				issues.append({"severity":"warning","message":msg3,"node":String(dn.name)})

static func _validate_reachability(graph: GraphEdit, nodes_by_name: Dictionary, issues: Array, warnings: Array) -> void:
	var adj: Dictionary = {}
	for name in nodes_by_name.keys():
		adj[name] = []

	for c in graph.get_connection_list():
		var from_name: StringName = c["from_node"]
		var to_name: StringName = c["to_node"]
		var fp := int(c["from_port"])
		var tp := int(c["to_port"])

		var a: BaseDialogueNode = nodes_by_name.get(from_name, null)
		var b: BaseDialogueNode = nodes_by_name.get(to_name, null)
		if a == null or b == null:
			continue

		if (a as BaseDialogueNode).get_output_kind(fp) == BaseDialogueNode.PORT_FLOW and (b as BaseDialogueNode).get_input_kind(tp) == BaseDialogueNode.PORT_FLOW:
			(adj[from_name] as Array).append(to_name)

	var start_name: StringName = ""
	for n in nodes_by_name.values():
		var dn := n as BaseDialogueNode
		if dn.node_type == BaseDialogueNode.NodeType.START:
			start_name = dn.name
			break
	if start_name == "":
		return

	var visited: Dictionary = {}
	var stack: Array[StringName] = [start_name]
	visited[start_name] = true

	while not stack.is_empty():
		var cur: StringName = stack.pop_back()
		for nxt in (adj.get(cur, []) as Array):
			if not visited.has(nxt):
				visited[nxt] = true
				stack.append(nxt)

	for name in nodes_by_name.keys():
		if not visited.has(name):
			var msg := "Unreachable node (not reachable from Start)."
			warnings.append("%s: %s" % [String(name), msg])
			issues.append({"severity":"warning","message":msg,"node":String(name)})

	for name in visited.keys():
		var dn := nodes_by_name[name] as BaseDialogueNode
		if dn.node_type == BaseDialogueNode.NodeType.END:
			continue
		var outs: Array = adj.get(name, [])
		if outs.is_empty():
			var msg2 := "Dead end: node has no outgoing FLOW connection."
			warnings.append("%s: %s" % [String(name), msg2])
			issues.append({"severity":"warning","message":msg2,"node":String(name)})