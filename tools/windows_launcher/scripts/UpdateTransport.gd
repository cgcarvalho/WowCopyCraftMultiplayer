extends Node
const Contract=preload("res://scripts/Contract.gd")
signal progress(received: int,total: int)
var cancelled=false
var allow_local_test=false

func permitted(url: String) -> bool:
	return Contract.trusted_url(url) or (allow_local_test and url.begins_with("http://127.0.0.1:"))

func fetch(url: String,limit: int,destination: String = "",offset: int = 0,total: int = 0) -> Dictionary:
	for redirect in 6:
		if cancelled:return {"error":"Operação cancelada.","cancelled":true}
		if not permitted(url):return {"error":"Endereço de atualização não autorizado."}
		var request=HTTPRequest.new();add_child(request);request.use_threads=true;request.max_redirects=0;request.accept_gzip=false
		request.body_size_limit=limit;request.download_file=destination;request.download_chunk_size=262144
		request.timeout=10 if destination.is_empty() else 1800
		var response={"done":false}
		request.request_completed.connect(func(result,code,headers,body):response.merge({"done":true,"result":result,"code":code,"headers":headers,"body":body},true))
		var headers=PackedStringArray(["User-Agent: WorldOfCopycraft-Updater/1.0","Accept-Encoding: identity"])
		if offset>0:headers.append("Range: bytes=%d-" % offset)
		if request.request(url,headers)!=OK:request.queue_free();return {"error":"Não foi possível iniciar a conexão."}
		var previous=-1;var last_change=Time.get_ticks_msec()
		while not response.done:
			var received=request.get_downloaded_bytes()
			if received!=previous:previous=received;last_change=Time.get_ticks_msec()
			if total>0:progress.emit(mini(total,offset+received),total)
			if cancelled or (not destination.is_empty() and Time.get_ticks_msec()-last_change>45000):
				request.cancel_request();response.merge({"done":true,"result":-1,"code":0,"headers":[],"body":PackedByteArray()},true)
			await get_tree().process_frame
		request.queue_free()
		if cancelled:return {"error":"Operação cancelada.","cancelled":true}
		if int(response.code) in [301,302,303,307,308]:
			var location=header(response.headers,"location")
			if location.begins_with("/"):
				var end=url.find("/",8);location=(url.substr(0,end) if end>=0 else url)+location
			url=location;continue
		response.erase("done")
		return response
	return {"error":"A atualização redirecionou muitas vezes."}

static func header(headers,name: String) -> String:
	for line in headers:
		var colon=line.find(":")
		if colon>0 and line.substr(0,colon).strip_edges().to_lower()==name:return line.substr(colon+1).strip_edges()
	return ""

func download(url: String,part: String,size: int) -> Dictionary:
	var offset=0
	if FileAccess.file_exists(part):
		var file=FileAccess.open(part,FileAccess.READ)
		if file==null:return {"error":"Não foi possível abrir o download salvo."}
		offset=file.get_length();file.close()
	if offset>size:DirAccess.remove_absolute(part);offset=0
	if offset==size:return {"complete":true}
	var segment=part+".segment"
	var result=await fetch(url,size,segment,offset,size)
	if result.get("cancelled",false):return result
	var code=int(result.get("code",0))
	if FileAccess.file_exists(segment) and code in [200,206]:
		var source=FileAccess.open(segment,FileAccess.READ)
		if source==null:return {"error":"Não foi possível ler o download."}
		var received=source.get_length()
		if code==206:
			var pattern=RegEx.new();pattern.compile("^bytes ([0-9]+)-([0-9]+)/([0-9]+)$")
			var range_=pattern.search(header(result.get("headers",[]),"content-range"))
			if range_==null or int(range_.get_string(1))!=offset or int(range_.get_string(3))!=size or int(range_.get_string(2))<offset or int(range_.get_string(2))>=size or received>int(range_.get_string(2))-offset+1:
				source.close();DirAccess.remove_absolute(segment);return {"error":"O servidor não confirmou a continuação do download."}
		else:offset=0
		if received>size-offset:source.close();DirAccess.remove_absolute(segment);return {"error":"O pacote excedeu o tamanho publicado."}
		var target=FileAccess.open(part,FileAccess.READ_WRITE if offset>0 else FileAccess.WRITE)
		if target==null:source.close();return {"error":"Não foi possível salvar a atualização."}
		target.seek(offset)
		while source.get_position()<received:
			target.store_buffer(source.get_buffer(524288))
			await get_tree().process_frame
		target.flush();var error=target.get_error();target.close();source.close();DirAccess.remove_absolute(segment)
		if error!=OK:return {"error":"Não foi possível salvar a atualização. Verifique o espaço disponível."}
		if offset+received==size:return {"complete":true}
	return {"error":"Download interrompido. O progresso salvo será retomado na próxima tentativa."}
