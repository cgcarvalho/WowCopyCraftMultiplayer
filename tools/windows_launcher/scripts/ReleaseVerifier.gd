extends RefCounted
const Contract=preload("res://scripts/Contract.gd")

static func verify(bytes: PackedByteArray,public_key: CryptoKey) -> Dictionary:
	if bytes.is_empty() or bytes.size()>Contract.MAX_MANIFEST or public_key==null:return {"error":"Publicação indisponível ou inválida."}
	var parser=JSON.new()
	if parser.parse(bytes.get_string_from_utf8())!=OK:return {"error":"Formato de publicação inválido."}
	var envelope=parser.data
	if not envelope is Dictionary or envelope.get("schema")!=1 or not envelope.get("payload") is String or not envelope.get("signature") is String:return {"error":"Formato de publicação inválido."}
	if not valid_base64(envelope.payload) or not valid_base64(envelope.signature):return {"error":"Codificação da publicação inválida."}
	var payload=Marshalls.base64_to_raw(envelope.payload);var signature=Marshalls.base64_to_raw(envelope.signature)
	if payload.is_empty() or signature.is_empty():return {"error":"Assinatura da publicação ausente."}
	var hash=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(payload)
	if not Crypto.new().verify(HashingContext.HASH_SHA256,hash.finish(),signature,public_key):return {"error":"Não foi possível confirmar a origem desta atualização."}
	if parser.parse(payload.get_string_from_utf8())!=OK:return {"error":"Conteúdo da publicação inválido."}
	var manifest=parser.data
	var error=Contract.validate(manifest)
	return {"manifest":manifest,"envelope":envelope} if error.is_empty() else {"error":error}

static func valid_base64(value: String) -> bool:
	if value.is_empty() or value.length()%4!=0:return false
	var pattern=RegEx.new();pattern.compile("^[A-Za-z0-9+/]*={0,2}$")
	var found=pattern.search(value)
	return found!=null and found.get_string().length()==value.length()

static func load_public() -> CryptoKey:
	var key=CryptoKey.new()
	return key if key.load("res://update-public.pem",true)==OK else null
