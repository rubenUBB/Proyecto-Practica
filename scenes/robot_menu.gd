extends CanvasLayer

@onready var control: Control = $Control
@onready var main_vbox: VBoxContainer = $Control/MarginContainer/VBoxContainer
@onready var content_hbox: HBoxContainer = $Control/MarginContainer/VBoxContainer/Content
@onready var grid: GridContainer = %Grid
@onready var context_menu: PopupMenu = %ContextMenu
@onready var accept_button: Button = %AcceptButton
@onready var close_button: Button = %CloseButton

const SLOT_SCENE = preload("res://scenes/robot_inventory_slot.tscn")

var pending_slots: Array = []          # Auto transfers (next free slot)
var pending_specific_slots: Array = [] # Manual transfers { source_slot_id, dest_slot_id, slot_node }
var context_slot: Node = null
var batch_colors: Dictionary = {}

var pending_log_list: VBoxContainer = null
var completed_log_list: VBoxContainer = null

# --- Slot picker state ---
var picker_panel: Control = null
var picker_row: String = "A"
var picker_col: int = 1
var picker_source_slot: Node = null
var picker_status_label: Label = null
var picker_confirm_btn: Button = null

var palette: Array = [
	Color(0.27, 0.43, 0.57, 1),
	Color(0.52, 0.36, 0.52, 1),
	Color(0.38, 0.52, 0.33, 1),
	Color(0.63, 0.46, 0.29, 1),
	Color(0.32, 0.52, 0.56, 1),
	Color(0.56, 0.32, 0.32, 1),
	Color(0.35, 0.35, 0.58, 1),
	Color(0.58, 0.58, 0.32, 1)
]

func _ready() -> void:
	control.modulate.a = 0
	var tween = create_tween()
	tween.tween_property(control, "modulate:a", 1.0, 0.2)

	context_menu.clear()
	context_menu.add_item("Trasladar (primer espacio libre)", 0)
	context_menu.add_item("Trasladar a casilla específica...", 1)
	context_menu.id_pressed.connect(_on_context_menu_id_pressed)

	accept_button.pressed.connect(_on_accept_button_pressed)
	close_button.pressed.connect(_on_close_button_pressed)

	if GameManager.app_mode == GameManager.AppMode.REAL_ROBOT:
		accept_button.text = "ENVIAR"
		UDPClient.queue_changed.connect(_rebuild_log_list)

	_build_grid()
	_build_log()

func _build_grid() -> void:
	for child in grid.get_children():
		child.queue_free()

	pending_slots.clear()
	batch_colors.clear()

	var gh = GameManager.gh_left_data
	if not gh or not gh.plant_batches or gh.plant_batches.is_empty():
		_add_empty_label()
		return

	var color_index = 0
	var global_index = 0
	var slot_count = 0

	for batch in gh.plant_batches:
		if not batch:
			continue

		var offset = GameManager.batch_harvest_offsets.get(batch, 0)
		var remaining_seconds = GameManager.get_remaining_seconds_for_batch(batch)
		var weeks_left = batch.batch_time
		if remaining_seconds >= 0.0:
			weeks_left = int(ceil(remaining_seconds / GameManager.SECONDS_PER_WEEK))
		if batch.batch_amount > 0:
			var start_index = global_index + offset
			var positions = GameManager.calculate_batch_pot_positions(null, start_index, batch.batch_amount)
			if not batch_colors.has(batch):
				batch_colors[batch] = palette[color_index % palette.size()]
				color_index += 1

			for pos in positions:
				# Skip slots already dispatched to the robot
				var pos_slot_id = GameManager.position_to_slot_id(pos)
				var dispatched = false
				for tl_entry in GameManager.transfer_log:
					if tl_entry.get("source_slot_id") == pos_slot_id:
						dispatched = true
						break
				if dispatched:
					continue
				var slot = SLOT_SCENE.instantiate()
				grid.add_child(slot)
				slot.setup(batch.plant_info, batch, pos, batch_colors[batch], weeks_left)
				slot.context_requested.connect(_on_slot_context_requested)
				slot_count += 1

		global_index += batch.batch_amount + offset

	if slot_count == 0:
		_add_empty_label()

