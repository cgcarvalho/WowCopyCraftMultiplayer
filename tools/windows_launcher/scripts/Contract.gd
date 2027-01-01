extends RefCounted

const APP_ID="cgcarvalho.WowCopyCraftMultiplayer"
const VERSION="1.0.0"
const REPOSITORY="https://github.com/cgcarvalho/WowCopyCraftMultiplayer"
const MANIFEST_URL=REPOSITORY+"/releases/latest/download/update-manifest.json"
const ENTRY="WorldOfCopycraftGame.exe"
const DATA="WorldOfCopycraftGame.pck"
const MAX_MANIFEST=524288
const MAX_PACKAGE=2147483647
const MAX_UNPACKED=8589934592
const MAX_FILES=2048

static func version_parts(value: String) -> Array:
	var pattern=RegEx.new();pattern.compile("^(0|[1-9][0-9]{0,8})\\.(0|[1-9][0-9]{0,8})\\.(0|[1-9][0-9]{0,8})$")
	var found=pattern.search(value)
	return [int(found.get_string(1)),int(found.get_string(2)),int(found.get_string(3))] if found!=null and found.get_string().length()==value.length() else []

static func newer(a: String,b: String) -> bool:
	var left=version_parts(a);var right=version_parts(b)
	if left.is_empty() or right.is_empty():return false
	for index in 3:
		if left[index]!=right[index]:return left[index]>right[index]
	return false

static func digest(value) -> bool:
	if not value is String or value.length()!=64:return false
	for character in value:
		if character not in "0123456789abcdef":return false
	return true

static func safe_path(value: String) -> bool:
	if value.is_empty() or value.length()>200 or value.begins_with("/") or "\\" in value:return false
	var clean=value.trim_suffix("/")
	for part in clean.split("/",true):
		if part.is_empty() or part in [".",".."] or part.ends_with(".") or part.ends_with(" "):return false
		for character in part:
			if not character in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._ -()":return false
		var base=part.get_slice(".",0).to_upper()
		if base in ["CON","PRN","AUX","NUL","COM1","COM2","COM3","COM4","COM5","COM6","COM7","COM8","COM9","LPT1","LPT2","LPT3","LPT4","LPT5","LPT6","LPT7","LPT8","LPT9"]:return false
	return true

static func trusted_url(url: String) -> bool:
	if not url.begins_with("https://") or "@" in url or "\\" in url or "#" in url:return false
	var host=url.trim_prefix("https://").get_slice("/",0).to_lower()
	return host in ["github.com","release-assets.githubusercontent.com","objects.githubusercontent.com"]

static func asset_url(manifest: Dictionary) -> String:
	return REPOSITORY+"/releases/download/v"+str(manifest.version)+"/"+str(manifest.package.name)

static func validate(manifest) -> String:
	if not manifest is Dictionary or manifest.get("schema")!=1 or manifest.get("app_id")!=APP_ID or manifest.get("channel")!="stable":return "Publicação incompatível."
	if not manifest.get("version") is String or version_parts(manifest.version).is_empty():return "Versão inválida."
	if not manifest.get("min_launcher") is String or version_parts(manifest.min_launcher).is_empty():return "Versão do iniciador inválida."
	if manifest.get("tag")!="v"+manifest.version:return "Identificação de publicação inválida."
	var package=manifest.get("package")
	if not package is Dictionary or package.get("name")!="WorldOfCopycraft-"+manifest.version+"-Windows-x64.update.zip":return "Pacote de atualização inválido."
	for key in ["bytes","unpacked_bytes"]:
		var value=package.get(key)
		if not (value is int or value is float) or not is_finite(value) or value!=floorf(value) or value<1:return "Tamanho de pacote inválido."
	if package.bytes>MAX_PACKAGE or package.unpacked_bytes>MAX_UNPACKED or not digest(package.get("sha256")):return "Limites do pacote inválidos."
	var files=package.get("files")
	if not files is Array or files.size()<3 or files.size()>MAX_FILES:return "Lista de arquivos inválida."
	var seen={};var total=0
	for file in files:
		if not file is Dictionary or not file.get("path") is String or not safe_path(file.path) or file.path.ends_with("/"):return "Nome de arquivo inválido."
		if file.path.to_lower()=="installed-manifest.json":return "Nome de arquivo reservado."
		if seen.has(file.path.to_lower()) or not digest(file.get("sha256")):return "Arquivo repetido ou incompleto."
		if not (file.get("bytes") is int or file.get("bytes") is float) or file.bytes<0 or file.bytes!=floorf(file.bytes) or file.bytes>MAX_UNPACKED:return "Tamanho de arquivo inválido."
		seen[file.path.to_lower()]=true;total+=int(file.bytes)
	if total!=int(package.unpacked_bytes) or not seen.has(ENTRY.to_lower()) or not seen.has(DATA.to_lower()) or not seen.has("release.json"):return "Publicação incompleta."
	return ""
