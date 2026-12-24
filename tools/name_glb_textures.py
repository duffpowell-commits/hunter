"""Name the three painted textures inside a character GLB so Godot extracts them as
<model>_color.jpg, <model>_n.png, <model>_mask.jpg. Usage: name_glb_textures.py in.glb out.glb"""
import json, struct, sys
b = open(sys.argv[1], "rb").read()
n = struct.unpack("<I", b[12:16])[0]
j = json.loads(b[20:20 + n])
m = j["materials"][0]
for slot, name in ((m["pbrMetallicRoughness"]["baseColorTexture"], "color"), (m["normalTexture"], "n"),
                   (m["pbrMetallicRoughness"]["metallicRoughnessTexture"], "mask")):
    j["images"][j["textures"][slot["index"]]["source"]]["name"] = name
t = json.dumps(j, separators=(",", ":")).encode()
t += b" " * (-len(t) % 4)
rest = b[20 + n:]
open(sys.argv[2], "wb").write(b[:8] + struct.pack("<I", 20 + len(t) + len(rest)) + struct.pack("<I", len(t)) + b"JSON" + t + rest)