func _add_empty_label() -> void:
	var label = Label.new()
	label.text = "Sin plantas en el invernadero izquierdo."
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(label)


func _on_slot_context_requested(slot: Node, global_pos: Vector2) -> void:
	context_slot = slot
	context_menu.popup(Rect2(global_pos, Vector2.ZERO))

func _on_context_menu_id_pressed(id: int) -> void:
	match id:
		0:  # Auto: next free slot
			if not context_slot or context_slot.is_marked:
				return
			context_slot.set_marked(true)
			pending_slots.append(context_slot)
			_rebuild_log_list()
		1:  # Manual: pick destination slot
			if not context_slot:
				return
			_show_slot_picker(context_slot)

func _on_accept_button_pressed() -> void:
	# Auto transfers — route through queue_plant_transfer so UDP is sent in real mode
	for slot in pending_slots:
		var source_slot_id = GameManager.position_to_slot_id(slot.pot_pos)
		GameManager.queue_plant_transfer(
			Greenhouse.GhLocation.Left,
			source_slot_id,
			Greenhouse.GhLocation.Right,
			""   # empty = next free slot
		)

	# Manual specific-slot transfers
	for entry in pending_specific_slots:
		GameManager.queue_plant_transfer(
			Greenhouse.GhLocation.Left,
			entry["source_slot_id"],
			Greenhouse.GhLocation.Right,
			entry["dest_slot_id"]
		)

	# Do NOT close — refresh the UI instead
	pending_specific_slots.clear()
	_build_grid()
	_rebuild_log_list()

func _on_close_button_pressed() -> void:
	_close_view()

func _close_view() -> void:
	if GameManager.app_mode == GameManager.AppMode.REAL_ROBOT:
		if UDPClient.queue_changed.is_connected(_rebuild_log_list):
			UDPClient.queue_changed.disconnect(_rebuild_log_list)
	_close_picker()
	var tween = create_tween()
	tween.tween_property(control, "modulate:a", 0.0, 0.2)
	tween.finished.connect(queue_free)

# ============================================================
# Slot Picker
# ============================================================

func _show_slot_picker(source: Node) -> void:
	_close_picker()
	picker_source_slot = source
	picker_row = "A"
	picker_col = 1

	# --- Full-screen dimmed overlay (child of $Control so it covers everything) ---
	var overlay = ColorRect.new()
	overlay.name = "SlotPickerOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0, 0, 0, 0.6)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 20
	control.add_child(overlay)
	picker_panel = overlay   # tracked so _close_picker() removes it

	# --- Centered dialog inside the overlay ---
	var panel = PanelContainer.new()
	panel.name = "SlotPickerPanel"
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical   = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(320, 0)
	overlay.add_child(panel)

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	vbox.add_theme_constant_override("margin_left", 16)
	vbox.add_theme_constant_override("margin_right", 16)
	vbox.add_theme_constant_override("margin_top", 14)
	vbox.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(vbox)

	# Title
	var title = Label.new()
	var source_slot_id = GameManager.position_to_slot_id(source.pot_pos)
	var plant_name = source.plant_info.plant_name if source.plant_info else "?"
	title.text = "Trasladar %s desde %s" % [plant_name, source_slot_id if source_slot_id != "" else "origen"]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var sub = Label.new()
	sub.text = "Destino: Invernadero Derecho"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var small_font_size = sub.get_theme_font_size("font_size") - 2
	if small_font_size > 0:
		sub.add_theme_font_size_override("font_size", small_font_size)
	vbox.add_child(sub)

	vbox.add_child(HSeparator.new())

	# Row selector
	var row_lbl = Label.new()
	row_lbl.text = "Fila:"
	vbox.add_child(row_lbl)

	var row_hbox = HBoxContainer.new()
	row_hbox.add_theme_constant_override("separation", 6)
	vbox.add_child(row_hbox)

	var group = ButtonGroup.new()

	var btn_a = Button.new()
	btn_a.text = "A  (Superior)"
	btn_a.toggle_mode = true
	btn_a.button_pressed = true
	btn_a.button_group = group
	btn_a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_hbox.add_child(btn_a)

	var btn_b = Button.new()
	btn_b.text = "B  (Inferior)"
	btn_b.toggle_mode = true
	btn_b.button_group = group
	btn_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_hbox.add_child(btn_b)

	# Column selector
	var col_hbox = HBoxContainer.new()
	col_hbox.add_theme_constant_override("separation", 6)
	vbox.add_child(col_hbox)

	var col_lbl = Label.new()
	col_lbl.text = "Columna:"
	col_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	col_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col_hbox.add_child(col_lbl)

	var spin = SpinBox.new()
	spin.min_value = 1
	spin.max_value = 99
	spin.value = 1
	spin.step = 1
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_hbox.add_child(spin)

	# Status label
	var status = Label.new()
	status.text = ""
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(status)
	picker_status_label = status

	vbox.add_child(HSeparator.new())

	# Buttons
	var btn_hbox = HBoxContainer.new()
	btn_hbox.add_theme_constant_override("separation", 8)
	vbox.add_child(btn_hbox)

	var cancel_btn = Button.new()
	cancel_btn.text = "Cancelar"
	cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_hbox.add_child(cancel_btn)

	var confirm_btn = Button.new()
	confirm_btn.text = "Confirmar"
	confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_hbox.add_child(confirm_btn)
	picker_confirm_btn = confirm_btn

	# Connect signals
	btn_a.toggled.connect(func(_pressed): picker_row = "A"; _update_picker_status())
	btn_b.toggled.connect(func(_pressed): picker_row = "B"; _update_picker_status())
	spin.value_changed.connect(func(val): picker_col = int(val); _update_picker_status())
	cancel_btn.pressed.connect(_close_picker)
	confirm_btn.pressed.connect(_on_picker_confirm)

	_update_picker_status()

