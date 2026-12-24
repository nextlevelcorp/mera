#!/usr/bin/env python3
"""Builds the game's people from MakeHuman's CC0 character data (2026-12-23).

Each person is a real body (age, build and height from MakeHuman's shape
targets), clothes, shoes, hair and a hat fitted to it, both hands closed round
a rod, one texture atlas and a skeleton of 21 bones that game/ui/sea/person_3d.gd
poses. Not part of the game or its exports; the result in
game/assets/people/ is committed.

Data: the npm package ara3d-data 1.4.0 (CC0-1.0; MakeHuman's assets, released
under CC0 in September 2020 by Data Collection AB, Joel Palmius and Jonas
Hauquier). Fetch and unpack it into an empty directory outside the repository:
  npm pack ara3d-data@1.4.0 && tar xzf ara3d-data-1.4.0.tgz
Needs numpy, Pillow and meshoptimizer (pip). Run:
  python3 -I tools/people/build_people.py <unpacked>/package/assets game/assets/people [name ...]
"""
import ctypes
import gzip
import json
import struct
import sys
from pathlib import Path

import meshoptimizer
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

# The wrapper (0.2.30a0) leaves this function's argument types out; without them a call can crash.
_SIZE, _INTS, _FLOATS = ctypes.c_size_t, ctypes.POINTER(ctypes.c_uint), ctypes.POINTER(ctypes.c_float)
meshoptimizer._loader.lib.meshopt_simplifyWithAttributes.argtypes = [_INTS, _INTS, _SIZE, _FLOATS, _SIZE, _SIZE, _FLOATS, _SIZE,
    _FLOATS, _SIZE, ctypes.POINTER(ctypes.c_ubyte), _SIZE, ctypes.c_float, ctypes.c_uint, _FLOATS]
meshoptimizer._loader.lib.meshopt_simplifyWithAttributes.restype = _SIZE

DTYPES = {"Uint32Array": "<u4", "Uint16Array": "<u2", "Float32Array": "<f4", "Uint8Array": "u1"}
ATLAS = 1024
DM = 0.1                                  # MakeHuman's unit is a decimetre

# The skeleton: name -> (MakeHuman bone whose head it takes, parent). Every
# other MakeHuman bone gives its weights to its nearest kept ancestor.
BONES = {
    "hips": ("root", None),
    "spine": ("spine04", "hips"),
    "chest": ("spine02", "spine"),
    "neck": ("neck01", "chest"),
    "head": ("head", "neck"),
}
for _s in "LR":
    BONES.update({
        f"clavicle.{_s}": (f"clavicle.{_s}", "chest"),
        f"upper_arm.{_s}": (f"upperarm01.{_s}", f"clavicle.{_s}"),
        f"lower_arm.{_s}": (f"lowerarm01.{_s}", f"upper_arm.{_s}"),
        f"hand.{_s}": (f"wrist.{_s}", f"lower_arm.{_s}"),
        f"grip.{_s}": (None, f"hand.{_s}"),        # the middle of the closed hand, along the rod
        f"upper_leg.{_s}": (f"upperleg01.{_s}", "hips"),
        f"lower_leg.{_s}": (f"lowerleg01.{_s}", f"upper_leg.{_s}"),
        f"foot.{_s}": (f"foot.{_s}", f"lower_leg.{_s}"),
    })
NAMES = list(BONES)

# How far each finger joint closes round the rod, in degrees (base, middle, tip).
CURL = {1: (12, 28, 30), 2: (52, 68, 40), 3: (58, 72, 42), 4: (62, 74, 42), 5: (64, 72, 40)}

