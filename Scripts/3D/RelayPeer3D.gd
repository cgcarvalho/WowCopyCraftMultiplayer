extends MultiplayerPeerExtension
## Godot RPC transport over one outbound WebSocket per player.
## The relay owns IDs; player 1 remains the authoritative game host.
signal room_ready(code: String)
signal recovered
signal peer_recovered(id: int)
signal failed(code: String)
const PROTOCOL=1
const MAX_PACKET=65536
var socket: WebSocketPeer
var endpoint=""
var room_code=""
var resume_token=""
var host=false
var peer_ids: Array[int]=[]
var suspended: Dictionary={}
var recovering=false
var host_suspended=false
var last_error=""
var _uid=0
var _status=MultiplayerPeer.CONNECTION_DISCONNECTED
var _target=0
var _mode=MultiplayerPeer.TRANSFER_MODE_RELIABLE
var _channel=0
var _refuse=false
var _packets: Array[Dictionary]=[]
var _packet_bytes=0
var _hello_sent=false
var _accepted=false
var _manual=false
var _retry_at=0
var _retry_delay=1000
var _deadline=0
var _heartbeat_at=0

func connect_room(url: String, create: bool, code: String="") -> Error:
	endpoint=url; host=create; room_code=code; _uid=1 if host else 0
	_status=MultiplayerPeer.CONNECTION_CONNECTING; _manual=false
	_deadline=Time.get_ticks_msec()+180000
	return _open_socket()

func _open_socket() -> Error:
	socket=WebSocketPeer.new(); socket.inbound_buffer_size=1048576; socket.outbound_buffer_size=1048576; socket.max_queued_packets=2048
	_hello_sent=false; _accepted=false
	var error=socket.connect_to_url(endpoint)
	if error!=OK: _retry_at=Time.get_ticks_msec()+_retry_delay
	return error

func _send_control(value: Dictionary) -> void:
	if socket!=null and socket.get_ready_state()==WebSocketPeer.STATE_OPEN: socket.send_text(JSON.stringify(value))

func _poll() -> void:
	if _manual or _status==MultiplayerPeer.CONNECTION_DISCONNECTED: return
	var now=Time.get_ticks_msec()
	if socket==null:
		if now>=_retry_at: _open_socket()
	else:
		socket.poll()
		var state=socket.get_ready_state()
		if state==WebSocketPeer.STATE_OPEN:
			if not _hello_sent:
				_hello_sent=true
				_send_control({"type":"resume","protocol":PROTOCOL,"token":resume_token} if not resume_token.is_empty() else {"type":"create" if host else "join","protocol":PROTOCOL,"code":room_code})
		# The final error/room_closed frame can arrive in the same poll as the close handshake.
		var count=0
		while socket.get_available_packet_count()>0 and count<512:
			count+=1; var bytes=socket.get_packet()
			if socket.was_string_packet():
				var value=JSON.parse_string(bytes.get_string_from_utf8())
				if value is Dictionary: _control(value)
			else: _packet(bytes)
			if _manual or _status==MultiplayerPeer.CONNECTION_DISCONNECTED: return
		if state==WebSocketPeer.STATE_OPEN and _accepted and now>=_heartbeat_at:
			_heartbeat_at=now+20000; _send_control({"type":"heartbeat"})
		elif state==WebSocketPeer.STATE_CLOSED:
			var close_code=socket.get_close_code()
			var reason=socket.get_close_reason()
			if close_code==1008 or close_code==1000 and reason in ["host_left","room_closed","removed","connection_lost","service_stopped"]:
				_fail(reason); return
			_retry()
	if not _accepted and now>_deadline: _fail("connection_timeout")

func _retry() -> void:
	if socket!=null: socket=null
	_packets.clear(); _packet_bytes=0
	_accepted=false; _hello_sent=false
	if not resume_token.is_empty() and not recovering:
		recovering=true; _deadline=Time.get_ticks_msec()+120000
	_retry_at=Time.get_ticks_msec()+_retry_delay; _retry_delay=mini(8000,_retry_delay*2)

