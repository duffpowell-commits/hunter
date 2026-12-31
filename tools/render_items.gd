extends SceneTree
## Pictures of the things you carry, make and hang up, shot from the game's own painted models:
##   xvfb-run -a -s "-screen 0 640x640x24" godot --path . --rendering-driver opengl3 \
##     --script tools/render_items.gd -- [id,id..] [folder with craft_*.glb]    -> assets/art/items/<id>.png  (re-import after)
## The three things the workshop makes that lie nowhere in the game (wax, silk, tonic) come from their own model files
## (branch art-source/handoff-dec24), which don't ship.
## id -> [[model, position, rotation in degrees, scale], ...]

const Paint = preload("res://scripts/paint.gd")
const LOOK := {"amb": 0.62, "amb_up": "e6d3b0", "amb_dn": "5a4430", "rim": 0.7, "rim_color": "ffd9a0"}
const ITEMS := {
	"candle": [["pews/tapers", Vector3.ZERO, Vector3.ZERO, 1.0]],
	"stained_glass": [["pews/shards", Vector3.ZERO, Vector3.ZERO, 1.0]],
	"censer_chain": [["pews/censer", Vector3.ZERO, Vector3.ZERO, 1.0]],
	"chips": [["casino/chips", Vector3.ZERO, Vector3.ZERO, 1.0]],
	"wire": [["casino/wire", Vector3.ZERO, Vector3.ZERO, 1.0]],
	"slot_glass": [["casino/slot_glass", Vector3.ZERO, Vector3.ZERO, 1.0]],
	"rebar": [["quarry/rebar", Vector3.ZERO, Vector3(0, 30, 0), 1.0]],
	"chisel": [["quarry/chisel", Vector3.ZERO, Vector3(0, 35, 0), 1.0]],
	"chain": [["quarry/chain", Vector3.ZERO, Vector3.ZERO, 1.0]],
	"sledge_head": [["quarry/sledge_head", Vector3.ZERO, Vector3(0, 35, 0), 1.0]],
	"rapier_blade": [["ballroom/rapier_blade", Vector3.ZERO, Vector3(0, 40, 0), 1.0]],
	"chandelier_crystal": [["ballroom/chandelier_crystal", Vector3.ZERO, Vector3.ZERO, 1.0]],
	"silk_cord": [["ballroom/silk_cord", Vector3.ZERO, Vector3.ZERO, 1.0]],
	"chitin_plate": [["nursery/chitin_plate", Vector3.ZERO, Vector3.ZERO, 1.0]],
	"needle": [["nursery/needle", Vector3.ZERO, Vector3(0, 40, 0), 1.0]],
	"rattle": [["nursery/rattle", Vector3.ZERO, Vector3(0, 35, 0), 1.0]],
	"glass_trap": [["lair/spikes", Vector3.ZERO, Vector3.ZERO, 1.0]],
	"slot_trap": [["lair/spikes", Vector3.ZERO, Vector3.ZERO, 1.0], ["casino/slot_glass", Vector3(0.05, 0.10, 0.18), Vector3(20, 0, 0), 1.1]],
	"sledge_trap": [["quarry/chain", Vector3.ZERO, Vector3.ZERO, 1.1], ["quarry/sledge_head", Vector3(0, 0.05, 0), Vector3(0, 40, 0), 1.5]],
	"wax_poultice": [["craft_wax", Vector3.ZERO, Vector3(0, 25, 0), 1.0]],
	"needle_tonic": [["craft_tonic", Vector3.ZERO, Vector3(0, 0, 0), 1.0]],
	"silk_wrap": [["craft_silk", Vector3.ZERO, Vector3(0, 25, 0), 1.0]],
	"trophy_vesper": [["lair/trophy_vesper", Vector3.ZERO, Vector3.ZERO, 1.0]],
	"trophy_gus": [["lair/trophy_gus", Vector3.ZERO, Vector3.ZERO, 1.0]],
	"trophy_rook": [["lair/trophy_rook", Vector3.ZERO, Vector3.ZERO, 1.0]],
	"trophy_ines": [["lair/trophy_ines", Vector3.ZERO, Vector3(0, 0, 42), 1.0]],
	"trophy_hollis": [["lair/trophy_hollis", Vector3.ZERO, Vector3.ZERO, 1.0]],
}


func _initialize() -> void:
	_run.call_deferred()


func _piece(path: String, craft: String) -> MeshInstance3D:
	var mi: MeshInstance3D
	if path.begins_with("craft_"):
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		doc.append_from_file("%s/%s.glb" % [craft, path], st)
		var n := doc.generate_scene(st)
		mi = n.find_children("*", "MeshInstance3D", true, false)[0]
		mi.owner = null
		mi.get_parent().remove_child(mi)
		n.free()
	else:
		mi = Paint.mesh_of("res://assets/models/%s.glb" % path)
	mi.material_override = Paint.material(mi.mesh, LOOK)
	return mi


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute("res://assets/art/items")
	var vp := SubViewport.new()
	vp.size = Vector2i(512, 512)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -38, 0)
	sun.light_color = Color("ffe2b8")
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	cam.current = true
	for id: String in (a[0].split(",") if a.size() > 0 and a[0] != "" else PackedStringArray(ITEMS.keys())):
		var set := Node3D.new()
		vp.add_child(set)
		var box := AABB()
		for p: Array in ITEMS[id]:
			var mi := _piece(p[0], a[1] if a.size() > 1 else ".")
			set.add_child(mi)
			mi.transform = Transform3D(Basis.from_euler(p[2] * PI / 180.0).scaled(Vector3.ONE * p[3]), p[1])
			var b: AABB = mi.transform * mi.mesh.get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
		var up: bool = box.size.y > maxf(box.size.x, box.size.z) * 0.8 or box.size.z < 0.12      # stands or hangs: look at it straight
		cam.rotation_degrees = Vector3(-12 if up else -48, 0, 0)
		cam.position = box.get_center() + cam.basis.z * 6.0
		var r := Rect2()
		for i in 8:
			var q := cam.transform.affine_inverse() * box.get_endpoint(i)
			r = Rect2(Vector2(q.x, q.y), Vector2.ZERO) if i == 0 else r.expand(Vector2(q.x, q.y))
		cam.size = maxf(r.size.x, r.size.y) * 1.02
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		var used := im.get_used_rect().grow(4)
		var side := maxi(used.size.x, used.size.y)
		var out := Image.create(side, side, false, Image.FORMAT_RGBA8)
		im.convert(Image.FORMAT_RGBA8)
		out.blit_rect(im, used, (Vector2i(side, side) - used.size) / 2)
		out.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		out.save_png("res://assets/art/items/%s.png" % id)
		print("ITEM ", id)
		set.free()
	quit()
