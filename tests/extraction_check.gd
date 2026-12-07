extends SceneTree

const ItemCatalog := preload("res://scripts/item_catalog.gd")
const Backpack := preload("res://scripts/backpack.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	ItemCatalog.ensure()
	if not _backpack_grid():
		return
	var packed: PackedScene = load("res://scenes/generated.tscn")
	var world: Node = packed.instantiate()
	root.add_child(world)
	for _i in 10:
		await process_frame
	var level: Node = world.get_node("Megastructure")
	var body: ReferenceBody = world.get_node("Player")
	level.generate(4242)
	world._bind_player()
	world._spawn_loot()
	await process_frame
	var loot_a: int = world.loot_count()
	if loot_a < 12:
		push_error("too few loot %s" % loot_a)
		quit(1)
		return
	var spots_a: Array[Vector3] = []
	for child in world._loot_root.get_children():
		spots_a.append(child.position)
	level.generate(4242)
	world._bind_player()
	world._spawn_loot()
	await process_frame
	if world.loot_count() != loot_a:
		push_error("loot count not stable")
		quit(1)
		return
	var i := 0
	for child in world._loot_root.get_children():
		if child.position.distance_to(spots_a[i]) > 0.05:
			push_error("loot moved on same seed")
			quit(1)
			return
		i += 1
	var pickup: Node3D = world._loot_root.get_child(0)
	var item = pickup.get("item")
	if not body.backpack.auto_add(item):
		push_error("could not pick first item")
		quit(1)
		return
	pickup.queue_free()
	await process_frame
	if body.backpack.item_count() != 1:
		push_error("backpack empty after pick")
		quit(1)
		return
	body.backpack.clear()
	body.backpack.auto_add(ItemCatalog.make("module"))
	body.winch = 100.0
	body.gas = 100.0
	body.reset_fuel_stats()
	_hook(body)
	body._key_jump = false
	for _j in 20:
		body._apply_hook_movement(8000.0 + float(_j) * 50.0)
	var heavy_reel := body.fuel_spent_reel
	body.backpack.clear()
	body.winch = 100.0
	body.reset_fuel_stats()
	_hook(body)
	for _j in 20:
		body._apply_hook_movement(9000.0 + float(_j) * 50.0)
	if heavy_reel <= body.fuel_spent_reel + 1e-6:
		push_error("weight did not increase winch cost heavy=%s light=%s" % [heavy_reel, body.fuel_spent_reel])
		quit(1)
		return
	body.backpack.auto_add(ItemCatalog.make("module"))
	var kept = ItemCatalog.make("board")
	world.storage.append(kept)
	world._fail_raid("test")
	if body.backpack.item_count() != 0:
		push_error("fail did not clear backpack")
		quit(1)
		return
	if world.storage.size() != 1 or world.storage[0].uid != kept.uid:
		push_error("fail cleared settlement storage")
		quit(1)
		return
	if world.raid_state != 0:
		push_error("fail did not return to prep")
		quit(1)
		return
	body.backpack.auto_add(ItemCatalog.make("motor"))
	world.raid_state = 1
	world._extract()
	if world.storage.size() != 2:
		push_error("extract did not store loot %s" % world.storage.size())
		quit(1)
		return
	if body.backpack.item_count() != 0:
		push_error("extract left items in pack")
		quit(1)
		return
	world.raid_state = 1
	world.time_left = 0.0
	world._process(0.02)
	if world.raid_state != 0:
		push_error("timer fail did not trigger")
		quit(1)
		return
	print("EXTRACTION OK loot=", loot_a, " storage=", world.storage.size(), " seed=", level.last_seed)
	quit(0)


func _backpack_grid() -> bool:
	var pack := Backpack.new()
	pack.cols = 5
	pack.rows = 4
	var a = ItemCatalog.make("module")
	if not pack.auto_add(a):
		push_error("module should fit 5x4")
		quit(1)
		return false
	if not pack.try_rotate(a.uid):
		push_error("module rotate failed")
		quit(1)
		return false
	var b = ItemCatalog.make("module")
	var c = ItemCatalog.make("module")
	if not pack.auto_add(b) or not pack.auto_add(c):
		push_error("three modules should fit")
		quit(1)
		return false
	var d = ItemCatalog.make("motor")
	if pack.auto_add(d):
		push_error("motor should not fit after three modules")
		quit(1)
		return false
	var dropped = pack.remove_uid(b.uid)
	if dropped == null:
		push_error("drop failed")
		quit(1)
		return false
	if not pack.auto_add(dropped):
		push_error("re-add after drop failed")
		quit(1)
		return false
	return true


func _hook(body: ReferenceBody) -> void:
	var origin := body.sim_pos + Vector3(0.0, 1.0, 0.0)
	body.left.set_hook(origin + Vector3(0.0, 14.0, 8.0), body._leg(true), 0.0)
	body.left.extending = false
	body.right.release()
