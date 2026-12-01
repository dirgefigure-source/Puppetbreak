extends SceneTree

func _init() -> void:
	var t0 := Time.get_ticks_msec()
	for k in PixelBaker.FX_BAKE_SPECS.keys():
		var t_one := Time.get_ticks_msec()
		var entry := PixelBaker.bake_fx_preset(str(k), true)
		var dt := Time.get_ticks_msec() - t_one
		print("Baked %s (%dx%d, origin=(%d,%d)) in %d ms" % [
			str(k), int(entry.get("w", 0)), int(entry.get("h", 0)),
			int(entry.get("ox", 0)), int(entry.get("oy", 0)), dt
		])
	print("ALL_BAKED in %d ms" % (Time.get_ticks_msec() - t0))
	quit(0)
