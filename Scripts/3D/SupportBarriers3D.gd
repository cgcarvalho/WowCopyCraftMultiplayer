extends RefCounted
## Owned support shields contribute to the existing auxiliary shield HUD total.
## Refreshing the same caster/skill replaces its remainder; timers stay independent.
var actor
var layers: Dictionary = {}

func _init(owner_actor) -> void:
	actor=owner_actor

func total() -> int:
	var result=0
	for layer in layers.values():result+=int(layer.amount)
	return result

func grant(source_id: int,tag: String,amount: int,duration: float,metadata: Dictionary = {}) -> void:
	if amount<=0 or duration<=0 or not actor.multiplayer.is_server():return
	var key="jarl_ultimate" if tag in ["jarl_oath","jarl_palisade"] else str(source_id)+":"+tag
	if key=="jarl_ultimate" and layers.has(key) and int(layers[key].amount)>amount:return
	if layers.has(key):actor.aux_shield-=int(layers[key].amount)
	layers[key]={"source":source_id,"tag":tag,"amount":amount,"time":duration,"metadata":metadata.duplicate(true)}
	actor.aux_shield+=amount

func tick(delta: float) -> void:
	for key in layers.keys():
		layers[key].time=maxf(0,float(layers[key].time)-delta)
		var source=actor.arena.actors.get(int(layers[key].source))
		if layers[key].time==0 or source==null or not source.alive():
			actor.aux_shield=maxi(0,actor.aux_shield-int(layers[key].amount));layers.erase(key)

func absorb(amount: int) -> void:
	for key in layers.keys():
		if amount<=0:break
		var layer=layers[key]
		var used=mini(amount,int(layer.amount));amount-=used;layer.amount-=used
		var source=actor.arena.actors.get(int(layer.source))
		if used>0 and source!=null and source.alive() and source.kit!=null and source.kit.has_method("on_barrier_absorb"):
			source.kit.on_barrier_absorb(actor,str(layer.tag),used,layer.metadata)
		if layer.amount==0:layers.erase(key)

func clear() -> void:
	actor.aux_shield=maxi(0,actor.aux_shield-total());layers.clear()

func remove_source(source_id: int) -> void:
	for key in layers.keys():
		if int(layers[key].source)==source_id:
			actor.aux_shield=maxi(0,actor.aux_shield-int(layers[key].amount));layers.erase(key)
