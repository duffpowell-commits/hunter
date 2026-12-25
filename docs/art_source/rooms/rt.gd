extends "res://tests/run_tests.gd"
func _initialize() -> void:
	await process_frame
	var only := OS.get_cmdline_user_args()
	for m in get_method_list():
		var hit := false
		for o in only: hit = hit or String(m.name).contains(o)
		if m.name.begins_with("test_") and hit:
			n += 1
			var before := bad
			await call(m.name)
			print(("ok   " if bad == before else "FAIL ") + m.name)
	print("PART %d failed of %d" % [bad, n])
	quit(1 if bad > 0 else 0)