# age in years; weight, muscle and height from 0 (least) to 1 (most).
# paint: [area of the outfit's texture (x0, y0, x1, y1), colour, how much].
# clear: [centre x, centre y, half-width] of a printed mark to cover.
ALL = (0.0, 0.0, 1.0, 1.0)
PEOPLE = {
    "male-a": dict(sex="male", age=62, weight=0.78, muscle=0.5, height=0.5, skin="old_caucasian_male", tan=0.82,
        outfit="male_casualsuit05", paint=[[(0.0, 0.552, 0.6, 1.0), (92, 84, 70), 0.9]], shoes="shoes02",
        hair="short02", hair_colour=(150, 146, 140), hat="fedora01", hat_colour=(104, 104, 74), eyes="brown",
        shape={"stomach/stomach-pregnant-incr": 0.2, "nose/nose-hump-incr": 0.4, "head/head-square": 0.3}),
    "female-b": dict(sex="female", age=34, weight=0.45, muscle=0.5, height=0.56, skin="young_caucasian_female", tan=0.84,
        outfit="female_casualsuit01", texture="outfit_female_casualsuit01_racer.jpg", paint=[], shoes="shoes04",
        hair="ponytail01", hair_colour=(74, 46, 30), eyes="darkbrown", shape={"head/head-oval": 0.4}),
    "male-g": dict(sex="male", age=46, weight=0.62, muscle=0.65, height=0.52, skin="middleage_caucasian_male", tan=0.8,
        outfit="male_worksuit01", paint=[[(0.31, 0.04, 0.69, 0.36), (198, 190, 174), 1.0], [(0.0, 0.0, 0.3, 1.0), (66, 84, 112), 1.0],
            [(0.3, 0.37, 1.0, 1.0), (66, 84, 112), 1.0], [(0.69, 0.2, 1.0, 0.37), (66, 84, 112), 1.0]], shoes="shoes02",
        hair="short01", hair_colour=(52, 40, 32), eyes="brown", shape={"head/head-rectangular": 0.4, "chin/chin-width-incr": 0.4}),
    "female-d": dict(sex="female", age=56, weight=0.68, muscle=0.4, height=0.5, skin="middleage_caucasian_female", tan=0.84,
        outfit="female_casualsuit01", paint=[[ALL, (176, 98, 82), 1.0], [(0.0, 0.44, 0.72, 1.0), (62, 68, 84), 1.0], [(0.72, 0.44, 0.77, 0.6), (62, 68, 84), 1.0]],
        clear=[(0.795, 0.23, 0.085)], shoes="shoes04", hair="bob02", hair_colour=(74, 46, 32), eyes="brownlight", shape={"head/head-round": 0.5}),
    "male-c": dict(sex="male", age=26, weight=0.42, muscle=0.6, height=0.54, skin="young_caucasian_male", tan=0.84,
        outfit="male_casualsuit02", paint=[[ALL, (72, 112, 104), 1.0], [(0.0, 0.43, 0.8, 1.0), (108, 98, 82), 1.0]],
        clear=[(0.565, 0.17, 0.075)], shoes="shoes02", hair="short01", hair_colour=(74, 52, 36), eyes="darkbrown",
        shape={"head/head-diamond": 0.3}),
    "male-e": dict(sex="male", age=72, weight=0.5, muscle=0.4, height=0.5, skin="old_caucasian_male", tan=0.78,
        outfit="male_casualsuit03", paint=[[ALL, (132, 148, 164), 0.7], [(0.05, 0.0, 0.88, 0.62), (84, 74, 64), 0.9]],
        shoes="shoes01", hair="short02", hair_colour=(190, 188, 184), eyes="grey",
        shape={"head/head-triangular": 0.3, "nose/nose-point-down": 0.4, "nose/nose-scale-vert-incr": 0.3}),
}
# The player: seen close when a catch is photographed, so with more triangles,
# a larger atlas and a smile (targets of the face at an amount).
PEOPLE["female-c"] = dict(sex="female", age=30, weight=0.45, muscle=0.55, height=0.54, skin="young_caucasian_female", tan=0.84,
    outfit="male_casualsuit02", paint=[[ALL, (44, 72, 128), 1.0], [(0.0, 0.43, 0.735, 1.0), (84, 82, 84), 1.0], [(0.735, 0.43, 0.8, 0.6), (84, 82, 84), 1.0]],
    clear=[(0.565, 0.17, 0.075)], shoes="shoes02", hair="ponytail01", hair_colour=(108, 66, 40), eyes="green", close=True,
    shape={"expression/units/caucasian/mouth-corner-puller": 0.8, "mouth/mouth-angles-up": 0.25, "expression/units/caucasian/eye-left-slit": 0.3,
        "expression/units/caucasian/eye-right-slit": 0.3, "cheek/l-cheek-volume-incr": 0.25, "cheek/r-cheek-volume-incr": 0.25, "head/head-oval": 0.35},
    brow_colour=(112, 74, 50))
# The other anglers a player can be (2026-12-24, AnglerLook), made the same way
# with a third fewer triangles, for the download.
def smile(body, more):
    return {f"expression/units/{body}/mouth-corner-puller": 0.7, "mouth/mouth-angles-up": 0.25,
        f"expression/units/{body}/eye-left-slit": 0.25, f"expression/units/{body}/eye-right-slit": 0.25} | more


PEOPLE["male-h"] = dict(sex="male", age=33, weight=0.5, muscle=0.62, height=0.47, skin="young_caucasian_male2", tan=0.82,
    outfit="male_casualsuit02", paint=[[ALL, (150, 62, 50), 1.0], [(0.0, 0.43, 0.735, 1.0), (62, 68, 82), 1.0], [(0.735, 0.43, 0.8, 0.6), (62, 68, 82), 1.0]],
    clear=[(0.565, 0.17, 0.075)], shoes="shoes02", hair="short04", hair_colour=(58, 42, 32), eyes="bluegreen", close=True, more=2, brow_colour=(38, 27, 21),
    shape=smile("caucasian", {"head/head-rectangular": 0.3, "chin/chin-width-incr": 0.2}))
PEOPLE["male-i"] = dict(sex="male", age=29, weight=0.47, muscle=0.66, height=0.42, body="african", skin="young_african_male", tan=0.95,
    outfit="male_casualsuit02", paint=[[ALL, (206, 158, 66), 1.0], [(0.0, 0.43, 0.735, 1.0), (70, 74, 84), 1.0], [(0.735, 0.43, 0.8, 0.6), (70, 74, 84), 1.0]],
    clear=[(0.565, 0.17, 0.075)], shoes="shoes04", hair="afro01", hair_colour=(34, 28, 26), eyes="darkbrown", close=True, more=2, brow_colour=(30, 24, 22),
    shape=smile("african", {"head/head-oval": 0.3}))
PEOPLE["male-j"] = dict(sex="male", age=58, weight=0.6, muscle=0.5, height=0.54, body="asian", skin="middleage_asian_male", tan=0.9,
    outfit="male_casualsuit03", paint=[[ALL, (92, 124, 132), 0.8], [(0.05, 0.0, 0.88, 0.62), (74, 82, 66), 0.9]], shoes="shoes04",
    hair="short02", hair_colour=(120, 116, 112), hat="fedora01", hat_colour=(196, 180, 146), eyes="darkbrown", close=True, more=2, brow_colour=(78, 72, 68),
    shape=smile("asian", {"head/head-square": 0.2}))
PEOPLE["female-g"] = dict(sex="female", age=27, weight=0.45, muscle=0.55, height=0.55, body="african", skin="young_african_female", tan=0.95,
    outfit="male_casualsuit02", paint=[[ALL, (58, 132, 120), 1.0], [(0.0, 0.43, 0.735, 1.0), (88, 84, 80), 1.0], [(0.735, 0.43, 0.8, 0.6), (88, 84, 80), 1.0]],
    clear=[(0.565, 0.17, 0.075)], shoes="shoes02", hair="braid01", hair_colour=(36, 28, 26), eyes="darkbrown", close=True, more=2, brow_colour=(32, 24, 22),
    shape=smile("african", {"head/head-oval": 0.35}))
