extends SceneTree
const Contract=preload("res://scripts/Contract.gd")
const Store=preload("res://scripts/InstallStore.gd")
const Verifier=preload("res://scripts/ReleaseVerifier.gd")
const Installer=preload("res://scripts/ZipInstaller.gd")
const Transport=preload("res://scripts/UpdateTransport.gd")
var failures=0
var checks=0
var fixture=""
var server=""

func _initialize() -> void: run.call_deferred()

func check(value: bool,message: String) -> void:
	checks+=1
	if not value:failures+=1;printerr("FAIL: "+message)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fixtures="):fixture=arg.trim_prefix("--fixtures=")
		if arg.begins_with("--server="):server=arg.trim_prefix("--server=")
	check(not fixture.is_empty() and not server.is_empty(),"fixture arguments")
	var manifest=Store.read_json(fixture.path_join("manifest.json"))
	check(Contract.validate(manifest).is_empty(),"Python/Godot manifest agreement")
	check(Contract.newer("1.10.0","1.9.9"),"numeric version ordering")
	check(not Contract.newer("1.0.0","1.0.0"),"same version does not update")
	for value in ["v1.0.0","1.01.0","1.0.0-beta","../1.0.0","1.0.0\n"]:check(Contract.version_parts(value).is_empty(),"reject invalid version")
	for value in ["../escape","a/../b","C:/file","a\\b","CON.txt","a//b","a.","NUL","file:stream"]:check(not Contract.safe_path(value),"reject path "+value)
	for value in ["Licencas/Godot-LICENSE.txt",Contract.ENTRY,"addons/effekseer/lib.dll"]:check(Contract.safe_path(value),"valid path "+value)
	for value in ["http://github.com/x","https://github.com.evil.test/x","https://github.com@evil.test/x","https://evil.test/https://github.com"]:check(not Contract.trusted_url(value),"untrusted URL")
	check(Contract.trusted_url(Contract.asset_url(manifest)),"fixed GitHub package URL")
	var key=Crypto.new().generate_rsa(2048);var payload=JSON.stringify(manifest).to_utf8_buffer();var context=HashingContext.new();context.start(HashingContext.HASH_SHA256);context.update(payload)
	var signature=Crypto.new().sign(HashingContext.HASH_SHA256,context.finish(),key)
	var envelope={"schema":1,"payload":Marshalls.raw_to_base64(payload),"signature":Marshalls.raw_to_base64(signature)}
	Store.write_json(fixture.path_join("served-manifest.json"),envelope)
	check(not Verifier.verify(JSON.stringify(envelope).to_utf8_buffer(),key).has("error"),"signed manifest accepted")
	envelope.payload=Marshalls.raw_to_base64((JSON.stringify(manifest)+" ").to_utf8_buffer())
	check(Verifier.verify(JSON.stringify(envelope).to_utf8_buffer(),key).has("error"),"modified payload rejected")
	envelope.signature="%%%=";check(Verifier.verify(JSON.stringify(envelope).to_utf8_buffer(),key).has("error"),"invalid base64 rejected without decoder errors")
	check(Verifier.verify("invalid json".to_utf8_buffer(),key).has("error"),"malformed JSON rejected without parse errors")
	check(Verifier.load_public()!=null,"production public key loads")
	var invalid=manifest.duplicate(true);invalid.package.files[0].path="../outside"
	check(not Contract.validate(invalid).is_empty(),"unsafe signed file rejected")
	invalid=manifest.duplicate(true);invalid.package.files.append(invalid.package.files[0]);check(not Contract.validate(invalid).is_empty(),"duplicate files rejected")
	check(not Installer.plan(fixture.path_join("good.zip"),manifest).has("error"),"native ZIP preflight")
	for name in ["traversal.zip","link.zip"]:
		invalid=manifest.duplicate(true);var file=FileAccess.open(fixture.path_join(name),FileAccess.READ);invalid.package.bytes=file.get_length();file.close()
		check(Installer.plan(fixture.path_join(name),invalid).has("error"),"reject "+name)
	var store=Store.new();check(store.configure(fixture.path_join("install")).is_empty(),"configure installation")
	check(store.valid_version("1.0.0"),"bootstrap valid")
	check(Store.write_json(store.root.path_join("atomic.json"),{"count":1}),"initial atomic write")
	check(Store.write_json(store.root.path_join("atomic.json"),{"count":2}),"atomic replacement on Windows")
	check(Store.read_json(store.root.path_join("atomic.json")).get("count")==2,"replacement readable")
	check(not store.remove_owned(store.root),"refuse deleting installation root")
	check(not store.safe_file(store.root.path_join("../outside")),"refuse path escape")
	if OS.get_name()=="Windows":
		var result=Installer.install(store.root,store.root.path_join(".update/package.zip"),manifest)
		check(not result.has("error"),"native tar installation: "+str(result))
		check(Installer.verify_files(store.version_dir("1.0.1"),manifest).is_empty(),"per-file hashes verified")
		check(store.state.active=="1.0.0","install never promotes before startup")
		check(not Installer.install(store.root,store.root.path_join(".update/package.zip"),manifest).has("error"),"existing matching install reused")
		invalid=manifest.duplicate(true);invalid.package.sha256="0".repeat(64)
		check(Installer.install(store.root,store.root.path_join(".update/package.zip"),invalid).has("error"),"bad download hash rejected")
		invalid=manifest.duplicate(true);invalid.version="1.0.2"
		check(Installer.install(store.root,store.root.path_join(".update/package.zip"),invalid).has("error"),"mismatched extracted release rejected")
		check(not DirAccess.dir_exists_absolute(store.version_dir("1.0.2")) and store.valid_version("1.0.0"),"failed install leaves previous version intact")
		check(DirAccess.get_directories_at(store.root.path_join("versions")).size()==2,"failed extraction staging folder removed")
		check(store.begin_launch("1.0.1",-1,"a".repeat(32)),"register trial launch")
		store.recover_pending();check(store.state.active=="1.0.0" and store.state.rejected=="1.0.1","unconfirmed crash keeps old build")
		check(store.begin_launch("1.0.1",-1,"b".repeat(32)),"retry trial")
		Store.write_json(store.root.path_join(".update/boot-confirmation.json"),{"app_id":Contract.APP_ID,"version":"1.0.1","token":"c".repeat(32)})
		check(not store.confirmed(),"wrong nonce cannot promote")
		Store.write_json(store.root.path_join(".update/boot-confirmation.json"),{"app_id":Contract.APP_ID,"version":"1.0.1","token":"b".repeat(32)})
		check(store.accept_launch(),"confirm startup")
		check(store.state.active=="1.0.1" and store.state.previous=="1.0.0","promotion preserves previous")
		check(store.rollback() and store.state.active=="1.0.0" and store.state.rejected=="1.0.1","manual rollback")
		var reopened=Store.new();check(reopened.configure(store.root).is_empty() and reopened.state.active=="1.0.0","pointer persists across restart")
		var state_file=FileAccess.open(store.root.path_join("current.json"),FileAccess.WRITE);state_file.store_string("interrupted write");state_file.close()
		var recovered=Store.new();check(recovered.configure(store.root).is_empty() and recovered.valid_state(recovered.state),"corrupt pointer recovers backup")
		check(store.save(),"restore pointer after recovery test")
	else:print("SKIP: native tar installation is Windows-only")
	var transport=Transport.new();root.add_child(transport)
	check(not transport.permitted(server+"/package"),"production transport blocks HTTP")
	transport.allow_local_test=true
	var response=await transport.fetch(server+"/manifest",1000)
	check(response.get("code")==200 and response.get("result")==HTTPRequest.RESULT_SUCCESS,"HTTP manifest fetch")
	response=await transport.fetch(server+"/missing",1000);check(response.get("code")==404,"missing release handled")
	response=await transport.fetch(server+"/external",1000);check(response.has("error"),"redirect outside allowlist blocked")
	response=await transport.fetch(server+"/manifest",2);check(response.get("result")!=HTTPRequest.RESULT_SUCCESS,"manifest size limit")
	var part=store.root.path_join(".update/http.zip.part");var bytes=FileAccess.get_file_as_bytes(fixture.path_join("good.zip"))
	for endpoint in ["/package","/ignore-range","/redirect"]:
		var handle=FileAccess.open(part,FileAccess.WRITE);handle.store_buffer(bytes.slice(0,100));handle.close()
		response=await transport.download(server+endpoint,part,bytes.size())
		check(response.get("complete",false) and FileAccess.get_file_as_bytes(part)==bytes,"resume download "+endpoint)
	var handle=FileAccess.open(part,FileAccess.WRITE);handle.store_buffer(bytes.slice(0,100));handle.close()
	response=await transport.download(server+"/bad-range",part,bytes.size())
	check(response.has("error") and FileAccess.get_file_as_bytes(part)==bytes.slice(0,100),"bad Content-Range preserves saved prefix")
	transport.cancelled=true;response=await transport.fetch(server+"/manifest",1000);check(response.get("cancelled",false),"cancel without starting request")
	transport.queue_free();await process_frame
	if OS.get_name()=="Windows":await flow_checks(key)
	var screen=preload("res://scripts/Launcher.gd").new();screen.auto_start=false;root.add_child(screen)
	await process_frame
	check(screen.status.text=="Verificando atualizações…","launcher UI initializes")
	check(screen.play.disabled and screen.retry.disabled,"incomplete installation cannot launch")
	check(root.get_visible_rect().encloses(screen.close_button.get_global_rect()),"launcher actions fit the window")
	screen.queue_free();await process_frame
	print("UPDATER_CHECKS: %d checks, %d failures" % [checks,failures]);quit(1 if failures else 0)

