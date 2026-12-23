class_name MapRenderer
extends Node
## Renders the whole island map once into a texture (GPU) for the minimap & world map.

const SIZE := 2560
const M_PER_PX := WorldGen.HALF * 2.0 / SIZE

var viewport: SubViewport
var texture: ViewportTexture

## the islands: [{id, rect (metres, x and z), tex}] - each has a picture of its own, in the scale of the big one
var isles: Array = []

class Painter extends Control:
	var gen: WorldGen
	var isle := ""
	var area := Rect2(-WorldGen.HALF, -WorldGen.HALF, WorldGen.HALF * 2.0, WorldGen.HALF * 2.0)
	func _draw() -> void:
		var s := 1.0 / MapRenderer.M_PER_PX
		var H := -area.position
		var tf := func(p: Vector3) -> Vector2: return Vector2((p.x + H.x) * s, (p.z + H.y) * s)
		if isle == Ski.ID:          # the runs in their colours
			for r0: String in Ski.RORDER:
				var line := PackedVector2Array()
				for q0: Vector2 in Ski.way(r0):
					line.append((q0 + H) * s)
				draw_polyline(line, SkiWorld.SIGN[r0], 2.6, true)
		for c in gen.cells.values():
			if String(c.get("isle", "")) != isle:
				continue
			var r: Rect2 = c["slab"]
			var col := Color(0.42, 0.45, 0.48)
			match String(c["kind"]):
				"park": col = Color(0.32, 0.55, 0.3)
				"parking", "gas": col = Color(0.36, 0.38, 0.4)
				"containers": col = Color(0.5, 0.45, 0.4)
				"yard": col = Color(0.55, 0.48, 0.38)
			if int(c["district"]) in [WorldGen.D.SUBURBS, WorldGen.D.HILLS] and String(c["kind"]) == "block":
				col = Color(0.4, 0.5, 0.38)
			draw_rect(Rect2((r.position + H) * s, r.size * s), col)
		for b in (gen.buildings.slice(0, gen.home_buildings) if isle == "" else gen.buildings_of(isle)):
			if b.has("gone"):
				continue
			var r2: Rect2 = b["rect"]
			var h: float = b["h"]
			draw_rect(Rect2((r2.position + H) * s, r2.size * s), Color(0.6, 0.6, 0.62).darkened(clampf(h / 300.0, 0.0, 0.5)))
		for e in (range(gen.home_edges) if isle == "" else range(gen.home_edges, gen.edges.size())):
			if not gen.live_edge(e) or (isle != "" and String(gen.edges[e]["isle"]) != isle):
				continue
			var ed: Dictionary = gen.edges[e]
			var w := maxf(float(ed["width"]) * s, 1.5)
			var col2 := Color(0.95, 0.95, 0.95)
			if int(ed["type"]) == WorldGen.RT.HIGHWAY:
				col2 = Color(1.0, 0.82, 0.3)
			elif int(ed["type"]) == WorldGen.RT.COUNTRY:
				col2 = Color(0.85, 0.8, 0.7)
			draw_line(tf.call(gen.nodes[ed["a"]]), tf.call(gen.nodes[ed["b"]]), col2, w, true)
		if isle != "":
			for a: Dictionary in gen.airports:
				if String(a["id"]) == isle:
					var o: Vector3 = (a["frame"] as Transform3D).origin
					var x0 := o.x + float(a["run"][0])
					var ln := float(a["run"][1]) - float(a["run"][0])
					draw_rect(Rect2((Vector2(x0, o.z + 370.0) + H) * s, Vector2(ln, 60.0) * s), Color(0.3, 0.3, 0.32))
					draw_rect(Rect2((Vector2(x0 + 60.0, o.z + 260.0) + H) * s, Vector2(ln - 120.0, 26.0) * s), Color(0.35, 0.35, 0.37))
					var tw2 := float(a["w"])
					draw_rect(Rect2((Vector2(o.x - tw2 * 0.5 - 40.0, o.z + 90.0) + H) * s, Vector2(tw2 + 80.0, 160.0) * s), Color(0.45, 0.45, 0.47))
					draw_rect(Rect2((Vector2(o.x - tw2 * 0.5, o.z) + H) * s, Vector2(tw2, 90.0) * s), Color(0.72, 0.74, 0.78))
			if isle == "fuego":
				draw_circle((Isles.VOLCANO + H) * s, Isles.CRATER * s, Color(0.16, 0.13, 0.13), true, -1.0, true)
				draw_circle((Isles.VOLCANO + H) * s, 74.0 * s, Color(1.0, 0.42, 0.12), true, -1.0, true)
			if isle == "wild":
				var st: Vector2 = Isles.STRIP[0]
				draw_rect(Rect2((st - Vector2(float(Isles.STRIP[1]), 11.0) + H) * s, Vector2(float(Isles.STRIP[1]) * 2.0, 22.0) * s), Color(0.42, 0.42, 0.4))
			return
		# the autodrome
		var pd := Autodrome.PADDOCK
		draw_rect(Rect2((pd.position + H) * s, pd.size * s), Color(0.45, 0.45, 0.48))
		draw_rect(Rect2((Autodrome.TEST.position + H) * s, Autodrome.TEST.size * s), Color(0.5, 0.5, 0.52))
		draw_line(tf.call(Vector3(Autodrome.STRIP_X0 + 60.0, 0, Autodrome.STRIP_Z)), tf.call(Vector3(Autodrome.STRIP_X0 - Autodrome.STRIP_LEN, 0, Autodrome.STRIP_Z)), Color(0.25, 0.25, 0.28), 4.0, true)
		for id: String in ["short", "gp"]:
			var rp := PackedVector2Array()
			var rl := Autodrome.track(id)
			for i in range(0, rl.size() + 2, 2):
				rp.append(tf.call(rl.c[i % rl.size()]))
			draw_polyline(rp, Color(0.95, 0.95, 0.95), 4.0, true)
			draw_polyline(rp, Color(0.2, 0.2, 0.23), 2.6, true)
		# the high-speed railway
		var hp := PackedVector2Array()
		for q in WorldGen.HSR_PTS:
			hp.append(tf.call(Vector3((q as Vector2).x, 0, (q as Vector2).y)))
		draw_polyline(hp, Color(0.25, 0.2, 0.2), maxf(9.0 * s, 2.5), true)
		for k in hp.size() - 1:
			var n := int(hp[k].distance_to(hp[k + 1]) / 6.0)
			for j in n:
				var q2: Vector2 = hp[k].lerp(hp[k + 1], (j + 0.5) / maxf(n, 1))
				var dd := (hp[k + 1] - hp[k]).normalized()
				draw_line(q2 - Vector2(-dd.y, dd.x) * 2.0, q2 + Vector2(-dd.y, dd.x) * 2.0, Color(0.85, 0.8, 0.75), 1.0)
		for sp in gen.specials:
			if String(sp["type"]) == "airport":
				var rw: Rect2 = sp["runway"]
				draw_rect(Rect2((rw.position + H) * s, rw.size * s), Color(0.3, 0.3, 0.32))
				var tw: Rect2 = sp["taxi"]
				draw_rect(Rect2((tw.position + H) * s, tw.size * s), Color(0.35, 0.35, 0.37))

