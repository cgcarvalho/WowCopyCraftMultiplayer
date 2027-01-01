extends "res://scripts/Launcher.gd"
## Only the OS process is simulated. HTTP, signatures, extraction and state are real.
var folder=""
var endpoint=""
var test_key: CryptoKey
var launches: Array[String]=[]
var alive=false
var exited=false

func installation_root() -> String:return folder
func manifest_endpoint() -> String:return endpoint
func release_key() -> CryptoKey:return test_key
func package_endpoint(_manifest: Dictionary) -> String:return endpoint.get_base_dir()+"/package"
func spawn_game(path: String,_args: PackedStringArray) -> int:
	launches.append(path.get_base_dir().get_file());alive=true;return 12345
func process_running(_pid: int) -> bool:return alive
func exit_launcher() -> void:exited=true
