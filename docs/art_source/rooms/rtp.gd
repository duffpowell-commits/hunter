extends "res://tests/run_tests.gd"
func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args(); var k := int(a[0]); var of := int(a[1]); var i := 0
	for m in get_method_list():
		if not m.name.begins_with("test_"): continue
		i += 1
		if i % of != k: continue
		n += 1
		var before := bad; var t := Time.get_ticks_msec()
		await call(m.name)
		print(("ok   " if bad == before else "FAIL ") + m.name, " ", Time.get_ticks_msec()-t)
	print("PART %d: %d failed of %d" % [k, bad, n]); quit(1 if bad > 0 else 0)