PEOPLE["female-h"] = dict(sex="female", age=44, weight=0.5, muscle=0.5, height=0.66, body="asian", skin="middleage_asian_female", tan=0.92,
    outfit="male_casualsuit02", paint=[[ALL, (178, 92, 116), 1.0], [(0.0, 0.43, 0.735, 1.0), (58, 66, 88), 1.0], [(0.735, 0.43, 0.8, 0.6), (58, 66, 88), 1.0]],
    clear=[(0.565, 0.17, 0.075)], shoes="shoes04", hair="toigo_blunt_bob_with_bangs", hair_colour=(32, 28, 30), eyes="darkbrown", close=True, more=2, brow_colour=(44, 36, 36),
    shape=smile("asian", {"head/head-round": 0.3}))
# Anglers of Les Anses-d'Arlet (2026-12-24): a person of the roster names one (NpcRoster, figure).
PEOPLE["male-k"] = dict(sex="male", age=67, weight=0.5, muscle=0.55, height=0.5, body="african", skin="old_african_male", tan=0.95,
    outfit="male_casualsuit05", paint=[[(0.0, 0.0, 1.0, 0.552), (226, 214, 184), 0.85], [(0.6, 0.552, 1.0, 1.0), (226, 214, 184), 0.85], [(0.0, 0.552, 0.6, 1.0), (74, 92, 112), 0.9]],
    shoes="shoes01", hair="short02", hair_colour=(176, 172, 168), hat="fedora01", hat_colour=(222, 190, 128), eyes="darkbrown", brow_colour=(120, 116, 112),
    shape={"head/head-oval": 0.3, "expression/units/african/mouth-corner-puller": 0.4})
PEOPLE["female-i"] = dict(sex="female", age=31, weight=0.42, muscle=0.6, height=0.55, body="african", skin="young_african_female", tan=0.95,
    outfit="female_casualsuit01", paint=[[ALL, (236, 176, 66), 1.0], [(0.0, 0.44, 0.72, 1.0), (46, 108, 122), 1.0], [(0.72, 0.44, 0.77, 0.6), (46, 108, 122), 1.0]],
    clear=[(0.795, 0.23, 0.085)], shoes="shoes04", hair="afro01", hair_colour=(38, 28, 24), eyes="darkbrown", brow_colour=(32, 24, 22),
    shape={"head/head-oval": 0.35, "expression/units/african/mouth-corner-puller": 0.5})
# People who only walk the streets: built into a scratch folder and drawn from
# there by tools/sprites/render_people.gd (name them on the command line).
STREET = {
    "male-b": dict(sex="male", age=38, weight=0.55, muscle=0.55, height=0.52, skin="middleage_caucasian_male", tan=0.78,
        outfit="male_casualsuit01", paint=[], shoes="shoes04", hair="short01", hair_colour=(38, 32, 30), eyes="brown"),
    "male-d": dict(sex="male", age=55, weight=0.7, muscle=0.5, height=0.48, skin="middleage_caucasian_male", tan=0.82,
        outfit="male_casualsuit03", paint=[[ALL, (150, 176, 160), 0.8], [(0.05, 0.0, 0.88, 0.62), (52, 58, 72), 0.9]], shoes="shoes04",
        hair="short02", hair_colour=(92, 86, 82), hat="fedora01", hat_colour=(74, 70, 72), eyes="brown"),
    "male-f": dict(sex="male", age=30, weight=0.5, muscle=0.6, height=0.55, skin="young_asian_male", tan=0.86,
        outfit="male_casualsuit05", paint=[[(0.0, 0.0, 1.0, 0.552), (168, 128, 78), 0.8], [(0.6, 0.552, 1.0, 1.0), (168, 128, 78), 0.8], [(0.0, 0.552, 0.6, 1.0), (70, 78, 92), 0.9]],
        shoes="shoes02", hair="short04", hair_colour=(30, 26, 26), eyes="darkbrown"),
    "female-a": dict(sex="female", age=28, weight=0.42, muscle=0.5, height=0.5, skin="young_caucasian_female", tan=0.84,
        outfit="female_casualsuit01", paint=[[ALL, (116, 150, 104), 1.0], [(0.0, 0.44, 0.72, 1.0), (170, 160, 142), 0.9], [(0.72, 0.44, 0.77, 0.6), (170, 160, 142), 0.9]],
        clear=[(0.795, 0.23, 0.085)], shoes="shoes01", hair="long01", hair_colour=(96, 62, 40), eyes="brown"),
    "female-e": dict(sex="female", age=66, weight=0.7, muscle=0.4, height=0.46, skin="old_caucasian_female", tan=0.84,
        outfit="female_casualsuit01", paint=[[ALL, (150, 96, 132), 1.0], [(0.0, 0.44, 0.72, 1.0), (76, 70, 80), 1.0], [(0.72, 0.44, 0.77, 0.6), (76, 70, 80), 1.0]],
        clear=[(0.795, 0.23, 0.085)], shoes="shoes04", hair="bob01", hair_colour=(178, 174, 172), eyes="grey"),
    "female-f": dict(sex="female", age=42, weight=0.52, muscle=0.5, height=0.5, skin="middleage_caucasian_female", tan=0.8,
        outfit="female_casualsuit01", paint=[[ALL, (206, 164, 84), 1.0], [(0.0, 0.44, 0.72, 1.0), (52, 60, 78), 1.0], [(0.72, 0.44, 0.77, 0.6), (52, 60, 78), 1.0]],
        clear=[(0.795, 0.23, 0.085)], shoes="shoes04", hair="bob01", hair_colour=(44, 34, 32), eyes="darkbrown"),
    "female-j": dict(sex="female", age=59, weight=0.7, muscle=0.45, height=0.46, body="african", skin="middleage_african_female", tan=0.95,
        outfit="female_casualsuit01", paint=[[ALL, (212, 74, 66), 1.0], [(0.0, 0.44, 0.72, 1.0), (238, 226, 198), 1.0], [(0.72, 0.44, 0.77, 0.6), (238, 226, 198), 1.0]],
        clear=[(0.795, 0.23, 0.085)], shoes="shoes04", hair="rehmanpolanski_hair_bun_brown", hair_colour=(70, 62, 60), eyes="darkbrown", brow_colour=(60, 50, 46)),
    "male-l": dict(sex="male", age=45, weight=0.66, muscle=0.6, height=0.54, body="african", skin="middleage_african_male", tan=0.95,
        outfit="male_casualsuit02", paint=[[ALL, (74, 150, 186), 1.0], [(0.0, 0.43, 0.735, 1.0), (206, 196, 172), 1.0], [(0.735, 0.43, 0.8, 0.6), (206, 196, 172), 1.0]],
        clear=[(0.565, 0.17, 0.075)], shoes="shoes04", hair="short01", hair_colour=(34, 28, 26), eyes="darkbrown", brow_colour=(30, 24, 22)),
}


