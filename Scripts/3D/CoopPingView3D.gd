extends Node3D
var arena
var markers: Dictionary = {}

func _process(_delta: float) -> void:
	var present: Array = []
	if arena.phase == "active":
		for ping in arena.director.support.pings:
			present.append(ping.owner)
			if not markers.has(ping.owner):
				var root = Node3D.new(); add_child(root)
				root.add_child(Tiagolas3D.torus(.55,Color("ffe39b")))
				var label = Label3D.new(); label.text = "AQUI"; label.font_size = 40; label.pixel_size = .007; label.billboard = BaseMaterial3D.BILLBOARD_ENABLED; label.position.y = .65; root.add_child(label)
				markers[ping.owner] = root
			markers[ping.owner].position = ping.point
			markers[ping.owner].scale = Vector3.ONE*(.9+.1*sin(Time.get_ticks_msec()*.006))
	for id in markers.keys():
		if not present.has(id): markers[id].queue_free(); markers.erase(id)
