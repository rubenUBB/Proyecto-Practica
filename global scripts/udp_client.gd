extends Node

# ============================================================
# UDPClient — Manages communication with the real robot.
#
# Protocol (wire format):
#   Send:  "<src><dst><id>"  e.g. "A01:B03:042"
#   ACK:   "ACK:<id>"        e.g. "ACK:042"
#   DONE:  "DONE:<id>"       e.g. "DONE:042"
#   ERR:   "ERR:<id>:<reason>"
#   STOP:  "STOP"            (emergency, no ACK expected)
# ============================================================

# --- Configuration ---
const CONFIG_PATH    = "user://udp_config.cfg"
const CONFIG_SECTION = "udp"

var target_ip:   String = "192.168.1.100"
var target_port: int    = 5005
var listen_port: int    = 5006

# --- Protocol constants ---
const ACK_TIMEOUT:  float = 3.0   # seconds to wait for ACK before retrying
const DONE_TIMEOUT: float = 60.0  # seconds to wait for DONE before alerting
const MAX_RETRIES:  int   = 3

# --- Signals ---
signal ack_received(cmd_id: int)
signal task_done(cmd_id: int)
signal task_error(cmd_id: int, reason: String)   # ERR from robot OR DONE timeout
signal connection_error(cmd_id: int)             # no ACK after max retries
signal queue_changed()                           # queue or state changed (for UI)

# --- State machine ---
enum State { IDLE, WAITING_ACK, WAITING_DONE }
var state: State = State.IDLE

# --- Task queue ---
# Each task: { id, source_slot_id, dest_slot_id, wire_msg, retries }
var task_queue:   Array      = []
var current_task: Dictionary = {}
var _cmd_counter: int        = 0

# --- Internal timers ---
var _ack_timer:  float = 0.0
var _done_timer: float = 0.0

# --- Socket (single, bound to listen_port — used for both send and receive) ---
var _socket: PacketPeerUDP = null

# ============================================================
func _ready() -> void:
	_load_config()
	_start_listening()

func _start_listening() -> void:
	if _socket:
		_socket.close()
	_socket = PacketPeerUDP.new()
	var err = _socket.bind(listen_port)
	if err != OK:
		push_error("[UDPClient] Could not bind socket on port %d: %s" % [listen_port, error_string(err)])
	else:
		print("[UDPClient] Socket bound to port %d (send + receive)" % listen_port)

func _process(delta: float) -> void:
	_poll_incoming()
	_tick_timers(delta)

# ============================================================
# Incoming message handling
# ============================================================
func _poll_incoming() -> void:
	if not _socket:
		return
	while _socket.get_available_packet_count() > 0:
		var raw  = _socket.get_packet()
		var msg  = raw.get_string_from_utf8().strip_edges()
		_handle_incoming(msg)

func _handle_incoming(msg: String) -> void:
	print("[UDPClient] Received: ", msg)
	var parts = msg.split(":")
	if parts.is_empty():
		return
	var msg_type = parts[0].to_upper()

	match msg_type:
		"ACK":
			if parts.size() < 2:
				return
			var id = parts[1].to_int()
			if state == State.WAITING_ACK and not current_task.is_empty() and current_task["id"] == id:
				state       = State.WAITING_DONE
				_ack_timer  = 0.0
				_done_timer = DONE_TIMEOUT
				emit_signal("ack_received", id)
				emit_signal("queue_changed")
				print("[UDPClient] ACK cmd %d — waiting for DONE..." % id)

		"DONE":
			if parts.size() < 2:
				return
			var id = parts[1].to_int()
			if state == State.WAITING_DONE and not current_task.is_empty() and current_task["id"] == id:
				_done_timer  = 0.0
				var done_id  = current_task["id"]
				current_task = {}
				state        = State.IDLE
				emit_signal("task_done", done_id)
				emit_signal("queue_changed")
				print("[UDPClient] DONE cmd %d — processing next." % done_id)
				_process_next()

		"ERR":
			if parts.size() < 2:
				return
			var id     = parts[1].to_int()
			var reason = parts[2] if parts.size() > 2 else "unknown"
			if not current_task.is_empty() and current_task["id"] == id:
				var err_id   = current_task["id"]
				current_task = {}
				state        = State.IDLE
				_ack_timer   = 0.0
				_done_timer  = 0.0
				emit_signal("task_error", err_id, reason)
				emit_signal("queue_changed")
				print("[UDPClient] ERR cmd %d: %s" % [err_id, reason])

# ============================================================
# Timeout handling
# ============================================================
func _tick_timers(delta: float) -> void:
	match state:
		State.WAITING_ACK:
			_ack_timer -= delta
			if _ack_timer <= 0.0:
				_on_ack_timeout()
		State.WAITING_DONE:
			_done_timer -= delta
			if _done_timer <= 0.0:
				_on_done_timeout()

func _on_ack_timeout() -> void:
	if current_task.is_empty():
		return
	current_task["retries"] += 1
	if current_task["retries"] <= MAX_RETRIES:
		print("[UDPClient] ACK timeout — retrying (%d/%d)..." % [current_task["retries"], MAX_RETRIES])
		_send_raw(current_task["wire_msg"])
		_ack_timer = ACK_TIMEOUT
	else:
		print("[UDPClient] Max retries reached — connection error.")
		var err_id   = current_task["id"]
		current_task = {}
		state        = State.IDLE
		emit_signal("connection_error", err_id)
		emit_signal("queue_changed")