func _update_picker_status() -> void:
	if not picker_status_label:
		return

	var slot_id: String = picker_row + "-" + str(picker_col)
	var occupied_batch = GameManager.find_batch_at_slot(GameManager.gh_right_data, slot_id)

	# Also block if already reserved by a pending specific transfer in this session
	var reserved_by_pending = false
	for entry in pending_specific_slots:
		if entry["dest_slot_id"] == slot_id:
			reserved_by_pending = true
			break

	if occupied_batch:
		var occ_name = occupied_batch.plant_info.plant_name if occupied_batch.plant_info else "planta"
		picker_status_label.text = "Casilla %s: Ocupada (%s) ✗" % [slot_id, occ_name]
		picker_status_label.modulate = Color(1.0, 0.35, 0.35)
		if picker_confirm_btn:
			picker_confirm_btn.disabled = true
	elif reserved_by_pending:
		picker_status_label.text = "Casilla %s: Reservada (pendiente) ✗" % slot_id
		picker_status_label.modulate = Color(1.0, 0.65, 0.2)
		if picker_confirm_btn:
			picker_confirm_btn.disabled = true
	else:
		picker_status_label.text = "Casilla %s: Libre ✓" % slot_id
		picker_status_label.modulate = Color(0.35, 1.0, 0.45)
		if picker_confirm_btn:
			picker_confirm_btn.disabled = false

func _on_picker_confirm() -> void:
	if not picker_source_slot:
		_close_picker()
		return

	var dest_slot_id: String = picker_row + "-" + str(picker_col)

	# Final safety check: block if still occupied (also check pending_specific_slots)
	if GameManager.find_batch_at_slot(GameManager.gh_right_data, dest_slot_id):
		return
	for entry in pending_specific_slots:
		if entry["dest_slot_id"] == dest_slot_id:
			return

	var source_slot_id = GameManager.position_to_slot_id(picker_source_slot.pot_pos)
	print("[RobotMenu] Queued specific transfer: ", source_slot_id, " -> ", dest_slot_id)

	# Store for dispatch on ACEPTAR — do NOT dispatch to GameManager yet
	pending_specific_slots.append({
		"source_slot_id": source_slot_id,
		"dest_slot_id": dest_slot_id,
		"slot_node": picker_source_slot
	})

	# Mark the source slot visually so the user sees it's queued
	picker_source_slot.set_marked(true)

	_close_picker()
	_rebuild_log_list()
	# Robot menu stays open

