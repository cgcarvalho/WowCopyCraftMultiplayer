extends RefCounted
## Plain data only. Invalid or future saves never replace a valid local build.
const VERSION = 1
const PATH = "user://build_library_3d.json"
var path = PATH
var slots: Dictionary = {}
var recovered = false
var read_only = false

func load_library() -> void:
	slots.clear()
	recovered = false
	read_only = false
	for candidate in [path,path+".bak"]:
		if not FileAccess.file_exists(candidate): continue
		var parser = JSON.new()
		if parser.parse(FileAccess.get_file_as_string(candidate)) != OK: continue
		var data = parser.data
		if data is Dictionary and int(data.get("version",0))>VERSION: read_only = true; return
		if not data is Dictionary or int(data.get("version",0)) != VERSION or not data.get("slots") is Dictionary: continue
		for hero in data.slots:
			if not HeroCatalog3D.is_playable(hero) or not data.slots[hero] is Array: continue
			var valid: Array = []
			for entry in data.slots[hero].slice(0,3):
				if not entry is Dictionary or not entry.get("build") is Dictionary: continue
				var build: Dictionary = entry.build.duplicate(true)
				if build.get("choices") is Array:
					for index in build.choices.size():
						var value = build.choices[index]
						build.choices[index] = int(value) if (value is int or value is float) and (float(value)==0.0 or float(value)==1.0) else -1
				if TalentTree3D.valid(hero,build) and not build.is_empty():
					valid.append({"name":str(entry.get("name","Build")).strip_edges().left(30),"build":build})
			slots[hero] = valid
		recovered = candidate != path
		return

func save_build(hero: String, title: String, build: Dictionary, index: int = -1) -> Error:
	if read_only: return ERR_UNAVAILABLE
	if not HeroCatalog3D.is_playable(hero): return ERR_INVALID_PARAMETER
	if not TalentTree3D.valid(hero,build) or build.is_empty(): return ERR_INVALID_DATA
	var previous = slots.duplicate(true)
	var entries: Array = slots.get(hero,[]).duplicate(true)
	if index < -1 or index>2 or index>entries.size(): return ERR_INVALID_PARAMETER
	var entry = {"name":title.strip_edges().left(30),"build":build.duplicate(true)}
	if entry.name.is_empty(): entry.name = TalentTree3D.title(build)
	if index >= 0 and index < entries.size(): entries[index] = entry
	elif entries.size() < 3: entries.append(entry)
	else: return ERR_OUT_OF_MEMORY
	slots[hero] = entries
	var error = write_atomic()
	if error != OK: slots = previous
	return error

func write_atomic() -> Error:
	var file = FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file == null: return FileAccess.get_open_error()
	var written = file.store_string(JSON.stringify({"version":VERSION,"slots":slots},"\t"))
	file.close()
	if not written: return ERR_FILE_CANT_WRITE
	if FileAccess.file_exists(path):
		var backup = DirAccess.rename_absolute(path,path+".bak")
		if backup != OK: return backup
	return DirAccess.rename_absolute(path+".tmp",path)
