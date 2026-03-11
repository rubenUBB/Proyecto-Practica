extends Node

const CONFIG_PATH = "user://udp_config.cfg"
const CONFIG_SECTION = "udp"

var target_ip: String = "192.168.1.100"
var target_port: int = 5005

var _socket: PacketPeerUDP = null

func _ready() -> void:
	_socket = PacketPeerUDP.new()
	_load_config()

func _load_config() -> void:
	var cfg = ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		target_ip   = cfg.get_value(CONFIG_SECTION, "ip",   target_ip)
		target_port = cfg.get_value(CONFIG_SECTION, "port", target_port)

func save_config() -> void:
	var cfg = ConfigFile.new()
	cfg.set_value(CONFIG_SECTION, "ip",   target_ip)
	cfg.set_value(CONFIG_SECTION, "port", target_port)
	cfg.save(CONFIG_PATH)

# Send a transfer command to the real robot.
# slot_ids must be in "A-1" / "B-3" format (as used internally).
# They will be converted to the wire format: "A01:B03".
func send_transfer(source_slot_id: String, dest_slot_id: String) -> void:
	var msg = _to_wire(source_slot_id) + ":" + _to_wire(dest_slot_id)
	_send_raw(msg)
	print("[UDPClient] Sent transfer command: ", msg, " -> ", target_ip, ":", target_port)

# Convert internal slot ID "A-1" → wire format "A01", "B-12" → "B12".
func _to_wire(slot_id: String) -> String:
	var upper = slot_id.strip_edges().to_upper()
	var dash = upper.find("-")
	if dash < 0:
		return slot_id
	var row = upper.substr(0, dash)             # "A" or "B"
	var col = upper.substr(dash + 1).to_int()   # column number
	return row + ("%02d" % col)

func _send_raw(message: String) -> void:
	if _socket == null:
		push_error("[UDPClient] Socket not initialized.")
		return
	var buf = message.to_utf8_buffer()
	var err = _socket.set_dest_address(target_ip, target_port)
	if err != OK:
		push_error("[UDPClient] Could not set destination: ", error_string(err))
		return
	err = _socket.put_packet(buf)
	if err != OK:
		push_error("[UDPClient] Failed to send packet: ", error_string(err))