func _close_picker() -> void:
	if picker_panel and is_instance_valid(picker_panel):
		picker_panel.queue_free()
	picker_panel = null
	picker_source_slot = null
	picker_status_label = null
	picker_confirm_btn = null

# ============================================================
# Transfer Log Panel
# ============================================================

func _build_log() -> void:
	# Right column: vertical separator + log panel
	var vsep = VSeparator.new()
	vsep.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_hbox.add_child(vsep)

	var log_vbox = VBoxContainer.new()
	log_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_vbox.size_flags_stretch_ratio = 1.0
	log_vbox.add_theme_constant_override("separation", 6)
	content_hbox.add_child(log_vbox)

	var header = Label.new()
	header.text = "Traslados pendientes"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	log_vbox.add_child(header)

	log_vbox.add_child(HSeparator.new())

	var pending_scroll = ScrollContainer.new()
	pending_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pending_scroll.size_flags_stretch_ratio = 2.0
	pending_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	log_vbox.add_child(pending_scroll)

	var pending_list = VBoxContainer.new()
	pending_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pending_list.add_theme_constant_override("separation", 4)
	pending_scroll.add_child(pending_list)
	pending_log_list = pending_list

	log_vbox.add_child(HSeparator.new())

	var completed_header = Label.new()
	completed_header.text = "Traslados completados"
	completed_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	log_vbox.add_child(completed_header)

	log_vbox.add_child(HSeparator.new())

	var completed_scroll = ScrollContainer.new()
	completed_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	completed_scroll.size_flags_stretch_ratio = 1.0
	completed_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	log_vbox.add_child(completed_scroll)

	var completed_list = VBoxContainer.new()
	completed_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	completed_list.add_theme_constant_override("separation", 4)
	completed_scroll.add_child(completed_list)
	completed_log_list = completed_list

	_rebuild_log_list()

