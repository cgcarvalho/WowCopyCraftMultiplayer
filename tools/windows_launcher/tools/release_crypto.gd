extends SceneTree

func _initialize() -> void:
	var args={}
	for value in OS.get_cmdline_user_args():
		if value.begins_with("--") and "=" in value:args[value.get_slice("=",0).trim_prefix("--")]=value.substr(value.find("=")+1)
	if args.has("generate-key"):
		if FileAccess.file_exists(args["generate-key"]) or FileAccess.file_exists(args.get("public-out","")):
			printerr("Refusing to replace an existing signing key.");quit(1);return
		var key=Crypto.new().generate_rsa(3072)
		var private_error=key.save(args["generate-key"])
		var public_error=key.save(args["public-out"],true)
		print("UPDATE_SIGNING_KEY_CREATED" if private_error==OK and public_error==OK else "KEY_WRITE_FAILED");quit(0 if private_error==OK and public_error==OK else 1);return
	if not args.has("key") or not args.has("payload") or not args.has("output"):printerr("Expected key, payload and output.");quit(1);return
	var key=CryptoKey.new()
	if key.load(args.key)!=OK or key.is_public_only():printerr("A private signing key is required.");quit(1);return
	var payload=FileAccess.get_file_as_bytes(args.payload);var hash=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(payload)
	var signature=Crypto.new().sign(HashingContext.HASH_SHA256,hash.finish(),key)
	if signature.is_empty():printerr("Signing failed.");quit(1);return
	var public_key=CryptoKey.new()
	if public_key.load("res://update-public.pem",true)!=OK or not Crypto.new().verify(HashingContext.HASH_SHA256,sha256(payload),signature,public_key):
		printerr("The private key does not match the launcher's public key.");quit(1);return
	var file=FileAccess.open(args.output,FileAccess.WRITE)
	if file==null:printerr("Cannot write signed manifest.");quit(1);return
	file.store_string(JSON.stringify({"schema":1,"payload":Marshalls.raw_to_base64(payload),"signature":Marshalls.raw_to_base64(signature)}));file.close()
	print("UPDATE_MANIFEST_SIGNED");quit()

func sha256(bytes: PackedByteArray) -> PackedByteArray:
	var context=HashingContext.new();context.start(HashingContext.HASH_SHA256);context.update(bytes);return context.finish()