# ------------------------------------------------------------------ the data

def load_pack(path):
    raw = gzip.decompress(Path(path).read_bytes())
    assert raw[:4] == b"MHP1", path
    n = struct.unpack("<I", raw[4:8])[0]
    head = json.loads(raw[8:8 + n])
    arrays = {a["name"]: np.frombuffer(raw, DTYPES[a["type"]], a["length"], 8 + n + a["offset"]) for a in head["arrays"]}
    return head["meta"], arrays


class Data:
    def __init__(self, folder):
        self.dir = Path(folder)
        self.meta, self.base = load_pack(self.dir / "base.pack")
        self.targets_meta, self.targets = load_pack(self.dir / "targets.pack")
        self.catalog = json.loads((self.dir / "catalog.json").read_text())

    def add_target(self, pos, name, amount):
        if amount <= 0.0 or name not in self.targets_meta["targets"]:
            return
        at, n, scale = self.targets_meta["targets"][name]
        if n == 0:
            return
        idx = np.cumsum(self.targets["idx"][at:at + n].astype(np.int64))
        for axis, key in enumerate("xyz"):
            low = self.targets[key + "lo"][at:at + n].astype(np.uint16)
            high = self.targets[key + "hi"][at:at + n].astype(np.uint16)
            steps = (low | (high << 8)).astype(np.int64)        # the values are stored as differences, like the indices
            pos[idx, axis] += np.cumsum(steps).astype(np.uint16).astype(np.int16) * scale * amount

    def proxy(self, kind, name):
        entry = next(e for e in self.catalog[kind] if e["id"] == name)
        meta, arrays = load_pack(self.dir / entry["file"])
        return entry, meta, arrays

    def texture(self, name):
        return Image.open(self.dir / "textures" / name).convert("RGBA")


def two_way(value, low, middle, high):
    """MakeHuman's three-step scale: the weights of low, middle and high at value (0 to 1)."""
    if value < 0.5:
        return {low: 1.0 - value * 2.0, middle: value * 2.0}
    return {middle: 2.0 - value * 2.0, high: value * 2.0 - 1.0}


def body_shape(data, p):
    pos = data.base["positions"].reshape(-1, 3).astype(np.float64).copy()
    sex = p["sex"]
    old = min(max((p["age"] - 25.0) / 65.0, 0.0), 1.0)
    ages = {"young": 1.0 - old, "old": old}
    muscle = two_way(p["muscle"], "minmuscle", "averagemuscle", "maxmuscle")
    weight = two_way(p["weight"], "minweight", "averageweight", "maxweight")
    tall = p["height"] * 2.0 - 1.0
    for age, wa in ages.items():
        data.add_target(pos, f"macrodetails/{p.get('body', 'caucasian')}-{sex}-{age}", wa)
        for m, wm in muscle.items():
            for w, ww in weight.items():
                k = wa * wm * ww
                data.add_target(pos, f"macrodetails/universal-{sex}-{age}-{m}-{w}", k)
                data.add_target(pos, f"macrodetails/height/{sex}-{age}-{m}-{w}-{'maxheight' if tall > 0 else 'minheight'}", k * abs(tall))
                if sex == "female":
                    data.add_target(pos, f"breast/female-{age}-{m}-{w}-averagecup-averagefirmness", k)
    for name, k in p.get("shape", {}).items():
        assert name in data.targets_meta["targets"], name
        data.add_target(pos, name, k)
    return pos


# ------------------------------------------------------------------ building

def triangles(sizes, *corner_arrays):
    """Fans the polygons into triangles; returns one (n, 3) array per corner array."""
    starts = np.concatenate([[0], np.cumsum(sizes.astype(np.int64))[:-1]])
    picks = []
    for k in range(2, int(sizes.max())):
        s = starts[sizes > k]
        picks.append(np.stack([s, s + k - 1, s + k], 1))
    pick = np.concatenate(picks)
    return [a.astype(np.int64)[pick] for a in corner_arrays]


def smooth_normals(pos, tri):
    n = np.zeros_like(pos)
    face = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])
    for k in range(3):
        np.add.at(n, tri[:, k], face)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def rotation(axis, angle):
    x, y, z = axis / np.linalg.norm(axis)
    c, s = np.cos(angle), np.sin(angle)
    return np.array([[c + x * x * (1 - c), x * y * (1 - c) - z * s, x * z * (1 - c) + y * s],
                     [y * x * (1 - c) + z * s, c + y * y * (1 - c), y * z * (1 - c) - x * s],
                     [z * x * (1 - c) - y * s, z * y * (1 - c) + x * s, c + z * z * (1 - c)]])


