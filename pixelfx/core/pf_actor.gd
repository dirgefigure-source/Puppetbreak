class_name PFActor
extends RefCounted

const READY := {"crouch": 3.0, "fx": 11.0, "fy": -21.0, "bx": 9.0, "by": -21.0, "ffx": 7.0, "fbx": -7.0}

const HERO := [
	"....kkkkk...",
	"..kkhhhhhk..",
	".khhhhhhhhk.",
	".khhhhhhhhhk",
	".khhssssshhk",
	".khsessesshk",
	".khsessesshk",
	"..ksssssssk.",
	"...kkSSSkk..",
	"..kttttttk..",
	".kttTttTttk.",
	".ksttTTttsk.",
	".kstttttttk.",
	"..kbbbbbbk..",
	"..kppkkppk..",
	"..kppk.kppk.",
	"..kppk.kppk.",
	"..koook.kook",
	"..kkkkk.kkkk",
]

const HERO_PAL := {
	"k": "#17121f", "h": "#7a4128", "s": "#f3c49d", "S": "#c98b6c", "e": "#17121f",
	"t": "#5f6f94", "T": "#46536f", "b": "#8a5a32", "p": "#38334a", "o": "#6a4030",
	"H": "#a35d34", "w": "#ffffff", "m": "#a3564a", "g": "#e8c060", "L": "#7f90b6", "O": "#8f5a3f", "P": "#4b4560",
	"c": "#f53cd1", "C": "#ff8fe6", "D": "#a31f8a",
}

const DUMMY_PAL := {
	"k": "#0e0c14", "A": "#e4e6ec", "B": "#b6b9c3", "C": "#868995", "D": "#5c5e6a",
	"E": "#6e707c", "F": "#4b4d58", "G": "#34353f", "J": "#2a2b33", "m": "#f53cd1",
}

const HERO2 := [
	"...........kkk..........",
	"..........kAABk.........",
	".........kAAABJk........",
	".........kABBJJk........",
	".........kBBBJCDk.......",
	".........kBCJDDDk.......",
	".........kkJJJDk........",
	".......kkkkABBJCkk......",
	"......kAABCJBCCCkDk.....",
	"......kABBCJCCCmDkDk....",
	"......kBBCDDJCDDDkDk....",
	"......kABCDJDDDDDkk.....",
	".....kAABDkDDDDJkk......",
	".....kABCDkDDJJGkk......",
	".....kABCkJJJGGGkk......",
	"....kJJCDkFFFGGGk.......",
	"....kAJJDkJJJGGGk.......",
	"....kJCJJkABBJGGk.......",
	".....kJCCkBBCDJJJk......",
	".....kCCCJBBCDJJDk......",
	".....kCCCDJCCDkJDDk.....",
	"......kCDDJBCDkDDDk.....",
	".......kDJJJCDkDDDkk....",
	".......kJBCJCDkDDDkk....",
	".......kBDJBCDkCDDkk....",
	"........kJJBCDkCDDk.....",
	"........kBBBCDkCCDDk....",
	"........kBBBCDkCCDDk....",
	".........kBBCDkJDDDk....",
	"........kBJJJJkCJJJk....",
	"........kBBCCDkCCDDk....",
	"........kBBCDDkCDDk.....",
	"........kBBCDkCCDDk.....",
	"........kBCCDkCCDDk.....",
	"........kBCDDkCDDDk.....",
	".......kJBCJkkkDJkkkk...",
	".......kAJJAAAAkCCCCCk..",
	"........kkkkkkkkkkkkk...",
]

static var _masks: Dictionary = {}
static var _pixels: Dictionary = {}


static func _ensure_built() -> void:
	if not _masks.is_empty():
		return
	_masks[1] = _mask_of(HERO)
	_masks[2] = _mask_of(HERO2)
	_pixels[1] = _pixels_of(HERO, HERO_PAL)
	_pixels[2] = _pixels_of(HERO2, DUMMY_PAL)


static func _mask_of(rows: Array) -> Dictionary:
	var h := rows.size()
	var w := str(rows[0]).length()
	var data := PackedByteArray()
	data.resize(w * h)
	data.fill(0)
	for y in h:
		var r := str(rows[y])
		for x in w:
			if r[x] != ".":
				data[y * w + x] = 1
	return {"w": w, "h": h, "data": data}


static func _pixels_of(rows: Array, pal: Dictionary) -> PackedInt32Array:
	var h := rows.size()
	var w := str(rows[0]).length()
	var data := PackedInt32Array()
	data.resize(w * h)
	data.fill(0)
	for y in h:
		var r := str(rows[y])
		for x in w:
			var ch := r[x]
			data[y * w + x] = 0 if ch == "." else PFColor.hex(pal[ch])
	return data


static func stock_actor(k: int = 1) -> Dictionary:
	_ensure_built()
	var scale_k := 2 if k == 2 else 1
	var m: Dictionary = _masks[scale_k]
	var w := int(m["w"])
	var h := int(m["h"])
	var x := -int(w / 2)
	var y := -h
	var out := {
		"mask": m,
		"pixels": _pixels[scale_k],
		"x": x,
		"y": y,
		"w": w,
		"h": h,
		"k": scale_k,
		"head": Vector2i(0, y),
		"chest": Vector2i(0, -26 if scale_k == 2 else y + 11),
	}
	if scale_k == 2:
		out["eyes"] = [[13, 3], [15, 3]]
	return out


static func draw_actor(p: PFPainter, actor: Dictionary = {}, a: float = 1.0) -> void:
	if a <= 0.0:
		return
	var act_d := actor if not actor.is_empty() else stock_actor(1)
	var is_two := int(act_d.get("k", 1)) == 2
	p.sprite(HERO2 if is_two else HERO, DUMMY_PAL if is_two else HERO_PAL, float(act_d["x"]), float(act_d["y"]), {"a": a})
