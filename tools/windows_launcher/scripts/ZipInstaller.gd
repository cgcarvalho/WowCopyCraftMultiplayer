extends RefCounted
const Contract=preload("res://scripts/Contract.gd")
const Store=preload("res://scripts/InstallStore.gd")

static func plan(path: String,manifest: Dictionary) -> Dictionary:
	var archive=FileAccess.open(path,FileAccess.READ)
	if archive==null or archive.get_length()!=int(manifest.package.bytes):return {"error":"O download está incompleto."}
	var length=archive.get_length();var tail_size=mini(length,65557)
	archive.seek(length-tail_size);var tail=archive.get_buffer(tail_size);var end=-1
	for index in range(tail.size()-22,-1,-1):
		if tail.decode_u32(index)==0x06054b50 and index+22+tail.decode_u16(index+20)==tail.size():end=index;break
	if end<0 or tail.decode_u16(end+4)!=0 or tail.decode_u16(end+6)!=0 or tail.decode_u16(end+8)!=tail.decode_u16(end+10):return {"error":"Formato ZIP não suportado."}
	var count=tail.decode_u16(end+10);var size=tail.decode_u32(end+12);var offset=tail.decode_u32(end+16)
	if count<1 or count>Contract.MAX_FILES*4 or size>2097152 or offset+size!=length-tail_size+end:return {"error":"Índice ZIP inválido."}
	archive.seek(offset);var data=archive.get_buffer(size);var cursor=0;var files={};var seen={};var total=0
	for index in count:
		if cursor+46>data.size() or data.decode_u32(cursor)!=0x02014b50:return {"error":"Índice ZIP corrompido."}
		var flags=data.decode_u16(cursor+8);var method=data.decode_u16(cursor+10);var compressed=data.decode_u32(cursor+20);var unpacked=data.decode_u32(cursor+24)
		var name_size=data.decode_u16(cursor+28);var extra=data.decode_u16(cursor+30);var comment=data.decode_u16(cursor+32)
		var attributes=data.decode_u32(cursor+38);var local=data.decode_u32(cursor+42)
		if name_size==0 or cursor+46+name_size+extra+comment>data.size() or extra!=0 or flags&~0x0808 or method not in [0,8] or compressed==0xffffffff or unpacked==0xffffffff or data.decode_u16(cursor+34)!=0:return {"error":"Recurso ZIP não suportado."}
		var raw=data.slice(cursor+46,cursor+46+name_size);var name=raw.get_string_from_ascii()
		if raw!=name.to_ascii_buffer() or not Contract.safe_path(name) or seen.has(name.to_lower()):return {"error":"Caminho inseguro no pacote."}
		seen[name.to_lower()]=true
		var kind=(attributes>>16)&0xf000
		if kind not in [0,0x8000,0x4000] or attributes&0x400:return {"error":"Atalhos e links não são permitidos no pacote."}
		if local+30>offset:return {"error":"Posição ZIP inválida."}
		archive.seek(local);var header=archive.get_buffer(30)
		if header.size()!=30 or header.decode_u32(0)!=0x04034b50 or header.decode_u16(6)!=flags or header.decode_u16(8)!=method or header.decode_u16(26)!=name_size or header.decode_u16(28)!=0:return {"error":"Cabeçalhos ZIP incompatíveis."}
		if archive.get_buffer(name_size)!=raw or local+30+name_size+compressed>offset:return {"error":"Conteúdo ZIP inválido."}
		if not name.ends_with("/"):
			files[name]=unpacked;total+=unpacked
		cursor+=46+name_size+extra+comment
	archive.close()
	if cursor!=data.size() or total!=int(manifest.package.unpacked_bytes) or files.size()!=manifest.package.files.size():return {"error":"O conteúdo não corresponde à publicação."}
	for file in manifest.package.files:
		if files.get(file.path,-1)!=int(file.bytes):return {"error":"Arquivo ausente ou tamanho incorreto no pacote."}
	return {"files":files}

static func install(root: String,archive: String,manifest: Dictionary) -> Dictionary:
	var store=Store.new();var error=store.configure(root)
	if not error.is_empty():return {"error":error}
	if not store.safe_file(archive):return {"error":"Pasta de download inválida."}
	if FileAccess.get_sha256(archive)!=manifest.package.sha256:return {"error":"O download não passou na verificação. Tente novamente.","discard":true}
	var checked=plan(archive,manifest)
	if checked.has("error"):return checked
	var destination=store.version_dir(manifest.version)
	if DirAccess.dir_exists_absolute(destination):
		if verify_files(destination,manifest).is_empty():return {"version":manifest.version}
		return {"error":"Esta versão já existe com arquivos diferentes. A versão atual foi preservada."}
	var stage=root.path_join("versions/.incoming-"+manifest.version+"-"+Crypto.new().generate_random_bytes(8).hex_encode())
	if not store.safe_file(stage) or DirAccess.make_dir_absolute(stage)!=OK:return {"error":"Não foi possível preparar a pasta da atualização."}
	var tar=OS.get_environment("SystemRoot").path_join("System32/tar.exe")
	if OS.get_name()!="Windows" or not FileAccess.file_exists(tar):store.remove_owned(stage);return {"error":"O atualizador requer Windows 10 ou 11 com o extrator do sistema."}
	var output=[];var code=OS.execute(tar,["-xf",archive,"-C",stage],output,true,false)
	if code!=0:store.remove_owned(stage);return {"error":"Não foi possível extrair a atualização. Verifique o espaço disponível."}
	error=verify_files(stage,manifest)
	if not error.is_empty():store.remove_owned(stage);return {"error":error}
	if not Store.write_json(stage.path_join("installed-manifest.json"),manifest):store.remove_owned(stage);return {"error":"Não foi possível registrar a atualização."}
	if DirAccess.rename_absolute(stage,destination)!=OK:store.remove_owned(stage);return {"error":"Não foi possível concluir a atualização."}
	return {"version":manifest.version}

static func verify_files(folder: String,manifest: Dictionary) -> String:
	var expected={}
	for file in manifest.package.files:
		var path=folder.path_join(file.path);expected[file.path]=true
		if not FileAccess.file_exists(path):return "Arquivo ausente na atualização."
		var handle=FileAccess.open(path,FileAccess.READ)
		if handle==null:return "Não foi possível ler um arquivo da atualização."
		var size=handle.get_length();handle.close()
		if size!=int(file.bytes) or FileAccess.get_sha256(path)!=file.sha256:return "Um arquivo da atualização não passou na verificação."
	var release=Store.read_json(folder.path_join("release.json"),8192)
	if release.get("app_id")!=Contract.APP_ID or release.get("version")!=manifest.version or release.get("update_protocol")!=1:return "A versão do jogo não corresponde à publicação."
	return "" if exact_files(folder,folder,expected) else "O pacote contém arquivos inesperados ou links."

static func exact_files(path: String,base: String,expected: Dictionary) -> bool:
	var directory=DirAccess.open(path)
	if directory==null:return false
	directory.include_hidden=true
	for file in directory.get_files():
		if directory.is_link(file):return false
		var relative=path.path_join(file).substr(base.length()+1)
		if relative!="installed-manifest.json" and not expected.has(relative):return false
	for child in directory.get_directories():
		if directory.is_link(child) or not exact_files(path.path_join(child),base,expected):return false
	return true
