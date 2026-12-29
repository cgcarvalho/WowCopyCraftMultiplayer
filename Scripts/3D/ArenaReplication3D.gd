extends RefCounted

const VERSION = 2
const STATIC_FIELDS = ["hero","skin","build","enemy_kind","enemy"]
const DYNAMIC_FIELDS = ["id","dormant","kit","aux","aux_time","healing","p","yaw","hp","max_hp","fury","cadence","cadence_time","shield","guard_time","cd","pose","pose_time","pose_duration","pose_serial","dance","damage","absorbed","moving","v","target"]
const CHUNK_BYTES = 1000
const MAX_CHUNKS = 64
var revision = -1
var roster: Dictionary = {}
var chunks: Dictionary = {}

func reset() -> void:
	revision = -1
	roster.clear()
	chunks.clear()

func accept_roster(states: Array, version: int) -> void:
	revision = version
	roster.clear()
	for state in states:
		var definition = {}
		for key in STATIC_FIELDS:definition[key]=state[key]
		roster[int(state.id)] = definition
	chunks.clear()

func encode(arena) -> PackedByteArray:
	var rows: Array = []
	for actor in arena.actors.values():
		var state = actor.snapshot(false)
		var row: Array = []
		for key in DYNAMIC_FIELDS:row.append(state[key])
		rows.append(row)
	return var_to_bytes([VERSION,arena.roster_revision,rows,arena.phase,arena.round_id,arena.snapshot_serial,arena.encounter.pack(),arena.selected_arena,arena.arena_revision,arena.rules.pack()]).compress(FileAccess.COMPRESSION_DEFLATE)

func decode(arena, packet: PackedByteArray) -> bool:
	if packet.is_empty() or packet.size()>CHUNK_BYTES*MAX_CHUNKS:return false
	var value = bytes_to_var(packet.decompress_dynamic(262144,FileAccess.COMPRESSION_DEFLATE))
	if not value is Array:return false
	# Accept the previous full-state envelope for local tools and stored probes.
	if value.size()==8:
		arena.receive_snapshot(value[0],value[1],value[2],value[3],value[4],value[5],value[6],value[7])
		return true
	if value.size()!=10 or value[0]!=VERSION or value[1]!=revision or not value[2] is Array:return false
	var states: Array = []
	for row in value[2]:
		if not row is Array or row.size()!=DYNAMIC_FIELDS.size() or not row[0] is int or not roster.has(row[0]):return false
		var state: Dictionary = roster[row[0]].duplicate()
		for index in DYNAMIC_FIELDS.size():state[DYNAMIC_FIELDS[index]]=row[index]
		states.append(state)
	arena.receive_snapshot(states,value[3],value[4],value[5],value[6],value[7],value[8],value[9])
	return true

func send(arena) -> void:
	var packet: PackedByteArray = arena.snapshot_packet()
	if packet.size()<=1200:
		for peer in arena.connected_peers(): arena.receive_frame.rpc_id(peer,packet)
		return
	var count = ceili(float(packet.size())/CHUNK_BYTES)
	if count>MAX_CHUNKS:return
	# Large transient frames remain disposable: never enqueue old snapshots on
	# the reliable stream that delivers builds, roster and round changes.
	for index in count:
		for peer in arena.connected_peers(): arena.receive_frame_chunk.rpc_id(peer,arena.snapshot_serial,index,count,packet.slice(index*CHUNK_BYTES,mini(packet.size(),(index+1)*CHUNK_BYTES)))

func receive_chunk(arena, serial: int, part: int, count: int, bytes: PackedByteArray) -> bool:
	if serial<=arena.last_serial or count<1 or count>MAX_CHUNKS or part<0 or part>=count or bytes.is_empty() or bytes.size()>CHUNK_BYTES:return false
	var now = Time.get_ticks_msec()
	for id in chunks.keys():
		if now-chunks[id].time>500 or id<=arena.last_serial:chunks.erase(id)
	if not chunks.has(serial):
		if chunks.size()>=4:chunks.erase(chunks.keys().min())
		chunks[serial]={"time":now,"count":count,"parts":{}}
	var frame: Dictionary = chunks[serial]
	if frame.count!=count:return false
	frame.parts[part]=bytes
	if frame.parts.size()!=count:return false
	var packet = PackedByteArray()
	for index in count:packet.append_array(frame.parts[index])
	chunks.erase(serial)
	return decode(arena,packet)
