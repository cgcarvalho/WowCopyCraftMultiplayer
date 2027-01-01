extends RefCounted
const Contract=preload("res://scripts/Contract.gd")
var root=""
var state: Dictionary={}

static func read_json(path: String,limit: int = 524288) -> Dictionary:
	if not FileAccess.file_exists(path):return {}
	var file=FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>limit:return {}
	var parser=JSON.new();var result=parser.parse(file.get_as_text());file.close()
	if result!=OK:return {}
	var data=parser.data
	return data if data is Dictionary else {}

static func inside(path: String,parent: String) -> bool:
	return path.simplify_path().replace("\\","/").to_lower().begins_with(parent.simplify_path().replace("\\","/").trim_suffix("/").to_lower()+"/")

static func write_json(path: String,data: Dictionary) -> bool:
	var directory=DirAccess.open(path.get_base_dir())
	if directory==null or directory.is_link(path.get_file()):return false
	var temporary=path+".tmp-"+Crypto.new().generate_random_bytes(8).hex_encode()
	var file=FileAccess.open(temporary,FileAccess.WRITE)
	if file==null:return false
	file.store_string(JSON.stringify(data));file.flush();var error=file.get_error();file.close()
	if error!=OK:DirAccess.remove_absolute(temporary);return false
	var renamed=DirAccess.rename_absolute(temporary,path)==OK
	if not renamed:DirAccess.remove_absolute(temporary)
	return renamed

func configure(path: String) -> String:
	root=ProjectSettings.globalize_path(path).simplify_path().replace("\\","/").trim_suffix("/")
	var marker=read_json(root.path_join("launcher.json"),8192)
	if marker.get("app_id")!=Contract.APP_ID or marker.get("schema")!=1:return "Extraia o pacote completo do jogo antes de abrir o iniciador."
	var directory=DirAccess.open(root)
	if directory==null:return "Não foi possível abrir a pasta do jogo."
	for area in ["versions",".update"]:
		if directory.is_link(area):return "A pasta de atualização não pode ser um atalho de diretório."
		if DirAccess.make_dir_recursive_absolute(root.path_join(area))!=OK:return "A pasta do jogo está sem permissão de gravação."
	state=read_json(root.path_join("current.json"))
	if not valid_state(state):state=read_json(root.path_join("current.json.bak"))
	if not valid_state(state):
		state={"schema":1,"app_id":Contract.APP_ID,"active":str(marker.get("bootstrap_version","")),"previous":"","pending":{},"rejected":""}
	if not valid_state(state):return "Não há uma instalação válida do jogo nesta pasta."
	return ""

func valid_state(value: Dictionary) -> bool:
	return value.get("schema")==1 and value.get("app_id")==Contract.APP_ID and value.get("active") is String and not Contract.version_parts(value.active).is_empty() and (str(value.get("previous","")).is_empty() or not Contract.version_parts(str(value.previous)).is_empty()) and value.get("pending",{}) is Dictionary

func safe_file(path: String) -> bool:
	if not inside(path,root):return false
	var relative=path.simplify_path().replace("\\","/").substr(root.length()+1);var current=root
	for part in relative.split("/"):
		var directory=DirAccess.open(current)
		if directory!=null and directory.is_link(part):return false
		current=current.path_join(part)
	return true

func version_dir(version: String) -> String:
	return root.path_join("versions").path_join(version) if not Contract.version_parts(version).is_empty() else ""

func valid_version(version: String) -> bool:
	var folder=version_dir(version)
	if folder.is_empty() or not safe_file(folder) or not safe_file(folder.path_join("release.json")):return false
	var release=read_json(folder.path_join("release.json"),8192)
	return release.get("app_id")==Contract.APP_ID and release.get("version")==version and release.get("update_protocol")==1 and safe_file(folder.path_join(Contract.ENTRY)) and safe_file(folder.path_join(Contract.DATA)) and FileAccess.file_exists(folder.path_join(Contract.ENTRY)) and FileAccess.file_exists(folder.path_join(Contract.DATA))