func _on_done_timeout() -> void:
	if current_task.is_empty():
		return
	_done_timer = 0.0
	var err_id = current_task["id"]
	# Keep current_task so retry_current() can resend if user decides to.
	# Transition to IDLE so the queue doesn't stay blocked forever.
	current_task = {}
	state        = State.IDLE
	emit_signal("task_error", err_id, "timeout")
	emit_signal("queue_changed")
	print("[UDPClient] DONE timeout for cmd %d — robot possibly stuck." % err_id)

# ============================================================
# Public API
# ============================================================

# Enqueue a transfer. Returns the cmd_id assigned to this task.
func enqueue_transfer(source_slot_id: String, dest_slot_id: String) -> int:
	_cmd_counter += 1
	var task = {
		"id":            _cmd_counter,
		"source_slot_id": source_slot_id,
		"dest_slot_id":   dest_slot_id,
		"wire_msg":       _to_wire(source_slot_id) + ":" + _to_wire(dest_slot_id) + ":" + ("%03d" % _cmd_counter),
		"retries":        0
	}
	task_queue.append(task)
	emit_signal("queue_changed")
	print("[UDPClient] Enqueued cmd %d: %s → %s" % [task["id"], source_slot_id, dest_slot_id])
	if state == State.IDLE:
		_process_next()
	return _cmd_counter

# Discard all queued tasks that haven't started yet (does not cancel current in-flight task).
func clear_queue() -> void:
	task_queue.clear()
	emit_signal("queue_changed")

# Retry the task that failed (call after task_error or connection_error).
func retry_current_task(cmd_id: int) -> void:
	# Check if it's still the current task
	if not current_task.is_empty() and current_task["id"] == cmd_id:
		current_task["retries"] = 0
		state      = State.WAITING_ACK
		_ack_timer = ACK_TIMEOUT
		_send_raw(current_task["wire_msg"])
		emit_signal("queue_changed")

# Emergency stop — sent immediately, bypasses queue.
func send_stop() -> void:
	_send_raw("STOP")
	task_queue.clear()
	current_task = {}
	state        = State.IDLE
	_ack_timer   = 0.0
	_done_timer  = 0.0
	emit_signal("queue_changed")
	print("[UDPClient] STOP sent.")

# Send a direct movement command code (0..4) to the robot controller.
# Intended for manual controls in real_robot_mode.
func send_manual_command(command_code: int) -> void:
	if command_code < 0 or command_code > 4:
		push_error("[UDPClient] Invalid manual command code: %d (expected 0..4)" % command_code)
		return
	_send_raw(str(command_code))
	print("[UDPClient] Manual command sent: %d" % command_code)

# Restart the listen socket on a new port (call after changing listen_port).
func restart_listen() -> void:
	_start_listening()

# ============================================================
# Internal helpers
# ============================================================
func _process_next() -> void:
	if task_queue.is_empty():
		state = State.IDLE
		emit_signal("queue_changed")
		return
	current_task               = task_queue.pop_front()
	current_task["retries"]    = 0
	state                      = State.WAITING_ACK
	_ack_timer                 = ACK_TIMEOUT
	_send_raw(current_task["wire_msg"])
	emit_signal("queue_changed")
	print("[UDPClient] Sending cmd %d: %s" % [current_task["id"], current_task["wire_msg"]])

# Convert internal slot ID "A-1" → wire format "A01", "B-12" → "B12".
func _to_wire(slot_id: String) -> String:
	var upper = slot_id.strip_edges().to_upper()
	var dash  = upper.find("-")
	if dash < 0:
		return slot_id
	var row = upper.substr(0, dash)
	var col = upper.substr(dash + 1).to_int()
	return row + ("%02d" % col)

func _send_raw(message: String) -> void:
	if _socket == null:
		push_error("[UDPClient] Socket not initialized.")
		return
	var err = _socket.set_dest_address(target_ip, target_port)
	if err != OK:
		push_error("[UDPClient] Could not set destination: " + error_string(err))
		return
	err = _socket.put_packet(message.to_utf8_buffer())
	if err != OK:
		push_error("[UDPClient] Failed to send packet: " + error_string(err))
		return
	print("[UDPClient] Sent → %s:%d  msg: %s" % [target_ip, target_port, message])

# ============================================================
# Config persistence
# ============================================================
func _load_config() -> void:
	var cfg = ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		target_ip   = cfg.get_value(CONFIG_SECTION, "ip",          target_ip)
		target_port = cfg.get_value(CONFIG_SECTION, "port",        target_port)
		listen_port = cfg.get_value(CONFIG_SECTION, "listen_port", listen_port)

func save_config() -> void:
	var cfg = ConfigFile.new()
	cfg.set_value(CONFIG_SECTION, "ip",          target_ip)
	cfg.set_value(CONFIG_SECTION, "port",        target_port)
	cfg.set_value(CONFIG_SECTION, "listen_port", listen_port)
	cfg.save(CONFIG_PATH)
