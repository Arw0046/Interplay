extends Control

@onready var ws: Node = %GraphWorkspace
@onready var status_label: Label = %Status

@onready var open_dialog: FileDialog = %OpenDialog
@onready var save_dialog: FileDialog = %SaveDialog
@onready var export_dialog: FileDialog = %ExportDialog

var current_path: String = ""
var is_dirty: bool = false

func _ready() -> void:
	%BtnNew.pressed.connect(_cmd_new)
	%BtnOpen.pressed.connect(_cmd_open)
	%BtnSave.pressed.connect(_cmd_save)
	%BtnSaveAs.pressed.connect(_cmd_save_as)
	%BtnExportV2.pressed.connect(_cmd_export)

	%BtnUndo.pressed.connect(func(): ws.do_undo())
	%BtnRedo.pressed.connect(func(): ws.do_redo())
	%BtnFind.pressed.connect(func(): ws.open_find())
	%BtnValidate.pressed.connect(_cmd_validate)
	%BtnEdgeEffects.pressed.connect(func(): ws.open_edge_effects_editor())
	%BtnPlay.pressed.connect(func(): ws.open_play())

	%BtnAddStart.pressed.connect(func(): ws.spawn_node(ws.NodeType.START))
	%BtnAddLine.pressed.connect(func(): ws.spawn_node(ws.NodeType.LINE))
	%BtnAddFan.pressed.connect(func(): ws.spawn_node(ws.NodeType.FAN))
	%BtnAddChoice.pressed.connect(func(): ws.spawn_node(ws.NodeType.CHOICE))
	%BtnAddCondition.pressed.connect(func(): ws.spawn_node(ws.NodeType.CONDITION))
	%BtnAddBranch.pressed.connect(func(): ws.spawn_node(ws.NodeType.BRANCH))
	%BtnAddEnd.pressed.connect(func(): ws.spawn_node(ws.NodeType.END))
	%BtnGroupSelection.pressed.connect(func(): ws.create_group_from_selection())
	%BtnDeleteSelection.pressed.connect(func(): ws.delete_selected_nodes())

	open_dialog.file_selected.connect(_on_open_selected)
	save_dialog.file_selected.connect(_on_save_as_selected)
	export_dialog.file_selected.connect(_on_export_selected)

	ws.graph_changed.connect(func():
		is_dirty = true
		_update_status("Dirty")
	)

	_update_status("Ready")

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.ctrl_pressed and k.keycode == KEY_Z and not k.shift_pressed:
			ws.do_undo(); get_viewport().set_input_as_handled()
		elif k.ctrl_pressed and (k.keycode == KEY_Y or (k.shift_pressed and k.keycode == KEY_Z)):
			ws.do_redo(); get_viewport().set_input_as_handled()
		elif k.ctrl_pressed and k.keycode == KEY_F:
			ws.open_find(); get_viewport().set_input_as_handled()
		elif k.keycode == KEY_DELETE:
			ws.delete_selected_nodes(); get_viewport().set_input_as_handled()

func _cmd_new() -> void:
	ws.clear_graph()
	current_path = ""
	is_dirty = false
	_update_status("New")

func _cmd_open() -> void:
	open_dialog.popup_centered()

func _on_open_selected(path: String) -> void:
	var ok: bool = ws.load_v1(path)
	if ok:
		current_path = path
		is_dirty = false
		ws.bind_workspace_to_all_nodes()
		_update_status("Loaded: " + path.get_file())
	else:
		_update_status("Open failed")

func _cmd_save() -> void:
	if current_path == "":
		_cmd_save_as()
		return
	var ok: bool = ws.save_v1(current_path)
	if ok:
		is_dirty = false
		_update_status("Saved")
	else:
		_update_status("Save failed")

func _cmd_save_as() -> void:
	save_dialog.popup_centered()

func _on_save_as_selected(path: String) -> void:
	current_path = path
	_cmd_save()

func _cmd_export() -> void:
	export_dialog.popup_centered()

func _on_export_selected(path: String) -> void:
	var result: Dictionary = ws.run_validation()
	if (result.errors as Array).size() > 0:
		ws.open_issues(result)
		_update_status("Export blocked (errors)")
		return
	var ok: bool = ws.export_v2(path)
	_update_status("Exported" if ok else "Export failed")

func _cmd_validate() -> void:
	var result: Dictionary = ws.run_validation()
	ws.open_issues(result)
	_update_status("Validated (%d errors, %d warnings)" % [(result.errors as Array).size(), (result.warnings as Array).size()])

func _update_status(t: String) -> void:
	status_label.text = t