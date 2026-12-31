# Authors Cain "LET IT OUT" (HUMAN -> HORNS -> DEMON) on the Quaternius UAL1 skeleton.
# Usage: python author.py <ual1_standard.glb> <out_dir>
import bpy, sys, math
from mathutils import Matrix, Vector
SRC, OUT = sys.argv[1], sys.argv[2]
NAME = "Cain_LetItOut"
FPS, END = 24, 72
X, Y, Z = Vector((1,0,0)), Vector((0,1,0)), Vector((0,0,1))   # +X = Cain's left, -Y = facing, +Z = up

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
sc = bpy.context.scene; sc.render.fps = FPS
for o in list(bpy.data.objects):
    if o.name == "Icosphere": bpy.data.objects.remove(o)
arm = bpy.data.objects["Armature"]
bpy.context.view_layer.objects.active = arm
ad = arm.animation_data
idle = bpy.data.actions["Idle_Loop"]
ad.action = idle
if hasattr(ad, "action_slot") and idle.slots: ad.action_slot = idle.slots[0]
sc.frame_set(0)
P = arm.pose.bones
idle_basis = {pb.name: pb.matrix_basis.copy() for pb in P}
idle_mat = {pb.name: pb.matrix.copy() for pb in P}
ad.action = None
for a in list(bpy.data.actions): bpy.data.actions.remove(a)

def upd(): bpy.context.view_layer.update()
def reset():
    for pb in P: pb.matrix_basis = idle_basis[pb.name]
    upd()
def rot(name, axis, deg):
    pb = P[name]; M = pb.matrix.copy(); h = M.translation.copy()
    pb.matrix = Matrix.Translation(h) @ Matrix.Rotation(math.radians(deg), 4, axis) @ Matrix.Translation(-h) @ M
    upd()
def move(name, d):
    pb = P[name]; M = pb.matrix.copy(); M.translation = M.translation + d; pb.matrix = M; upd()
def pos(name): return P[name].matrix.translation.copy()

# --- IK rig: empties in armature space (armature object is identity) ---
def empty(n, loc):
    e = bpy.data.objects.new(n, None); sc.collection.objects.link(e); e.location = loc; return e
B = arm.data.bones
def pole_angle(base, tip, pole):
    bh, bt, tt = base.head_local, base.tail_local, tip.tail_local
    normal = (tt - bh).cross(pole - bh)
    proj = normal.cross(bt - bh)
    xax = base.matrix_local.to_3x3() @ X
    ang = xax.angle(proj)
    if xax.cross(proj).dot(bt - bh) > 0: ang = -ang   # Blender's signed-angle convention
    return ang
tg, pl = {}, {}
for s, sx in (("l", 1), ("r", -1)):
    tg["foot_"+s] = empty("T_foot_"+s, pos("foot_"+s))
    pl["foot_"+s] = empty("P_knee_"+s, Vector((sx*0.12, -0.8, 0.55)))
    tg["hand_"+s] = empty("T_hand_"+s, pos("hand_"+s))
    pl["hand_"+s] = empty("P_elbow_"+s, Vector((sx*0.45, 0.6, 1.1)))
    for tip, base, key, rest_pole in (("calf_"+s, "thigh_"+s, "foot_"+s, Vector((sx*0.09, -0.8, 0.53))),
                                       ("lowerarm_"+s, "upperarm_"+s, "hand_"+s, Vector((sx*0.47, 0.8, 1.44)))):
        c = P[tip].constraints.new("IK"); c.target = tg[key]; c.pole_target = pl[key]; c.chain_count = 2
        c.pole_angle = pole_angle(B[base], B[tip], rest_pole)
    # feet keep their idle world rotation (flat on the floor)
    e = empty("R_foot_"+s, pos("foot_"+s)); e.rotation_mode = 'QUATERNION'
    e.rotation_quaternion = idle_mat["foot_"+s].to_quaternion()
    c = P["foot_"+s].constraints.new("COPY_ROTATION"); c.target = e

def key_pose(frame, fk, hands, elbows, knees=None):
    """fk: list of (bone, axis, deg) or ('move', bone, vec). hands: fn(s, sx) -> wrist pos."""
    reset()
    for step in fk:
        if step[0] == "move": move(step[1], step[2])
        else: rot(*step)
    for pb in P:
        if pb.name.startswith(("thigh", "calf", "upperarm", "lowerarm", "foot", "ball")): continue
        pb.keyframe_insert("rotation_quaternion", frame=frame)
        if pb.name in ("pelvis", "root"): pb.keyframe_insert("location", frame=frame)
    for s, sx in (("l", 1), ("r", -1)):
        tg["hand_"+s].location = hands(s, sx); tg["hand_"+s].keyframe_insert("location", frame=frame)
        pl["hand_"+s].location = elbows(s, sx); pl["hand_"+s].keyframe_insert("location", frame=frame)
        if knees: pl["foot_"+s].location = knees(s, sx)
        pl["foot_"+s].keyframe_insert("location", frame=frame)
        tg["foot_"+s].keyframe_insert("location", frame=frame)

def spine(d): return [("spine_01", X, d), ("spine_02", X, d), ("spine_03", X, d)]
def shrug(up, fwd): return [("clavicle_l", Y, -up), ("clavicle_r", Y, up), ("clavicle_l", Z, -fwd), ("clavicle_r", Z, fwd)]
def chest(): return pos("spine_03")
def head(): return pos("Head")
idle_hand = {s: idle_mat["hand_"+s].translation.copy() for s in "lr"}