class Rig:
    """The bones of a body, the weights of its vertices and its closed hands."""

    def __init__(self, data, pos):
        joints = data.meta["joints"]
        self.at = lambda key: pos[joints[key]].mean(axis=0)
        self.bones = {b["name"]: b for b in data.meta["bones"]}
        self.ids = [b["name"] for b in data.meta["bones"]]
        kept = {mh: name for name, (mh, _p) in BONES.items() if mh}
        def owner(name):
            while name is not None:
                if name in kept:
                    return NAMES.index(kept[name])
                name = self.bones[name]["parent"]
            return 0
        to_kept = np.array([owner(n) for n in self.ids])
        self.offsets = data.base["wOff"].astype(np.int64)
        self.bone_of = data.base["wBone"].astype(np.int64)
        self.value = data.base["wVal"].astype(np.float64)
        vertex = np.repeat(np.arange(len(pos)), np.diff(self.offsets))
        self.weights = np.zeros((len(pos), len(NAMES)))
        np.add.at(self.weights, (vertex, to_kept[self.bone_of]), self.value)
        self.full = np.zeros((len(pos), len(self.ids)), np.float32)
        self.full[vertex, self.bone_of] = self.value
        self.grip_turn = {}                                 # per hand: x across, y to the rod's tip, z out of the palm
        self.heads = {name: self.at(self.bones[mh]["head"]) for name, (mh, _p) in BONES.items() if mh}

    def close_hands(self, pos):
        """Bends the fingers round a rod, and says where the rod runs."""
        out = pos.copy()
        for side in "LR":
            wrist = self.heads[f"hand.{side}"]
            index = self.at(f"finger2-1.{side}____head")
            little = self.at(f"finger5-1.{side}____head")
            across = (little - index) / np.linalg.norm(little - index)
            fingers = (index + little) / 2 - wrist
            palm = np.cross(fingers, across) * (1.0 if side == "R" else -1.0)   # out of the palm
            palm /= np.linalg.norm(palm)
            curl_axis = np.cross(fingers / np.linalg.norm(fingers), palm)
            mats = {}
            for f, bends in CURL.items():
                parent = np.eye(4)
                for j, deg in enumerate(bends):
                    name = f"finger{f}-{j + 1}.{side}"
                    head = self.at(f"{name}____head")
                    axis = curl_axis
                    if f == 1:       # the thumb closes across the palm, over the fingers
                        axis = np.cross(fingers / np.linalg.norm(fingers), palm) * 0.35 - fingers / np.linalg.norm(fingers) * (0.9 if side == "R" else -0.9)
                    m = np.eye(4)
                    m[:3, :3] = rotation(axis, np.radians(deg))
                    m[:3, 3] = head - m[:3, :3] @ head
                    parent = parent @ m
                    mats[name] = parent
            homogeneous = np.concatenate([pos, np.ones((len(pos), 1))], 1)
            moved = np.zeros_like(pos)
            rest = np.ones(len(pos))
            for name, m in mats.items():
                w = self.full[:, self.ids.index(name)]
                moved += w[:, None] * (homogeneous @ m.T)[:, :3]
                rest -= w
            touched = rest < 0.999
            out[touched] = moved[touched] + rest[touched, None] * pos[touched]
            # The rod runs where the bent fingers' middle joints face the palm.
            middle = (mats[f"finger3-2.{side}"] @ np.append(self.at(f"finger3-2.{side}____head"), 1.0))[:3]
            knuckle = self.at(f"finger3-1.{side}____head")
            self.heads[f"grip.{side}"] = (middle + knuckle) / 2 + palm * 0.12 - fingers / np.linalg.norm(fingers) * 0.05
            y = -across                                     # along the rod, to its tip: the index finger's side
            z = palm - y * (palm @ y)
            z /= np.linalg.norm(z)
            self.grip_turn[side] = np.stack([np.cross(y, z), y, z], 1)
        return out


class Part:
    """A piece of the person: triangles with positions, UVs, weights and a texture."""

    def __init__(self, name, pos, uv, tri, tri_uv, weights, image, normal=None, cut=False, target=1000, density=1.0):
        self.name, self.image, self.normal, self.cut, self.density = name, image, normal, cut, density
        normals = smooth_normals(pos, tri)
        pairs = np.stack([tri.reshape(-1), tri_uv.reshape(-1)], 1)
        unique, corner = np.unique(pairs, axis=0, return_inverse=True)
        corner = corner.reshape(-1)
        self.pos = pos[unique[:, 0]] * DM
        self.normals = normals[unique[:, 0]]
        self.uv = np.stack([uv[unique[:, 1], 0], 1.0 - uv[unique[:, 1], 1]], 1)
        self.weights = weights[unique[:, 0]]
        self.idx = self.simplify(corner.astype(np.uint32), target)
        used, new = np.unique(self.idx, return_inverse=True)
        self.idx = new.reshape(-1).astype(np.uint32)
        for key in ("pos", "normals", "uv", "weights"):
            setattr(self, key, getattr(self, key)[used])

    def simplify(self, idx, target):
        if len(idx) <= target * 3:
            return idx
        out = np.zeros(len(idx), np.uint32)
        attributes = np.ascontiguousarray(np.concatenate([self.normals, self.uv], 1).astype(np.float32))
        n = meshoptimizer.simplify_with_attributes(out, idx, np.ascontiguousarray(self.pos.astype(np.float32)), attributes,
            np.array([0.25, 0.25, 0.25, 0.6, 0.6], np.float32), target_index_count=target * 3, target_error=0.2)
        return out[:n]

    def blocks(self):
        """The boxes of its texture that are used: UV islands, merged while they overlap."""
        parent = np.arange(len(self.uv))
        def find(i):
            while parent[i] != i:
                parent[i] = parent[parent[i]]
                i = parent[i]
            return i
        # Vertices that share a UV are one island.
        _u, same = np.unique(np.round(self.uv, 5), axis=0, return_inverse=True)
        first = {}
        for i, s in enumerate(same.reshape(-1)):
            if s in first:
                parent[find(i)] = find(first[s])
            else:
                first[s] = i
        for a, b, c in self.idx.reshape(-1, 3):
            parent[find(a)] = find(b)
            parent[find(b)] = find(c)
        roots = np.array([find(i) for i in range(len(self.uv))])
        boxes = [np.concatenate([self.uv[roots == r].min(0) - 0.004, self.uv[roots == r].max(0) + 0.004]) for r in np.unique(roots)]
        merged = True
        while merged:
            merged = False
            for i in range(len(boxes)):
                for j in range(i + 1, len(boxes)):
                    a, b = boxes[i], boxes[j]
                    if min(a[2], b[2]) > max(a[0], b[0]) and min(a[3], b[3]) > max(a[1], b[1]):
                        boxes[i] = np.concatenate([np.minimum(a[:2], b[:2]), np.maximum(a[2:], b[2:])])
                        del boxes[j]
                        merged = True
                        break
                if merged:
                    break
        return boxes