func flow_checks(key: CryptoKey) -> void:
	for name in ["flow-update","flow-offline","flow-crash"]:
		var flow=preload("res://tests/FlowLauncher.gd").new()
		flow.auto_start=false;flow.folder=fixture.path_join(name);flow.endpoint=server+("/missing" if name=="flow-offline" else "/signed-manifest");flow.test_key=key
		root.add_child(flow);flow.set_process(false);flow.transport.allow_local_test=true
		await flow.begin()
		check(flow.launches==["1.0.0"] if name=="flow-offline" else flow.launches==["1.0.1"],"automatic launch decision "+name)
		if name=="flow-crash":
			flow.alive=false;flow._process(0)
			check(flow.launches==["1.0.1","1.0.0"] and flow.store.state.rejected=="1.0.1","startup failure automatically reopens previous game")
		check(flow.store.state.active=="1.0.0","current build preserved until proof "+name)
		var pending: Dictionary=flow.store.state.pending
		Store.write_json(flow.folder.path_join(".update/boot-confirmation.json"),{"app_id":Contract.APP_ID,"version":pending.version,"token":pending.token})
		flow._process(0)
		check(not flow.waiting_boot and flow.store.state.pending.is_empty(),"startup confirmed "+name)
		check(flow.store.state.active==("1.0.1" if name=="flow-update" else "1.0.0"),"correct active build "+name)
		flow.alive=false;flow._process(0);check(flow.exited,"launcher closes after game "+name)
		flow.queue_free();await process_frame
