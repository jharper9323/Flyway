extends SceneTree

func _init() -> void:
	var steam = root.get_node_or_null("/root/SteamService")
	assert(steam != null, "SteamService autoload missing")
	assert(steam.is_steam_active == false, "Steam should be inactive in headless")
	steam.open_wishlist()
	steam.open_demo_feedback()
	steam.unlock_achievement("test_ach")
	assert(steam.is_running_on_steam_deck() == false, "Steam Deck should be false")
	print("SteamService OK")

	var store_script = load("res://scripts/systems/demo_progress_store.gd")
	var s = store_script.new()
	s.wood_buffalo_completed = true
	s.landmarks_found = 3
	s.wildlife_logged = 5
	s.gates_cleared = 2
	var tmp = "user://test_demo_progress.cfg"
	s.save(tmp)
	var s2 = store_script.new()
	assert(s2.load(tmp) == true, "reload should succeed")
	assert(s2.wood_buffalo_completed == true)
	assert(s2.landmarks_found == 3)
	assert(s2.wildlife_logged == 5)
	assert(s2.gates_cleared == 2)
	print("DemoProgressStore round-trip OK")

	# corrupted
	var f = FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string("not ini")
	f.close()
	var s3 = store_script.new()
	assert(s3.load(tmp) == false, "corrupted should fail gracefully")
	assert(s3.wood_buffalo_completed == false)
	print("DemoProgressStore corrupted OK")

	# missing
	var missing = "user://does_not_exist.cfg"
	var s4 = store_script.new()
	assert(s4.load(missing) == false, "missing should fail gracefully")
	print("DemoProgressStore missing OK")

	quit()