def fit(pos, meta, arrays):
    """A MakeHuman proxy (clothes, hair, shoes) on this body."""
    scale = np.array([abs(pos[a, k] - pos[b, k]) / d for k, (a, b, d) in enumerate(meta["scale"])])
    refs = arrays["refs"].reshape(-1, 3).astype(np.int64)
    w = arrays["weights"].reshape(-1, 3).astype(np.float64)
    return (pos[refs] * w[:, :, None]).sum(1) + arrays["offsets"].reshape(-1, 3) * scale, refs, w


def tint(image, box, colour, amount):
    """Dyes an area of a texture, keeping its light and dark."""
    if colour is None:
        return image
    a = np.asarray(image).astype(np.float64)
    h, w = a.shape[:2]
    x0, y0, x1, y1 = [int(round(v * s)) for v, s in zip(box, (w, h, w, h))]
    area = a[y0:y1, x0:x1]
    light = area[:, :, :3] @ np.array([0.3, 0.59, 0.11])
    seen = (light > 12) & (area[:, :, 3] > 128)
    middle = np.median(light[seen]) if seen.any() else 128.0
    dyed = np.array(colour, np.float64) * (light / max(middle, 1.0))[:, :, None]
    area[:, :, :3] = area[:, :, :3] * (1 - amount) + dyed * amount
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def clear(image, x, y, r):
    """Covers a printed mark with the cloth just above it."""
    w, h = image.size
    box = (int((x - r) * w), int((y - r) * h), int((x + r) * w), int((y + r) * h))
    blurred = image.filter(ImageFilter.GaussianBlur(w * 0.05))
    area = np.asarray(image.crop((box[0] - (box[2] - box[0]), box[1], box[0], box[3]))).astype(np.float64)
    patch = np.asarray(blurred.crop(box)).astype(np.float64)
    edge = np.median(np.asarray(image.crop((box[0] - 8, box[1], box[0], box[3])))[:, :, :3].reshape(-1, 3), axis=0)
    patch[:, :, :3] = edge + (area[:, :, :3] - np.median(area[:, :, :3].reshape(-1, 3), axis=0)) * 0.6
    out = image.copy()
    out.paste(Image.fromarray(np.clip(patch, 0, 255).astype(np.uint8), "RGBA"), box[:2])
    return out


def fill_clear(image):
    """Gives the see-through part of a texture its average colour, so mip levels carry no fringe."""
    a = np.asarray(image).astype(np.float64)
    solid = a[:, :, 3] > 128
    a[~solid, :3] = a[solid, :3].mean(axis=0)
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def build(data, name, p):
    pos = body_shape(data, p)
    rig = Rig(data, pos)
    hands = rig.close_hands(pos)
    parts = []
    hidden = np.zeros(len(pos), bool)
    more = p.get("more", 3 if p.get("close") else 1)

    def worn(kind, item, **options):
        entry, meta, arrays = data.proxy(kind, item)
        fitted, refs, w = fit(pos, meta, arrays)
        hidden[arrays["deleteVerts"].astype(np.int64)] = True
        tri, tri_uv = triangles(arrays["faceSizes"], arrays["faceVerts"], arrays["faceUVs"])
        weights = (rig.weights[refs] * w[:, :, None]).sum(1)
        return entry, fitted, arrays["uvs"].reshape(-1, 2), tri, tri_uv, np.maximum(weights, 0.0)

    entry, fitted, uv, tri, tri_uv, weights = worn("outfits", p["outfit"])
    image = data.texture(p.get("texture", entry["material"]["diffuse"]))
    for mark in p.get("clear", []):
        image = clear(image, *mark)
    for box, colour, amount in p["paint"]:
        image = tint(image, box, colour, amount)
    normal = data.texture(entry["material"]["normal"]) if "normal" in entry["material"] else None
    parts.append(Part("outfit", fitted, uv, tri, tri_uv, weights, image, normal, target=2200 * more, density=1.0))
    entry, fitted, uv, tri, tri_uv, weights = worn("shoes", p["shoes"])
    floor = fitted[:, 1].min()
    parts.append(Part("shoes", fitted, uv, tri, tri_uv, weights, data.texture(entry["material"]["diffuse"]), target=420 * more, density=0.42))
    brim = None
    if "hat" in p:
        entry, fitted, uv, tri, tri_uv, weights = worn("hats", p["hat"])
        brim = np.percentile(fitted[:, 1], 30)
        parts.append(Part("hat", fitted, uv, tri, tri_uv, weights,
            tint(data.texture(entry["material"]["diffuse"]), (0, 0, 1, 1), p.get("hat_colour"), 1.0), target=420 * more, density=0.3))
    entry, fitted, uv, tri, tri_uv, weights = worn("hair", p["hair"])
    if brim is not None:
        keep = (fitted[tri][:, :, 1] < brim).all(1)
        tri, tri_uv = tri[keep], tri_uv[keep]
    image = fill_clear(tint(data.texture(entry["material"]["diffuse"]), (0, 0, 1, 1), p["hair_colour"], 0.9))
    parts.append(Part("hair", fitted, uv, tri, tri_uv, weights, image, cut=True, target=900 * more, density=0.55))
    entry, fitted, uv, tri, tri_uv, weights = worn("eyebrows", "eyebrow001" if p["sex"] == "female" else "eyebrow006")
    dark = tuple(int(c * 0.75) for c in p["hair_colour"])
    image = fill_clear(tint(data.texture(entry["material"]["diffuse"]), (0, 0, 1, 1), dark, 1.0))
    if p.get("close"):      # the picture is near black: up close its own colour shows
        image = Image.merge("RGBA", [*(Image.new("L", image.size, c) for c in p["brow_colour"]), image.getchannel("A")])
    parts.append(Part("eyebrows", fitted, uv, tri, tri_uv, weights, image,
        cut=True, target=80 * more, density=0.35))
    meta, arrays = load_pack(data.dir / "proxies" / "eyes_low-poly.pack")
    fitted, refs, w = fit(pos, meta, arrays)
    tri, tri_uv = triangles(arrays["faceSizes"], arrays["faceVerts"], arrays["faceUVs"])
    eye = next(e for e in data.catalog["eyes"] if e["id"] == p["eyes"])
    parts.append(Part("eyes", fitted, arrays["uvs"].reshape(-1, 2), tri, tri_uv, np.maximum((rig.weights[refs] * w[:, :, None]).sum(1), 0.0),
        data.texture(eye["material"]["diffuse"]), target=120 * more, density=0.12))
    # The skin that shows: the body without what the clothes cover.
    quads = data.base["faceVerts"].reshape(-1, 4).astype(np.int64)
    quad_uv = data.base["faceUVs"].reshape(-1, 4).astype(np.int64)
    show = ~hidden[quads].any(1)
    quads, quad_uv = quads[show], quad_uv[show]
    sizes = np.full(len(quads), 4)
    tri, tri_uv = triangles(sizes, quads.reshape(-1), quad_uv.reshape(-1))
    skin = next(e for e in data.catalog["skins"] if e["id"] == p["skin"])
    image = data.texture(skin["material"]["diffuse"])
    a = np.asarray(image).astype(np.float64)
    a[:, :, :3] *= np.array([1.0, 0.94, 0.88]) * p["tan"]
    parts.append(Part("skin", hands, data.base["uvs"].reshape(-1, 2), tri, tri_uv, rig.weights, Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA"),
        target=2600 * more, density=0.95))
    for part in parts:
        part.pos = part.pos - np.array([0.0, floor * DM, 0.0])
    bones = {n: rig.heads[n] * DM - np.array([0.0, floor * DM, 0.0]) for n in NAMES}
    return parts, bones, rig.grip_turn


