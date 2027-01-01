"""Packs a commander for the website's 3D view: his body with a few of his moves, and his weapon and
shield in his hands, in one file website/3d/<id>.glb. The places in the hands are the game's own
(scripts/b3d/char3d.gd _attach_all, read from a built commander).
Run:  python3 tools/website_3d.py"""
import io
import json
import os
import struct
from PIL import Image

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CHARS = os.path.join(R, "assets/3d/chars")
KEEP = {"baybars": ["idle", "strike", "heavy", "guard", "victory"]}
HANDS = {"baybars": [
    ("baybars_mace", "mixamorig:RightHand",
     [-0.464081, -0.678703, 0.03764, 0, 0.032016, 0.023701, 0.822094, 0, -0.678992, 0.465001, 0.013037, 0, -0.054866, 0.098113, 0.235603, 1]),
    ("baybars_shield", "mixamorig:LeftForeArm",
     [0.000587, -0.749002, -0.001168, 0, -0.336541, -0.001307, 0.669137, 0, -0.669138, 0, -0.336541, 0, -0.104497, 0.1808, -0.052604, 1]),
]}


def load(path):
    b = open(path, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20:20 + n]), b[28 + n:]


class Out:
    def __init__(self):
        self.j = {"asset": {"version": "2.0", "generator": "Crown 96 tools/website_3d.py"}, "bufferViews": [], "accessors": [],
                  "images": [], "textures": [], "materials": [], "meshes": [], "nodes": [], "samplers": [{"magFilter": 9729, "minFilter": 9987}]}
        self.b = bytearray()

    def view(self, data, target=None):
        while len(self.b) % 4:
            self.b.append(0)
        v = {"buffer": 0, "byteOffset": len(self.b), "byteLength": len(data)}
        if target:
            v["target"] = target
        self.b += data
        self.j["bufferViews"].append(v)
        return len(self.j["bufferViews"]) - 1


SIZE = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}
NUM = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def accessor(o, j, b, i, seen, target=None):
    if i in seen:
        return seen[i]
    a = dict(j["accessors"][i])
    v = j["bufferViews"][a["bufferView"]]
    w = SIZE[a["componentType"]] * NUM[a["type"]]
    at, step = v.get("byteOffset", 0) + a.pop("byteOffset", 0), v.get("byteStride", w)
    data = b[at:at + w * a["count"]] if step == w else b"".join(b[at + k * step:at + k * step + w] for k in range(a["count"]))
    a["bufferView"] = o.view(data, target)
    o.j["accessors"].append(a)
    seen[i] = len(o.j["accessors"]) - 1
    return seen[i]


def add(o, path, quality):
    """Meshes, materials and pictures of one file. Returns its mesh numbers in the new file."""
    j, b = load(path)
    seen, im0, tx0, mt0 = {}, len(o.j["images"]), len(o.j["textures"]), len(o.j["materials"])
    for im in j.get("images", []):
        v = j["bufferViews"][im["bufferView"]]
        pic = Image.open(io.BytesIO(b[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]])).convert("RGB")
        f = io.BytesIO()
        pic.save(f, "JPEG", quality=quality, optimize=True, progressive=True)
        o.j["images"].append({"mimeType": "image/jpeg", "bufferView": o.view(f.getvalue())})
    for t in j.get("textures", []):
        o.j["textures"].append({"source": t["source"] + im0, "sampler": 0})
    for m in j["materials"]:
        t = m.get("pbrMetallicRoughness", {}).get("baseColorTexture")
        if t:
            t["index"] += tx0
        o.j["materials"].append(m)
    first = len(o.j["meshes"])
    for m in j["meshes"]:
        for p in m["primitives"]:
            p["attributes"] = {k: accessor(o, j, b, x, seen, 34962) for k, x in p["attributes"].items()}
            p["indices"] = accessor(o, j, b, p["indices"], seen, 34963)
            p["material"] += mt0
        o.j["meshes"].append(m)
    return j, b, seen, first


def pack(who):
    o = Out()
    j, b, seen, _ = add(o, os.path.join(CHARS, who + ".glb"), 82)
    o.j.update(nodes=j["nodes"], scenes=j["scenes"], scene=j.get("scene", 0))
    for s in j["skins"]:
        s["inverseBindMatrices"] = accessor(o, j, b, s["inverseBindMatrices"], seen)
    o.j["skins"] = j["skins"]
    o.j["animations"] = [a for a in j["animations"] if a["name"] in KEEP[who]]
    for a in o.j["animations"]:
        for s in a["samplers"]:
            s["input"] = accessor(o, j, b, s["input"], seen)
            s["output"] = accessor(o, j, b, s["output"], seen)
    for item, bone, mat in HANDS[who]:
        _, _, _, first = add(o, os.path.join(CHARS, item + ".glb"), 80)
        o.j["nodes"].append({"name": item, "mesh": first, "matrix": mat})
        hand = next(n for n in o.j["nodes"] if n.get("name") == bone)
        hand.setdefault("children", []).append(len(o.j["nodes"]) - 1)
    o.j["buffers"] = [{"byteLength": len(o.b)}]
    while len(o.b) % 4:
        o.b.append(0)
    o.j["buffers"][0]["byteLength"] = len(o.b)
    t = json.dumps(o.j, separators=(",", ":")).encode()
    t += b" " * (-len(t) % 4)
    os.makedirs(os.path.join(R, "website/3d"), exist_ok=True)
    out = os.path.join(R, "website/3d", who + ".glb")
    with open(out, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(t) + len(o.b)) + struct.pack("<II", len(t), 0x4E4F534A) + t
                + struct.pack("<II", len(o.b), 0x004E4942) + o.b)
    print(out, os.path.getsize(out))


for w in KEEP:
    pack(w)