func save() -> bool:
	var path=root.path_join("current.json")
	if FileAccess.file_exists(path) and valid_state(read_json(path)):
		if not safe_file(path+".bak") or DirAccess.copy_absolute(path,path+".bak")!=OK:return false
	return write_json(path,state)

func begin_launch(version: String,pid: int,token: String) -> bool:
	if not valid_version(version):return false
	state.pending={"version":version,"previous":state.active,"pid":pid,"token":token}
	return save()

func confirmed() -> bool:
	var pending: Dictionary=state.get("pending",{})
	var proof=read_json(root.path_join(".update/boot-confirmation.json"),8192)
	return not pending.is_empty() and proof.get("app_id")==Contract.APP_ID and proof.get("token")==pending.get("token") and proof.get("version")==pending.get("version")

func accept_launch() -> bool:
	if not confirmed():return false
	var pending: Dictionary=state.pending
	if state.active!=pending.version:state.previous=state.active;state.active=pending.version
	state.pending={};state.rejected=""
	return save()

func reject_launch() -> bool:
	var pending: Dictionary=state.get("pending",{})
	if not pending.is_empty() and pending.get("version")!=state.active:state.rejected=str(pending.get("version",""))
	state.pending={}
	return save()

func recover_pending() -> void:
	# A previous launcher was interrupted. Never promote an unconfirmed build.
	if not state.get("pending",{}).is_empty():
		if confirmed():accept_launch()
		else:reject_launch()

func rollback() -> bool:
	var previous=str(state.get("previous",""))
	if not valid_version(previous):return false
	var current=str(state.active);state.active=previous;state.previous=current;state.rejected=current;state.pending={}
	return save()

func remove_owned(path: String) -> bool:
	if not (inside(path,root.path_join("versions")) or inside(path,root.path_join(".update"))) or not safe_file(path):return false
	if not DirAccess.dir_exists_absolute(path):return not FileAccess.file_exists(path) or DirAccess.remove_absolute(path)==OK
	var directory=DirAccess.open(path)
	if directory==null:return false
	directory.include_hidden=true
	for file in directory.get_files():
		if directory.is_link(file) or not remove_owned(path.path_join(file)):return false
	for child in directory.get_directories():
		if directory.is_link(child) or not remove_owned(path.path_join(child)):return false
	return DirAccess.remove_absolute(path)==OK

func cleanup_versions() -> void:
	var directory=DirAccess.open(root.path_join("versions"))
	if directory==null:return
	for version in directory.get_directories():
		if Contract.version_parts(version).is_empty() or version in [state.active,str(state.get("previous",""))]:continue
		var folder=version_dir(version)
		# Windows locks a running executable. Leave that installation untouched.
		var executable=FileAccess.open(folder.path_join(Contract.ENTRY),FileAccess.READ_WRITE)
		if executable==null:continue
		executable.close()
		var installed=read_json(folder.path_join("installed-manifest.json"))
		if installed.get("app_id")!=Contract.APP_ID or installed.get("version")!=version:continue
		# Never remove a folder in which a player has placed extra files.
		var allowed={"installed-manifest.json":true}
		for file in installed.get("package",{}).get("files",[]):allowed[str(file.path)]=true
		if only_owned_files(folder,folder,allowed):remove_owned(folder)

func only_owned_files(path: String,base: String,allowed: Dictionary) -> bool:
	if not safe_file(path):return false
	var directory=DirAccess.open(path)
	if directory==null:return false
	directory.include_hidden=true
	for file in directory.get_files():
		var child=path.path_join(file)
		if directory.is_link(file) or not allowed.has(child.substr(base.length()+1)):return false
	for child in directory.get_directories():
		if directory.is_link(child) or not only_owned_files(path.path_join(child),base,allowed):return false
	return true
