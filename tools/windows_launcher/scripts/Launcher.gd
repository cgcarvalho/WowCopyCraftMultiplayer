extends Control
const Contract=preload("res://scripts/Contract.gd")
const Store=preload("res://scripts/InstallStore.gd")
const Verifier=preload("res://scripts/ReleaseVerifier.gd")
const Installer=preload("res://scripts/ZipInstaller.gd")
const Transport=preload("res://scripts/UpdateTransport.gd")

var auto_start=true
var store=Store.new()
var transport
var worker: Thread
var instance_lock=TCPServer.new()
var status: Label
var details: Label
var version_label: Label
var bar: ProgressBar
var play: Button
var retry: Button
var close_button: Button
var previous: Button
var busy=false
var installing=false
var play_requested=false
var closing=false
var game_pid=-1
var waiting_boot=false
var launch_started=0
var fallback_used=false

# System boundaries are overridable by the regression harness, which is excluded from export.
func installation_root() -> String:return OS.get_executable_path().get_base_dir()
func manifest_endpoint() -> String:return Contract.MANIFEST_URL
func release_key() -> CryptoKey:return Verifier.load_public()
func package_endpoint(manifest: Dictionary) -> String:return Contract.asset_url(manifest)
func spawn_game(path: String,args: PackedStringArray) -> int:return OS.create_process(path,args,false)
func process_running(pid: int) -> bool:return OS.is_process_running(pid)
func exit_launcher() -> void:get_tree().quit()

func background_window() -> void:
	# Godot's main window cannot be hidden; minimize it while monitoring the game.
	if DisplayServer.get_name()!="headless":get_window().mode=Window.MODE_MINIMIZED

func restore_window() -> void:
	if DisplayServer.get_name()!="headless":get_window().mode=Window.MODE_WINDOWED;get_window().grab_focus()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_window().title="World of Copycraft · Atualização"
	get_tree().auto_accept_quit=false;OS.low_processor_usage_mode=true
	build_ui()
	transport=Transport.new();add_child(transport);transport.progress.connect(show_progress)
	if auto_start:begin.call_deferred()

func panel_style(color: Color,border: Color) -> StyleBoxFlat:
	var style=StyleBoxFlat.new();style.bg_color=color;style.border_color=border;style.set_border_width_all(1);style.set_corner_radius_all(9);style.set_content_margin_all(12)
	return style

func label(text_: String,size_: int,color: Color) -> Label:
	var node=Label.new();node.text=text_;node.add_theme_font_size_override("font_size",size_);node.add_theme_color_override("font_color",color);return node

func button(text_: String,callback: Callable) -> Button:
	var node=Button.new();node.text=text_;node.custom_minimum_size=Vector2(0,42);node.size_flags_horizontal=Control.SIZE_EXPAND_FILL;node.pressed.connect(callback);return node

func build_ui() -> void:
	var theme_=Theme.new();theme_.default_font_size=16
	theme_.set_stylebox("normal","Button",panel_style(Color("172633"),Color("60717b")))
	theme_.set_stylebox("hover","Button",panel_style(Color("283d4b"),Color("d2ae67")))
	theme_.set_stylebox("focus","Button",panel_style(Color(0,0,0,0),Color("f0d59a")))
	theme_.set_stylebox("disabled","Button",panel_style(Color("15202a"),Color("32434f")));theme=theme_
	var margin=MarginContainer.new();margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+edge,30)
	add_child(margin);var box=VBoxContainer.new();box.add_theme_constant_override("separation",14);margin.add_child(box)
	var header=HBoxContainer.new();header.add_theme_constant_override("separation",18);box.add_child(header)
	var icon=TextureRect.new();icon.texture=load("res://art/icon.png");icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;icon.custom_minimum_size=Vector2(78,78);header.add_child(icon)
	var title=VBoxContainer.new();title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(title)
	title.add_child(label("WORLD OF COPYCRAFT",25,Color("efd59f")));title.add_child(label("Seu grupo. Sua aventura. Sempre atualizado.",14,Color("a8bdc7")))
	version_label=label("Preparando o jogo…",13,Color("a8bdc7"));title.add_child(version_label)
	status=label("Verificando atualizações…",21,Color("f4eddd"));status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;box.add_child(status)
	details=label("As atualizações são instaladas antes de abrir o jogo.",14,Color("b5c6ce"));details.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;details.custom_minimum_size=Vector2(0,55);details.max_lines_visible=3;box.add_child(details)
	bar=ProgressBar.new();bar.custom_minimum_size.y=22;bar.show_percentage=false
	bar.add_theme_stylebox_override("background",panel_style(Color("172633"),Color("435867")));bar.add_theme_stylebox_override("fill",panel_style(Color("be985d"),Color("e8cc92")));box.add_child(bar)
	var spacer=Control.new();spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL;box.add_child(spacer)
	var row=HBoxContainer.new();row.add_theme_constant_override("separation",10);box.add_child(row)
	play=button("Jogar versão atual",request_play);play.disabled=true;row.add_child(play)
	retry=button("Tentar novamente",begin);retry.disabled=true;row.add_child(retry)
	close_button=button("Fechar",request_close);row.add_child(close_button)
	previous=button("Restaurar versão anterior",restore_previous);previous.custom_minimum_size.y=29;previous.visible=false;box.add_child(previous)
	box.add_child(label("Os seus saves, personagens e configurações são preservados.",12,Color("8fa7b3")))