func build(gen: WorldGen, height_tex: Texture2D) -> ViewportTexture:
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform float desert_u = 0.19;
uniform vec3 low = vec3(0.42, 0.56, 0.34);
uniform vec3 high = vec3(0.62, 0.58, 0.52);
uniform vec3 top = vec3(0.9);
uniform vec3 beach = vec3(0.86, 0.8, 0.6);
void fragment() {
	float h = texture(TEXTURE, UV).r;
	vec3 c;
	if (h < 0.0) {
		c = mix(vec3(0.25, 0.55, 0.75), vec3(0.06, 0.16, 0.34), clamp(-h / 30.0, 0.0, 1.0));
	} else if (h < 2.5) {
		c = beach;
	} else {
		float t = clamp((h - 4.0) / 220.0, 0.0, 1.0);
		c = mix(low, high, t);
		c = mix(c, top, smoothstep(0.75, 1.0, t));
		c *= 0.92 + 0.08 * texture(noise_tex, UV * 6.0).g;
		// the west desert: sand and red rock
		float dsr = smoothstep(desert_u + 0.012, desert_u - 0.01, UV.x);
		vec3 sand = mix(vec3(0.86, 0.74, 0.55), vec3(0.72, 0.45, 0.32), clamp((h - 12.0) / 25.0, 0.0, 1.0));
		c = mix(c, sand * (0.94 + 0.06 * texture(noise_tex, UV * 9.0).r), dsr);
	}
	COLOR = vec4(c, 1.0);
}"""
	viewport = _picture(gen, "", Rect2(-WorldGen.HALF, -WorldGen.HALF, WorldGen.HALF * 2.0, WorldGen.HALF * 2.0), height_tex, sh, {"desert_u": (-3080.0 + WorldGen.HALF) / (WorldGen.HALF * 2.0)})
	texture = viewport.get_texture()
	for i: Dictionary in Isles.LIST:
		var id := String(i["id"])
		var hf: float = i["half"]
		var n: int = gen.isles.n[id]
		var img := Image.create_from_data(n, n, false, Image.FORMAT_RF, (gen.isles.h[id] as PackedFloat32Array).to_byte_array())
		var look := {"desert_u": -1.0}
		match String(i["kind"]):
			"volcano": look.merge({"low": Vector3(0.46, 0.52, 0.38), "high": Vector3(0.3, 0.27, 0.28), "beach": Vector3(0.32, 0.3, 0.3), "top": Vector3(0.24, 0.2, 0.2)})
			"tropic": look.merge({"low": Vector3(0.3, 0.55, 0.28), "high": Vector3(0.24, 0.42, 0.24), "top": Vector3(0.24, 0.42, 0.24)})
			"snow": look.merge({"low": Vector3(0.88, 0.91, 0.95), "high": Vector3(0.74, 0.8, 0.88), "top": Vector3(0.97, 0.98, 1.0), "beach": Vector3(0.7, 0.72, 0.74)})
			"wild": look.merge({"low": Vector3(0.33, 0.45, 0.32), "high": Vector3(0.5, 0.5, 0.47), "top": Vector3(0.62, 0.62, 0.6)})
		var r := Rect2((i["c"] as Vector2) - Vector2.ONE * hf, Vector2.ONE * hf * 2.0)
		var v := _picture(gen, id, r, ImageTexture.create_from_image(img), sh, look)
		isles.append({"id": id, "rect": r, "tex": v.get_texture(), "name": i["name"], "view": v})
	return texture

func redraw(id: String) -> void:
	for q: Dictionary in isles:
		if String(q["id"]) == id:
			var v: SubViewport = q["view"]
			for c in v.get_children():
				if c is Painter:
					(c as Painter).queue_redraw()
			v.render_target_update_mode = SubViewport.UPDATE_ONCE

func _picture(gen: WorldGen, id: String, r: Rect2, height_tex: Texture2D, sh: Shader, look: Dictionary) -> SubViewport:
	var v := SubViewport.new()
	v.size = Vector2i((r.size / M_PER_PX).round())
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	v.transparent_bg = false
	v.disable_3d = true
	add_child(v)
	var bg := TextureRect.new()
	bg.texture = height_tex
	bg.size = v.size
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("noise_tex", Mats.tex("noise"))
	for k in look:
		m.set_shader_parameter(k, look[k])
	bg.material = m
	v.add_child(bg)
	var p := Painter.new()
	p.gen = gen
	p.isle = id
	p.area = r
	p.size = v.size
	v.add_child(p)
	return v

static func world_to_map(p: Vector3) -> Vector2:
	return Vector2((p.x + WorldGen.HALF) / M_PER_PX, (p.z + WorldGen.HALF) / M_PER_PX)

static func map_to_world(m: Vector2) -> Vector3:
	return Vector3(m.x * M_PER_PX - WorldGen.HALF, 0, m.y * M_PER_PX - WorldGen.HALF)