arm.animation_data.action = bpy.data.actions.new(NAME)
for o in list(tg.values()) + list(pl.values()):
    o.animation_data_create()

# f0  HUMAN: Cain at rest (UAL Idle frame 0)
key_pose(0, [], lambda s, sx: idle_hand[s], lambda s, sx: Vector((sx*0.45, 0.6, 1.1)))
# f8  first jolt: gut-punch from inside, hands to the stomach
key_pose(8, [("move", "pelvis", Vector((0, 0.02, -0.04)))] + spine(7) + [("neck_01", X, 6), ("Head", X, 10)] + shrug(8, 6),
         lambda s, sx: chest() + Vector((sx*0.13, -0.24, -0.22)), lambda s, sx: Vector((sx*0.55, 0.3, 1.1)))
# f18 doubled over, hands clamp the skull
key_pose(18, [("move", "pelvis", Vector((0, 0.05, -0.11)))] + spine(12) + [("neck_01", X, 10), ("Head", X, 14)] + shrug(16, 12),
         lambda s, sx: head() + Vector((sx*0.13, -0.10, 0.03)), lambda s, sx: chest() + Vector((sx*0.55, -0.35, 0.05)))
# f26 / f32 / f38 straining: shudder side to side while the horns force through (HORNS from f30)
key_pose(26, [("move", "pelvis", Vector((0, 0.05, -0.12)))] + spine(14) + [("neck_01", X, 10), ("Head", X, 16), ("Head", Z, 8)] + shrug(19, 13),
         lambda s, sx: head() + Vector((sx*0.13, -0.08, 0.05)), lambda s, sx: chest() + Vector((sx*0.58, -0.30, 0.08)))
key_pose(32, [("move", "pelvis", Vector((0, 0.05, -0.12)))] + spine(14) + [("neck_01", X, 12), ("Head", X, 14), ("Head", Z, -8)] + shrug(22, 13),
         lambda s, sx: head() + Vector((sx*0.14, -0.06, 0.07)), lambda s, sx: chest() + Vector((sx*0.60, -0.28, 0.10)))
key_pose(38, [("move", "pelvis", Vector((0, 0.06, -0.14)))] + spine(16) + [("neck_01", X, 12), ("Head", X, 18), ("Head", Z, 5)] + shrug(22, 14),
         lambda s, sx: head() + Vector((sx*0.24, -0.04, 0.06)), lambda s, sx: chest() + Vector((sx*0.70, -0.20, 0.0)))
# f44 coil: lowest point, everything clenched in
key_pose(44, [("move", "pelvis", Vector((0, 0.07, -0.17)))] + spine(18) + [("neck_01", X, 14), ("Head", X, 20)] + shrug(24, 16),
         lambda s, sx: head() + Vector((sx*0.26, -0.10, -0.02)), lambda s, sx: chest() + Vector((sx*0.70, -0.30, -0.05)))
# f50 LET IT OUT (DEMON from here): arch back, head thrown back, arms flung up and wide
key_pose(50, [("move", "pelvis", Vector((0, -0.02, -0.03)))] + spine(-9) + [("neck_01", X, -14), ("Head", X, -28)] + shrug(-6, -8),
         lambda s, sx: chest() + Vector((sx*0.60, 0.12, 0.40)), lambda s, sx: chest() + Vector((sx*0.9, 0.4, -0.3)))
# f58 hold the roar
key_pose(58, [("move", "pelvis", Vector((0, -0.02, -0.02)))] + spine(-11) + [("neck_01", X, -16), ("Head", X, -32)] + shrug(-6, -8),
         lambda s, sx: chest() + Vector((sx*0.66, 0.14, 0.42)), lambda s, sx: chest() + Vector((sx*0.95, 0.4, -0.3)))
# f72 DEMON: drops into a hunched predator stance, claws low and wide, eyes on the target
key_pose(72, [("move", "pelvis", Vector((0, 0.03, -0.09)))] + spine(9) + [("neck_01", X, 4), ("Head", X, -12)] + shrug(12, 10),
         lambda s, sx: chest() + Vector((sx*0.42, -0.28, -0.50)), lambda s, sx: chest() + Vector((sx*0.9, 0.5, -0.2)))

# Bake IK/constraints into plain bone keys, then drop the rig
sc.frame_start, sc.frame_end = 0, END
for o in bpy.context.view_layer.objects: o.select_set(False)
arm.select_set(True); bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode='POSE')
bpy.ops.pose.select_all(action='SELECT')
bpy.ops.nla.bake(frame_start=0, frame_end=END, only_selected=False, visual_keying=True,
                 clear_constraints=True, use_current_action=True, bake_types={'POSE'})
bpy.ops.object.mode_set(mode='OBJECT')
for o in list(bpy.data.objects):
    if o.type == 'EMPTY': bpy.data.objects.remove(o)
act = arm.animation_data.action; act.name = NAME
for a in list(bpy.data.actions):
    if a != act: bpy.data.actions.remove(a)
print("ACTION", act.name, act.frame_range[:])
bpy.ops.export_scene.gltf(filepath=OUT + "/cain_let_it_out.glb", export_format='GLB', export_animations=True,
                          export_animation_mode='ACTIONS', export_force_sampling=True, export_yup=True)
bpy.ops.export_scene.fbx(filepath=OUT + "/cain_let_it_out.fbx", bake_anim=True, bake_anim_use_all_actions=False,
                         bake_anim_use_nla_strips=False, add_leaf_bones=False, axis_forward='-Z', axis_up='Y')
print("EXPORT OK")