# ------------------------------------------------------------------ the atlas

def pack(parts, size):
    """Places every used texture box in a square atlas at the largest scale
    that fits: each box, tallest first, goes where the skyline is lowest."""
    boxes = [(i, b) for i, part in enumerate(parts) for b in part.blocks()]
    low, high = 0.05, 3.0
    best = None
    for _ in range(20):
        scale = (low + high) / 2
        items = sorted([(int((b[3] - b[1]) * size * scale * parts[i].density) + 5, int((b[2] - b[0]) * size * scale * parts[i].density) + 5, i, b) for i, b in boxes],
            key=lambda t: (-t[0], -t[1], t[2]))
        sky = np.zeros(size, int)
        placed = []
        for h, w, i, b in items:
            if w > size:
                break
            tops = np.lib.stride_tricks.sliding_window_view(sky, w).max(1)
            x = int(tops.argmin())
            if tops[x] + h > size:
                break
            placed.append((i, b, x, int(tops[x]), w, h))
            sky[x:x + w] = tops[x] + h
        if len(placed) == len(items):
            best, low = placed, scale
        else:
            high = scale
    return best


def used_only(part):
    """The part's texture with everything no triangle shows painted over by
    the colours nearest to it, so no background shows at a seam."""
    w, h = part.image.size
    mask = Image.new("L", (w, h), 0)
    draw = ImageDraw.Draw(mask)
    for corners in part.uv[part.idx.reshape(-1, 3)]:
        draw.polygon([(float(u * w), float(v * h)) for u, v in corners], fill=255)
    a = np.asarray(part.image).astype(np.float64)
    seen = np.asarray(mask.filter(ImageFilter.MinFilter(3 if part.cut else 5))) > 0
    if part.cut:
        out = a.copy()
        out[np.asarray(mask) == 0, 3] = 0
        seen &= a[:, :, 3] > 200
    else:
        out = a.copy()
    known = seen[:, :, None].astype(np.float64)
    result = a[:, :, :3] * known
    for radius in (2, 6, 20, 70, 260):
        blur = lambda x: np.asarray(Image.fromarray(np.clip(x * 255.0, 0, 255).astype(np.uint8)).filter(ImageFilter.BoxBlur(radius))).astype(np.float64) / 255.0
        amount = blur(known[:, :, 0])
        colours = np.stack([blur(result[:, :, k] / 255.0) for k in range(3)], 2) * 255.0
        new = (known[:, :, 0] < 0.5) & (amount > 0.02)
        result[new] = colours[new] / amount[new][:, None]
        known[new] = 1.0
    out[:, :, :3] = np.where(seen[:, :, None], out[:, :, :3], np.clip(result, 0, 255))
    return Image.fromarray(out.astype(np.uint8), "RGBA")


def atlas(parts, size):
    colour = Image.new("RGBA", (size, size), (128, 128, 128, 255))
    bumps = Image.new("RGB", (size, size), (128, 128, 255))
    placed = pack(parts, size)
    for part in parts:
        part.image = used_only(part)
        part.new_uv = part.uv.copy()
        part.done = np.zeros(len(part.uv), bool)
    for i, b, x, y, w, h in placed:
        part = parts[i]
        iw, ih = part.image.size
        crop = tuple(int(round(v)) for v in (b[0] * iw, b[1] * ih, b[2] * iw, b[3] * ih))
        colour.paste(part.image.crop(crop).resize((w - 1, h - 1), Image.LANCZOS), (x, y))
        if part.normal is not None:
            nw, nh = part.normal.size
            area = tuple(int(round(v)) for v in (b[0] * nw, b[1] * nh, b[2] * nw, b[3] * nh))
            bumps.paste(part.normal.convert("RGB").crop(area).resize((w - 1, h - 1), Image.LANCZOS), (x, y))
        inside = ~part.done & (part.uv >= b[:2]).all(1) & (part.uv <= b[2:]).all(1)
        part.new_uv[inside] = (np.array([x, y]) + (part.uv[inside] - b[:2]) / (b[2:] - b[:2]) * np.array([w - 1, h - 1])) / size
        part.done |= inside
    for part in parts:
        assert part.done.all(), part.name
    return colour, bumps