func update_controls() -> void:
	var available=not store.root.is_empty() and store.valid_version(str(store.state.get("active","")))
	play.disabled=not available or installing or game_pid>0
	retry.disabled=busy or game_pid>0
	previous.visible=not store.root.is_empty() and store.valid_version(str(store.state.get("previous","")))
	previous.disabled=busy or game_pid>0
	if available:version_label.text="Versão instalada: "+str(store.state.active)

func begin() -> void:
	if busy or game_pid>0:return
	if store.root.is_empty():
		var error=store.configure(installation_root())
		if not error.is_empty():fail(error);retry.disabled=true;return
		var port=50000+store.root.sha256_text().substr(0,4).hex_to_int()%10000
		if instance_lock.listen(port,"127.0.0.1")!=OK:fail("O jogo ou outro iniciador desta instalação já está aberto.");play.disabled=true;retry.disabled=true;return
		# Reattach if the launcher was closed unexpectedly while the game survived.
		var remembered=store.state.get("running_pid",store.state.get("pending",{}).get("pid",-1))
		if (remembered is int or remembered is float) and remembered>0 and process_running(int(remembered)):
			game_pid=int(remembered);waiting_boot=not store.state.get("pending",{}).is_empty();launch_started=Time.get_ticks_msec()
			status.text="O jogo já está aberto.";update_controls();background_window();return
		store.recover_pending()
	busy=true;transport.cancelled=false;play_requested=false;bar.indeterminate=true;status.text="Verificando atualizações…";details.text="Consultando a versão publicada do jogo.";update_controls()
	var response=await transport.fetch(manifest_endpoint(),Contract.MAX_MANIFEST)
	if await handle_interrupt():return
	if response.has("error") or int(response.get("code",0))!=200 or int(response.get("result",-1))!=HTTPRequest.RESULT_SUCCESS:
		finish_offline("Não foi possível consultar atualizações agora.");return
	var checked=Verifier.verify(response.body,release_key())
	if checked.has("error"):finish_offline(str(checked.error));return
	var manifest: Dictionary=checked.manifest
	if Contract.newer(manifest.min_launcher,Contract.VERSION):
		finish_offline("Esta publicação precisa de um iniciador mais recente. Baixe o pacote completo na página de versões.");return
	if not Contract.newer(manifest.version,str(store.state.active)):
		busy=false;status.text="Seu jogo está atualizado.";start_game(str(store.state.active));return
	if store.state.get("rejected","")==manifest.version:
		finish_offline("A versão anterior foi mantida após uma falha ao abrir a atualização.");return
	status.text="Atualizando para "+manifest.version;details.text="Baixando os arquivos. Você também pode jogar a versão instalada e atualizar depois.";bar.indeterminate=false;bar.value=0
	var part=store.root.path_join(".update/download-"+manifest.version+".zip.part")
	if not store.safe_file(part) or not store.safe_file(part+".segment"):finish_offline("O caminho de download não é seguro.");return
	var result=await transport.download(package_endpoint(manifest),part,int(manifest.package.bytes))
	if await handle_interrupt():return
	if result.has("error"):finish_offline(str(result.error));return
	installing=true;bar.indeterminate=true;status.text="Conferindo e instalando…";details.text="A versão atual fica preservada até a nova abrir corretamente.";update_controls()
	worker=Thread.new();worker.start(Installer.install.bind(store.root,part,manifest))
	while worker.is_alive():await get_tree().process_frame
	result=worker.wait_to_finish();worker=null;installing=false
	if await handle_interrupt():return
	if result.has("error"):
		if result.get("discard",false):DirAccess.remove_absolute(part)
		finish_offline(str(result.error));return
	DirAccess.remove_absolute(part);busy=false;start_game(manifest.version)