func _rebuild_log_list() -> void:
	if not pending_log_list or not is_instance_valid(pending_log_list):
		return
	if not completed_log_list or not is_instance_valid(completed_log_list):
		return

	for c in pending_log_list.get_children():
		c.queue_free()
	for c in completed_log_list.get_children():
		c.queue_free()

	# Pending rows include:
	# 1) UDP-dispatched transfers in GameManager.transfer_log
	# 2) Local selections not yet sent (pending_slots + pending_specific_slots)
	var rows: Array = []

	# 1) Dispatched to robot (protocol states)
	for entry in GameManager.transfer_log:
		rows.append({
			"plant": null,
			"name_fallback": entry.get("plant_name", "?"),
			"source": entry.get("source_slot_id", "?"),
			"dest": entry.get("dest_slot_id", "?"),
			"weeks_left": -1,
			"is_queued": false,
			"udp_status": _compute_udp_status(entry),
			"sort_key": 0   # dispatched → top group
		})

	# 2) Local queue (selected by user, not sent yet)
	var locally_queued_sources: Dictionary = {}
	for ps in pending_slots:
		if ps == null or not is_instance_valid(ps):
			continue
		var src_auto = GameManager.position_to_slot_id(ps.pot_pos)
		locally_queued_sources[src_auto] = true
		rows.append({
			"plant": ps.get("plant_info") as Plant,
			"name_fallback": "?",
			"source": src_auto,
			"dest": "Automático",
			"weeks_left": -1,
			"is_queued": true,
			"udp_status": "",
			"sort_key": 1
		})

	for entry in pending_specific_slots:
		var slot_node = entry.get("slot_node")
		var plant_res = slot_node.get("plant_info") as Plant if slot_node != null and is_instance_valid(slot_node) else null
		locally_queued_sources[entry.get("source_slot_id", "?")] = true
		rows.append({
			"plant": plant_res,
			"name_fallback": "?",
			"source": entry.get("source_slot_id", "?"),
			"dest": entry.get("dest_slot_id", "Automático"),
			"weeks_left": -1,
			"is_queued": true,
			"udp_status": "",
			"sort_key": 1
		})

	# 3) Scheduled by growth timer (countdown in weeks)
	var gh = GameManager.gh_left_data
	var seq_index: int = 0
	if gh and gh.plant_batches:
		for batch in gh.plant_batches:
			var start_index: int
			if batch.assigned_slot_index >= 0:
				start_index = batch.assigned_slot_index
			else:
				start_index = seq_index
				seq_index += batch.batch_amount

			if batch.batch_amount <= 0:
				continue

			var weeks_left: int = batch.batch_time
			for order in GameManager.active_batch:
				if order.get("batch_resource") == batch:
					var sec_left: float = order.get("time_left", 0.0)
					weeks_left = int(ceil(sec_left / GameManager.SECONDS_PER_WEEK))
					break

			var offset: int = GameManager.batch_harvest_offsets.get(batch, 0)
			var positions = GameManager.calculate_batch_pot_positions(
				null, start_index + offset, batch.batch_amount)

			for i in range(batch.batch_amount):
				var slot_id = "?"
				if i < positions.size():
					var sid = GameManager.position_to_slot_id(positions[i])
					if sid != "":
						slot_id = sid

				if slot_id == "?":
					continue

				# Exclude already dispatched to robot and locally queued in current UI session
				var in_transfer_log = false
				for dispatched in GameManager.transfer_log:
					if dispatched.get("source_slot_id") == slot_id:
						in_transfer_log = true
						break
				if in_transfer_log or locally_queued_sources.has(slot_id):
					continue

				rows.append({
					"plant": batch.plant_info,
					"name_fallback": "",
					"source": slot_id,
					"dest": "Automático",
					"weeks_left": weeks_left,
					"is_queued": false,
					"udp_status": "",
					"sort_key": 2
				})

	if rows.is_empty():
		var empty_label = Label.new()
		empty_label.text = "Sin traslados pendientes."
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pending_log_list.add_child(empty_label)
	else:
		# Sort: dispatched first, then local queued, then scheduled by countdown
		rows.sort_custom(func(a, b):
			if a["sort_key"] != b["sort_key"]:
				return a["sort_key"] < b["sort_key"]
			var wa = a["weeks_left"] if a["weeks_left"] >= 0 else 0
			var wb = b["weeks_left"] if b["weeks_left"] >= 0 else 0
			return wa < wb
		)
		for row in rows:
			_add_log_row(pending_log_list, row["plant"], row["name_fallback"],
					row["source"], row["dest"], row["weeks_left"], row["is_queued"],
					row.get("udp_status", ""))

	# Completed transfers (latest first)
	if GameManager.completed_transfer_log.is_empty():
		var empty_completed = Label.new()
		empty_completed.text = "Sin traslados completados."
		empty_completed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		completed_log_list.add_child(empty_completed)
	else:
		for i in range(GameManager.completed_transfer_log.size() - 1, -1, -1):
			var done_entry = GameManager.completed_transfer_log[i]
			_add_log_row(completed_log_list, null, done_entry.get("plant_name", "?"),
					done_entry.get("source_slot_id", "?"),
					done_entry.get("dest_slot_id", "?"),
					-1, false, "completed")