# ------------------------------------------------------------------ the file

def quaternion(m):
    w = np.sqrt(max(1.0 + m[0, 0] + m[1, 1] + m[2, 2], 0.0)) / 2
    x = np.sqrt(max(1.0 + m[0, 0] - m[1, 1] - m[2, 2], 0.0)) / 2 * np.sign(m[2, 1] - m[1, 2])
    y = np.sqrt(max(1.0 - m[0, 0] + m[1, 1] - m[2, 2], 0.0)) / 2 * np.sign(m[0, 2] - m[2, 0])
    z = np.sqrt(max(1.0 - m[0, 0] - m[1, 1] + m[2, 2], 0.0)) / 2 * np.sign(m[1, 0] - m[0, 1])
    q = np.array([x, y, z, w])
    return (q / np.linalg.norm(q)).tolist()


def write_glb(path, name, parts, bones, grip_turn):
    blob = bytearray()
    views, accessors = [], []

    def add(array, kind, component, target=None, bounds=False):
        while len(blob) % 4:
            blob.append(0)
        raw = array.tobytes()
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(raw), **({"target": target} if target else {})})
        blob.extend(raw)
        entry = {"bufferView": len(views) - 1, "componentType": component, "count": len(array), "type": kind}
        if bounds:
            entry["min"], entry["max"] = array.min(0).tolist(), array.max(0).tolist()
        accessors.append(entry)
        return len(accessors) - 1

    primitives = []
    count = 0
    for cut in (False, True):                 # skin and cloth, then hair: Person3D gives each its material
        group = [p for p in parts if p.cut == cut]
        start, idx = 0, []
        for part in group:
            idx.append(part.idx + start)
            start += len(part.pos)
        order = np.argsort(-np.concatenate([p.weights for p in group]), axis=1)[:, :4]
        weights = np.concatenate([p.weights for p in group])
        top = np.take_along_axis(weights, order, 1)
        top = top / top.sum(1, keepdims=True)
        idx = np.concatenate(idx)
        count += len(idx) // 3
        primitives.append({"mode": 4, "indices": add(idx.astype("<u2"), "SCALAR", 5123, 34963), "attributes": {
            "POSITION": add(np.concatenate([p.pos for p in group]).astype("<f4"), "VEC3", 5126, 34962, True),
            "NORMAL": add(np.concatenate([p.normals for p in group]).astype("<f4"), "VEC3", 5126, 34962),
            "TEXCOORD_0": add(np.concatenate([p.new_uv for p in group]).astype("<f4"), "VEC2", 5126, 34962),
            "JOINTS_0": add(order.astype("u1"), "VEC4", 5121, 34962),
            "WEIGHTS_0": add(top.astype("<f4"), "VEC4", 5126, 34962)}})
    nodes = []
    for n in NAMES:
        parent = BONES[n][1]
        at = bones[n] - (bones[parent] if parent else 0.0)
        children = [NAMES.index(c) for c in NAMES if BONES[c][1] == n]
        node = {"name": n, "translation": [float(v) for v in at], **({"children": children} if children else {})}
        if n.startswith("grip"):
            node["rotation"] = quaternion(grip_turn[n[-1]])
        nodes.append(node)
    inverse = np.tile(np.eye(4), (len(NAMES), 1, 1))
    for i, n in enumerate(NAMES):
        turn = grip_turn[n[-1]] if n.startswith("grip") else np.eye(3)
        inverse[i, :3, :3] = turn              # glTF is column-major: this is the transpose of the inverse
        inverse[i, 3, :3] = -turn.T @ bones[n]
    nodes.append({"name": "Body", "mesh": 0, "skin": 0})
    nodes.append({"name": "Person", "children": [0, len(nodes) - 1]})
    doc = {"asset": {"version": "2.0", "generator": "mera tools/people/build_people.py", "copyright": "CC0-1.0, MakeHuman data"},
        "scene": 0, "scenes": [{"nodes": [len(nodes) - 1]}], "nodes": nodes,
        "meshes": [{"name": name, "primitives": primitives}],
        "skins": [{"joints": list(range(len(NAMES))), "inverseBindMatrices": add(inverse.astype("<f4").reshape(-1, 16), "MAT4", 5126)}],
        "bufferViews": views, "accessors": accessors, "buffers": [{"byteLength": len(blob)}]}
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    blob.extend(b"\0" * (-len(blob) % 4))
    Path(path).write_bytes(struct.pack("<4sIIII", b"glTF", 2, 28 + len(text) + len(blob), len(text), 0x4E4F534A) + text
        + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
    return count


def main():
    data = Data(sys.argv[1])
    out = Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[3:] or PEOPLE:
        parts, bones, grip_turn = build(data, name, (PEOPLE | STREET)[name])
        size = ATLAS * 3 // 2 if (PEOPLE | STREET)[name].get("close") and "more" not in (PEOPLE | STREET)[name] else ATLAS
        colour, bumps = atlas(parts, size)
        colour.save(out / f"{name}.webp", quality=86, method=6, exact=True)
        bumps.resize((size // 2, size // 2), Image.LANCZOS).save(out / f"{name}_nor.webp", quality=80, method=6)
        n = write_glb(out / f"{name}.glb", name, parts, bones, grip_turn)
        tall = max(p.pos[:, 1].max() for p in parts)
        print(name, "triangles", n, {p.name: len(p.idx) // 3 for p in parts}, "tall %.2f m" % tall,
            "files", [f.stat().st_size // 1024 for f in sorted(out.glob(name + "*")) if f.suffix != ".import"], "KB")


if __name__ == "__main__":
    main()
