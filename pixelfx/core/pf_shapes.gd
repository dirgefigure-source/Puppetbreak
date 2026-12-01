class_name PFShapes
extends RefCounted


static func bolt(r: PFMath.PFRng, x0: float, y0: float, x1: float, y1: float, jag: float = 0.22, depth: int = 5) -> Array:
	var pts := [[x0, y0], [x1, y1]]
	for _d in depth:
		var next := [pts[0]]
		for i in range(1, pts.size()):
			var ax := float(pts[i - 1][0])
			var ay := float(pts[i - 1][1])
			var bx := float(pts[i][0])
			var by := float(pts[i][1])
			var dx := bx - ax
			var dy := by - ay
			var l := sqrt(dx * dx + dy * dy)
			var denom := l if l > 0.0 else 1.0
			var off := (r.next() * 2.0 - 1.0) * jag * l
			next.append([(ax + bx) * 0.5 + (-dy / denom) * off, (ay + by) * 0.5 + (dx / denom) * off])
			next.append(pts[i])
		pts = next
	return pts


static func forks(r: PFMath.PFRng, path: Array, count: int = 3, length: float = 20.0, jag: float = 0.3, spread: float = 0.9) -> Array:
	var out := []
	if path.size() < 3:
		return out
	for _k in count:
		var i := 1 + int(floor(r.next() * float(path.size() - 2)))
		var x := float(path[i][0])
		var y := float(path[i][1])
		var px := float(path[i - 1][0])
		var py := float(path[i - 1][1])
		var sgn := -1.0 if r.next() < 0.5 else 1.0
		var a := atan2(y - py, x - px) + sgn * spread * (0.4 + 0.6 * r.next())
		var l := length * (0.4 + 0.6 * r.next())
		out.append(bolt(r, x, y, x + cos(a) * l, y + sin(a) * l, jag, 3))
	return out


static func star(cx: float, cy: float, r0: float, r1: float, n: int = 5, rot: float = -PI * 0.5) -> Array:
	var pts := []
	for i in n * 2:
		var a := rot + (float(i) * PI) / float(n)
		var rad := r0 if (i % 2) != 0 else r1
		pts.append([cx + cos(a) * rad, cy + sin(a) * rad])
	return pts


static func ngon(cx: float, cy: float, r: float, n: int = 6, rot: float = 0.0) -> Array:
	var pts := []
	for i in n:
		var a := rot + (float(i) * TAU) / float(n)
		pts.append([cx + cos(a) * r, cy + sin(a) * r])
	return pts