# plant: Plant resource (can be null if only name is provided)
# plant_name_fallback: used when plant is null
# weeks_left: -1 = dispatched, 0 = "Madura", >0 = "X sem."
# is_queued: true = local pending (not yet sent to UDP)
# udp_status: "" | "en_cola" | "waiting_ack" | "waiting_done" | "error:<reason>"
func _add_log_row(container: VBoxContainer, plant: Plant, plant_name_fallback: String,
					source_slot: String, dest_slot: String, weeks_left: int, is_queued: bool,
					udp_status: String = "") -> void:
	const FONT_SIZE = 10

	var bg_color: Color
	var border_color: Color
	if udp_status == "waiting_ack":
		bg_color     = Color(0.20, 0.19, 0.07, 0.9)
		border_color = Color(1.0, 0.90, 0.20, 0.9)
	elif udp_status == "waiting_done":
		bg_color     = Color(0.07, 0.20, 0.22, 0.9)
		border_color = Color(0.20, 0.90, 1.0, 0.9)
	elif udp_status == "completed":
		bg_color     = Color(0.08, 0.25, 0.12, 0.9)
		border_color = Color(0.35, 1.0, 0.55, 0.9)
	elif udp_status.begins_with("error:"):
		bg_color     = Color(0.28, 0.10, 0.10, 0.9)
		border_color = Color(1.0, 0.30, 0.30, 0.9)
	elif is_queued:
		bg_color     = Color(0.22, 0.18, 0.10, 0.9)
		border_color = Color(1.0, 0.65, 0.10, 0.9)
	else:
		bg_color     = Color(0.15, 0.15, 0.15, 0.85)
		border_color = Color(0.30, 0.30, 0.30, 1.0)

	var row = PanelContainer.new()
	var style = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.set_border_width_all(1)
	style.border_color = border_color
	style.set_corner_radius_all(3)
	row.add_theme_stylebox_override("panel", style)
	container.add_child(row)

	var hbox = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 4)
	row.add_child(hbox)

	# Icon
	var icon_rect = TextureRect.new()
	icon_rect.custom_minimum_size = Vector2(14, 14)
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	if plant and plant.plant_icon:
		icon_rect.texture = plant.plant_icon
	hbox.add_child(icon_rect)

	# Plant name
	var name_lbl = Label.new()
	name_lbl.text = plant.plant_name if plant else plant_name_fallback
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	name_lbl.add_theme_font_size_override("font_size", FONT_SIZE)
	hbox.add_child(name_lbl)

	# Route
	var route_lbl = Label.new()
	route_lbl.text = source_slot + " → " + dest_slot
	route_lbl.add_theme_font_size_override("font_size", FONT_SIZE)
	hbox.add_child(route_lbl)

	# Time / UDP status
	var time_lbl = Label.new()
	time_lbl.custom_minimum_size = Vector2(58, 0)
	time_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	time_lbl.add_theme_font_size_override("font_size", FONT_SIZE)
	time_lbl.clip_text = true
	if udp_status == "waiting_ack":
		time_lbl.text = "Esp. ACK"
		time_lbl.modulate = Color(1.0, 0.90, 0.20)
	elif udp_status == "waiting_done":
		time_lbl.text = "Esp. DONE"
		time_lbl.modulate = Color(0.20, 0.90, 1.0)
	elif udp_status == "completed":
		time_lbl.text = "Completado"
		time_lbl.modulate = Color(0.45, 1.0, 0.60)
	elif udp_status == "en_cola":
		time_lbl.text = "En cola"
		time_lbl.modulate = Color(0.70, 0.70, 0.70)
	elif udp_status.begins_with("error:"):
		var reason = udp_status.substr(6)
		time_lbl.text = "✗ " + reason
		time_lbl.tooltip_text = "Error: " + reason
		time_lbl.modulate = Color(1.0, 0.35, 0.35)
	elif weeks_left < 0:
		time_lbl.text = "Despachado"
		time_lbl.modulate = Color(0.6, 0.9, 1.0)
	elif is_queued:
		time_lbl.text = "En espera"
		time_lbl.modulate = Color(1.0, 0.65, 0.2)
	elif weeks_left == 0:
		time_lbl.text = "Lista"
		time_lbl.modulate = Color(0.4, 1.0, 0.5)
	else:
		time_lbl.text = str(weeks_left) + " sem."
		time_lbl.modulate = Color(1.0, 0.9, 0.5)
	hbox.add_child(time_lbl)

# ============================================================
# UDP status helper
# ============================================================

# Returns a status string for a transfer_log entry based on UDPClient state.
# Possible values: "en_cola" | "waiting_ack" | "waiting_done" | "error:<reason>" | ""
func _compute_udp_status(entry: Dictionary) -> String:
	if GameManager.app_mode != GameManager.AppMode.REAL_ROBOT:
		return ""
	if entry.get("status", "queued") == "error":
		return "error:" + entry.get("error_reason", "unknown")
	var cmd_id = entry.get("cmd_id", -1)
	var cur_id = UDPClient.current_task.get("id", -1)
	if cmd_id == cur_id and cur_id != -1:
		match UDPClient.state:
			UDPClient.State.WAITING_ACK:  return "waiting_ack"
			UDPClient.State.WAITING_DONE: return "waiting_done"
	return "en_cola"
