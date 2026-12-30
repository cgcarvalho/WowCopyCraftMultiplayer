extends Node
const Peer=preload("res://Scripts/3D/RelayPeer3D.gd")
var arena
var peer
var room_code=""
var last_error=""
var host_initialized=false
var _notice_time=0.0
const ERRORS={
	"room_not_found":"Sala não encontrada. Confira o código com o anfitrião.","invalid_code":"Digite o código de seis caracteres da sala.",
	"room_full":"A sala já tem quatro jogadores.","host_left":"O anfitrião encerrou a sala.","room_closed":"A sala foi encerrada.",
	"connection_timeout":"Não foi possível alcançar o serviço de salas. Tente novamente.","version_mismatch":"Atualize o jogo: a versão da conexão online é diferente.",
	"rate_limit":"Muitas tentativas. Aguarde um pouco e tente novamente.","session_expired":"A sessão expirou. Entre novamente com o código da sala.",
	"bad_session":"A sessão não é mais válida. Entre novamente pelo código.","service_full":"O serviço está ocupado. Tente novamente em alguns instantes.",
	"removed":"Você foi removido da sala.","connection_lost":"A conexão com a sala foi encerrada.","service_stopped":"O serviço de salas foi encerrado.",
	"slow_connection":"A conexão não conseguiu acompanhar a partida. Tente entrar novamente.","not_configured":"O serviço online ainda não foi configurado neste jogo."
}

func endpoint() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--relay-url="): return arg.trim_prefix("--relay-url=")
	var config=ConfigFile.new()
	if config.load("user://online_3d.cfg")==OK:
		var local=str(config.get_value("online","endpoint",""))
		if not local.is_empty(): return local
	config=ConfigFile.new()
	if config.load("res://Config/online.cfg")==OK: return str(config.get_value("online","endpoint",""))
	return ""

func active() -> bool: return peer!=null and arena.multiplayer.multiplayer_peer==peer
func reconnecting() -> bool: return active() and arena.phase!="menu" and not peer.transport_ready()
func peer_available(id: int) -> bool: return active() and peer.transport_ready() and id in peer.peer_ids and not peer.suspended.get(id,false)

func start(create: bool, code: String="") -> Error:
	if arena.phase!="menu" or arena.connection_pending: return ERR_ALREADY_IN_USE
	code=normalize_code(code)
	if not create and not valid_code(code): arena.message(ERRORS.invalid_code); return ERR_INVALID_PARAMETER
	var url=endpoint().strip_edges()
	if url.is_empty(): arena.message(ERRORS.not_configured); return ERR_UNCONFIGURED
	if not valid_url(url): arena.message("Use uma conexão segura ao serviço de salas."); return ERR_INVALID_PARAMETER
	last_error=""; host_initialized=false; room_code=""; _notice_time=0
	peer=Peer.new(); peer.room_ready.connect(_ready_room); peer.recovered.connect(_recovered)
	peer.peer_recovered.connect(func(_id): _recovered()); peer.failed.connect(_failed)
	var error=peer.connect_room(url,create,code)
	if error!=OK: peer._close(); peer=null; arena.message("Não foi possível iniciar a conexão online."); return error
	if arena.multiplayer is SceneMultiplayer: arena.multiplayer.server_relay=false
	arena.connection_pending=true; arena.remote_arena_revision=-1; arena.training=false
	arena.multiplayer.multiplayer_peer=peer
	arena.message("Conectando ao serviço de salas… A primeira conexão pode levar cerca de um minuto.")
	return OK

func _failed(code: String) -> void:
	last_error=ERRORS.get(code,"Não foi possível manter a conexão com a sala.")
	_finish_failure.call_deferred()

func _finish_failure() -> void:
	# A custom peer may fail before SceneMultiplayer has admitted logical peer 1.
	if peer!=null and not last_error.is_empty(): arena.disconnect_game(last_error)

func _ready_room(code: String) -> void:
	room_code=code
	if peer.host and not host_initialized:
		host_initialized=true; arena.connection_pending=false; arena.prepare_build(); arena.initialize_world(); arena.camp.enter()
		arena.message("Sala "+code+" criada. Compartilhe o código com até três aliados.")

func _recovered() -> void:
	if not active() or arena.phase=="menu": return
	if arena.multiplayer.is_server(): arena.broadcast_roster()
	else: arena.relay_resync.rpc_id(1)
	arena.message("Conexão com a sala restabelecida.")

func close() -> void:
	if peer!=null: peer._close()
	peer=null; room_code=""; host_initialized=false; last_error=""

func error_message(fallback: String) -> String: return last_error if not last_error.is_empty() else fallback

func _process(delta: float) -> void:
	if reconnecting():
		_notice_time-=delta
		if _notice_time<=0: _notice_time=2; arena.message("Reconectando à sala "+room_code+"…")
	else: _notice_time=0

static func normalize_code(code: String) -> String: return code.strip_edges().replace(" ","").replace("-","").to_upper()
static func valid_code(code: String) -> bool:
	if code.length()!=6: return false
	for character in code:
		if character not in "ABCDEFGHJKLMNPQRSTUVWXYZ23456789": return false
	return true

static func valid_url(url: String) -> bool:
	if url.contains("@") or url.contains(" ") or url.contains("#"): return false
	return url.begins_with("wss://") and url.length()>7 or url.begins_with("ws://127.0.0.1:") or url.begins_with("ws://localhost:")