func handle_interrupt() -> bool:
	if closing:exit_launcher();return true
	if play_requested:busy=false;start_game(str(store.state.active));return true
	return false

func show_progress(received: int,total: int) -> void:
	bar.value=100.0*received/maxi(1,total)
	details.text="Baixando %.0f de %.0f MB · %.0f%%" % [received/1048576.0,total/1048576.0,bar.value]

func finish_offline(message: String) -> void:
	busy=false;installing=false;bar.indeterminate=false;status.text="Você pode continuar jogando.";details.text=message;update_controls()
	# A failed check never prevents opening the already installed version.
	if store.valid_version(str(store.state.get("active",""))):start_game(str(store.state.active))

func fail(message: String) -> void:
	busy=false;bar.indeterminate=false;status.text="Não foi possível abrir o jogo.";details.text=message;update_controls()

func request_play() -> void:
	if installing or game_pid>0:return
	if busy:play_requested=true;transport.cancelled=true
	else:start_game(str(store.state.active))

func request_close() -> void:
	if game_pid>0:background_window();return
	closing=true;transport.cancelled=true
	if not busy and not installing:exit_launcher()

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST:request_close()

func start_game(version: String) -> void:
	if game_pid>0:return
	if not store.valid_version(version):fail("A instalação está incompleta. Extraia novamente o pacote completo.");return
	var token=Crypto.new().generate_random_bytes(16).hex_encode()
	if not store.begin_launch(version,-1,token):fail("Não foi possível registrar a abertura do jogo.");return
	game_pid=spawn_game(store.version_dir(version).path_join(Contract.ENTRY),["--","--update-token="+token])
	if game_pid<=0:
		game_pid=-1;store.reject_launch();recover_launch(version);return
	store.state.pending.pid=game_pid;store.state.running_pid=game_pid;store.save();waiting_boot=true;launch_started=Time.get_ticks_msec()
	busy=false;status.text="Abrindo World of Copycraft…";details.text="Preparando a versão "+version;bar.indeterminate=true;update_controls()

func recover_launch(version: String) -> void:
	if version!=str(store.state.active) and not fallback_used and store.valid_version(str(store.state.active)):
		fallback_used=true;status.text="Restaurando a versão anterior…";start_game(str(store.state.active))
	else:fail("O jogo fechou antes de concluir a inicialização. A instalação anterior foi preservada.")

func restore_previous() -> void:
	if not busy and game_pid<0 and store.rollback():start_game(str(store.state.active))

func _process(_delta: float) -> void:
	if game_pid<=0:return
	if waiting_boot and store.confirmed():
		if not store.accept_launch():details.text="O jogo abriu, mas o registro de atualização será tentado novamente na próxima abertura."
		waiting_boot=false;background_window();store.cleanup_versions()
	if not process_running(game_pid):
		game_pid=-1;store.state.running_pid=-1
		if waiting_boot:
			var failed=str(store.state.get("pending",{}).get("version",store.state.active));store.reject_launch();waiting_boot=false;restore_window();recover_launch(failed)
		else:store.save();exit_launcher()
	elif waiting_boot and Time.get_ticks_msec()-launch_started>90000:details.text="O primeiro carregamento pode demorar. Aguardando o jogo; nenhuma versão foi removida."
