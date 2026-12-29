"""Fits the B-17 flight deck made with ChatGPT.

    python tools/prepare_deck.py assets/incoming

Keeps its textures and moving parts. Leaves out the window frames and roof,
which are wider than our B-17's nose: the plane has windows of its own.
"""
import json, struct, sys
from pathlib import Path

from prepare_models import MODELS

LEFT_OUT = ("Windscreen", "Windows", "Roof1", "Roof-1", "AftArch")
SIZE = {5121: ("B", 1), 5123: ("H", 2), 5125: ("I", 4)}


def main():
    raw = next(Path(sys.argv[1]).rglob("B17-flightdeck.glb")).read_bytes()
    long = struct.unpack("<I", raw[12:16])[0]
    j, data = json.loads(raw[20:20 + long]), raw[28 + long:]
    views, accessors, out = j["bufferViews"], j["accessors"], bytearray()

    def read(number):
        a = accessors[number]
        v = views[a["bufferView"]]
        return a, data[v.get("byteOffset", 0) + a.get("byteOffset", 0):]

    used, keep = set(), {}
    for node in j["nodes"]:
        if "mesh" not in node:
            continue
        if node["name"].startswith(LEFT_OUT):
            del node["mesh"]
            continue
        parts = []
        for p in j["meshes"][node["mesh"]]["primitives"]:
            if node["name"] == "Pedals-1":      # the right windscreen is in here too
                a, points = read(p["attributes"]["POSITION"])
                heights = [struct.unpack_from("<3f", points, i * 12)[1] for i in range(a["count"])]
                b, index = read(p["indices"])
                letter, size = SIZE[b["componentType"]]
                index = struct.unpack_from(f"<{b['count']}{letter}", index)
                index = [i for k in range(0, len(index), 3) for i in index[k:k + 3] if max(heights[n] for n in index[k:k + 3]) < 0.60]
                if not index:
                    continue
                keep[p["indices"]] = struct.pack(f"<{len(index)}{letter}", *index)
                b["count"] = len(index)
            parts.append(p)
            used.update([p["indices"], *p["attributes"].values()])
        j["meshes"][node["mesh"]]["primitives"] = parts

    # Meshes nobody uses go, and only the data still needed is written.
    meshes = sorted({n["mesh"] for n in j["nodes"] if "mesh" in n})
    for n in j["nodes"]:
        if "mesh" in n:
            n["mesh"] = meshes.index(n["mesh"])
    j["meshes"] = [j["meshes"][m] for m in meshes]
    order, new_views = sorted(used), []

    def store(chunk, target=None):
        out.extend(b"\0" * (-len(out) % 4))
        new_views.append({"buffer": 0, "byteOffset": len(out), "byteLength": len(chunk), **({"target": target} if target else {})})
        out.extend(chunk)
        return len(new_views) - 1

    wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
    for number in order:
        a, chunk = read(number)
        assert "byteStride" not in views[a["bufferView"]]
        size = a["count"] * wide[a["type"]] * (4 if a["componentType"] == 5126 else SIZE[a["componentType"]][1])
        a["bufferView"] = store(keep.get(number, chunk[:size]), 34963 if a["type"] == "SCALAR" else 34962)
        a.pop("byteOffset", None)
    for image in j["images"]:
        v = views[image["bufferView"]]
        image["bufferView"] = store(data[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]])
    j["accessors"], j["bufferViews"] = [accessors[n] for n in order], new_views
    for mesh in j["meshes"]:
        for p in mesh["primitives"]:
            p["indices"] = order.index(p["indices"])
            p["attributes"] = {k: order.index(v) for k, v in p["attributes"].items()}
    out.extend(b"\0" * (-len(out) % 4))
    j["buffers"] = [{"byteLength": len(out)}]
    text = json.dumps(j, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    size = 28 + len(text) + len(out)
    (MODELS / "b17_deck.glb").write_bytes(struct.pack("<4sII", b"glTF", 2, size) + struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(out), b"BIN\0") + out)
    print("b17_deck.glb", size // 1024, "KB,", len(j["meshes"]), "meshes")


if __name__ == "__main__":
    main()