func _control(value: Dictionary) -> void:
	match str(value.get("type","")):
		"welcome":
			if int(value.get("protocol",0))!=PROTOCOL: _fail("version_mismatch"); return
			var id=int(value.get("id",0))
			if id<1 or id>4 or host and id!=1 or not host and id==1: _fail("bad_session"); return
			var was_connected=_status==MultiplayerPeer.CONNECTION_CONNECTED
			_uid=id; room_code=str(value.code); resume_token=str(value.token)
			_status=MultiplayerPeer.CONNECTION_CONNECTED; _accepted=true; _retry_delay=1000; _heartbeat_at=0
			recovering=false; host_suspended=not bool(value.get("host_online",true))
			suspended.clear()
			for offline in value.get("suspended",[]): suspended[int(offline)]=true
			var next: Array[int]=[]
			for other in value.get("peers",[]):
				var other_id=int(other)
				if other_id>0 and other_id!=_uid: next.append(other_id)
			for other in peer_ids.duplicate():
				if other not in next: peer_ids.erase(other); suspended.erase(other); peer_disconnected.emit(other)
			room_ready.emit(room_code)
			for other in next:
				if other not in peer_ids: peer_ids.append(other); peer_connected.emit(other)
			if was_connected: recovered.emit()
		"session": resume_token=str(value.get("token",resume_token))
		"peer_joined":
			var id=int(value.get("id",0))
			if host and id>1 and id<=4 and id not in peer_ids: peer_ids.append(id); peer_connected.emit(id)
		"peer_left":
			var id=int(value.get("id",0)); suspended.erase(id)
			if id in peer_ids: peer_ids.erase(id); peer_disconnected.emit(id)
		"peer_suspended":
			var id=int(value.get("id",0)); suspended[id]=true
			if id==1: host_suspended=true
		"peer_resumed":
			var id=int(value.get("id",0)); suspended.erase(id)
			if id==1: host_suspended=false
			peer_recovered.emit(id)
		"server_restart":
			recovering=true; _accepted=false; _deadline=Time.get_ticks_msec()+120000
			if socket!=null: socket.close(1012,"restart")
		"room_closed": _fail(str(value.get("code","room_closed")))
		"error":
			if bool(value.get("retry",false)):
				if socket!=null: socket.close(1012,"retry")
			else: _fail(str(value.get("code","bad_request")))

func _packet(bytes: PackedByteArray) -> void:
	if not _accepted or bytes.size()<=8 or bytes.size()>MAX_PACKET+8 or bytes[0]!=PROTOCOL or bytes[1]>2 or bytes[2]>7: return
	var sender=bytes.decode_s32(4)
	if sender not in peer_ids or not host and sender!=1: return
	if _packet_bytes+bytes.size()>4194304:
		if bytes[1]!=MultiplayerPeer.TRANSFER_MODE_RELIABLE: return
		_fail("slow_connection"); return
	_packets.append({"peer":sender,"mode":bytes[1],"channel":bytes[2],"data":bytes.slice(8)})
	_packet_bytes+=bytes.size()-8

func _fail(code: String) -> void:
	last_error=code; _status=MultiplayerPeer.CONNECTION_DISCONNECTED; recovering=false; _accepted=false
	if socket!=null: socket.close(1000,"error")
	failed.emit(code)

func _close() -> void:
	_manual=true; _status=MultiplayerPeer.CONNECTION_DISCONNECTED; recovering=false
	if socket!=null:
		_send_control({"type":"leave"}); socket.poll(); socket.close(1000,"left"); socket.poll()
	socket=null; resume_token=""; peer_ids.clear(); suspended.clear(); _packets.clear(); _packet_bytes=0

func _disconnect_peer(peer: int, _force: bool) -> void:
	if host and peer>1: _send_control({"type":"kick","id":peer})
	elif peer==1: _close()

func _get_available_packet_count() -> int: return _packets.size()
func _get_connection_status() -> MultiplayerPeer.ConnectionStatus: return _status
func _get_unique_id() -> int: return maxi(1,_uid)
func _is_server() -> bool: return host
func _is_server_relay_supported() -> bool: return false
func _get_max_packet_size() -> int: return MAX_PACKET
func _get_packet_peer() -> int: return 0 if _packets.is_empty() else int(_packets[0].peer)
func _get_packet_channel() -> int: return 0 if _packets.is_empty() else int(_packets[0].channel)
func _get_packet_mode() -> MultiplayerPeer.TransferMode: return MultiplayerPeer.TRANSFER_MODE_RELIABLE if _packets.is_empty() else int(_packets[0].mode)
func _get_transfer_mode() -> MultiplayerPeer.TransferMode: return _mode
func _get_transfer_channel() -> int: return _channel
func _set_target_peer(peer: int) -> void: _target=peer
func _set_transfer_mode(mode: MultiplayerPeer.TransferMode) -> void: _mode=mode
func _set_transfer_channel(channel: int) -> void: _channel=channel
func _is_refusing_new_connections() -> bool: return _refuse
func _set_refuse_new_connections(enable: bool) -> void: _refuse=enable; _send_control({"type":"refuse","enabled":enable})

func _get_packet_script() -> PackedByteArray:
	if _packets.is_empty(): return PackedByteArray()
	var packet: Dictionary=_packets.pop_front(); _packet_bytes-=packet.data.size(); return packet.data

func _put_packet_script(buffer: PackedByteArray) -> Error:
	if buffer.size()>MAX_PACKET: return ERR_INVALID_PARAMETER
	# Resume restores full game state; never replay gameplay commands during a network outage.
	if not _accepted or socket==null or socket.get_ready_state()!=WebSocketPeer.STATE_OPEN: return OK
	if not host and _target!=1: return ERR_INVALID_PARAMETER
	if _mode!=MultiplayerPeer.TRANSFER_MODE_RELIABLE and socket.get_current_outbound_buffered_amount()>65536: return OK
	var frame=PackedByteArray(); frame.resize(8); frame[0]=PROTOCOL; frame[1]=_mode; frame[2]=_channel; frame[3]=0; frame.encode_s32(4,_target); frame.append_array(buffer)
	var error=socket.put_packet(frame)
	if error!=OK: socket.close(1013,"slow_connection")
	return OK

func transport_ready() -> bool: return _accepted and not recovering and not host_suspended
