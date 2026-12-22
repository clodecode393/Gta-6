class_name MapRenderer
extends Node
## Renders the whole island map once into a texture (GPU) for the minimap & world map.

const SIZE := 2560
const M_PER_PX := WorldGen.HALF * 2.0 / SIZE

var viewport: SubViewport
var texture: ViewportTexture

class Painter extends Control:
	var gen: WorldGen
	func _draw() -> void:
		var s := MapRenderer.SIZE / (WorldGen.HALF * 2.0)
		var H := Vector2(WorldGen.HALF, WorldGen.HALF)
		var tf := func(p: Vector3) -> Vector2: return Vector2((p.x + WorldGen.HALF) * s, (p.z + WorldGen.HALF) * s)
		for c in gen.cells.values():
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
		for b in gen.buildings:
			if b.has("gone"):
				continue
			var r2: Rect2 = b["rect"]
			var h: float = b["h"]
			draw_rect(Rect2((r2.position + H) * s, r2.size * s), Color(0.6, 0.6, 0.62).darkened(clampf(h / 300.0, 0.0, 0.5)))
		for e in gen.edges.size():
			if not gen.live_edge(e):
				continue
			var ed: Dictionary = gen.edges[e]
			var w := maxf(float(ed["width"]) * s, 1.5)
			var col2 := Color(0.95, 0.95, 0.95)
			if int(ed["type"]) == WorldGen.RT.HIGHWAY:
				col2 = Color(1.0, 0.82, 0.3)
			elif int(ed["type"]) == WorldGen.RT.COUNTRY:
				col2 = Color(0.85, 0.8, 0.7)
			draw_line(tf.call(gen.nodes[ed["a"]]), tf.call(gen.nodes[ed["b"]]), col2, w, true)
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
	viewport = SubViewport.new()
	viewport.size = Vector2i(SIZE, SIZE)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	viewport.transparent_bg = false
	viewport.disable_3d = true
	add_child(viewport)
	var bg := TextureRect.new()
	bg.texture = height_tex
	bg.size = Vector2(SIZE, SIZE)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform float desert_u = 0.19;
void fragment() {
	float h = texture(TEXTURE, UV).r;
	vec3 c;
	if (h < 0.0) {
		c = mix(vec3(0.25, 0.55, 0.75), vec3(0.06, 0.16, 0.34), clamp(-h / 30.0, 0.0, 1.0));
	} else if (h < 2.5) {
		c = vec3(0.86, 0.8, 0.6);
	} else {
		float t = clamp((h - 4.0) / 220.0, 0.0, 1.0);
		c = mix(vec3(0.42, 0.56, 0.34), vec3(0.62, 0.58, 0.52), t);
		c = mix(c, vec3(0.9), smoothstep(0.75, 1.0, t));
		c *= 0.92 + 0.08 * texture(noise_tex, UV * 6.0).g;
		// the west desert: sand and red rock
		float dsr = smoothstep(desert_u + 0.012, desert_u - 0.01, UV.x);
		vec3 sand = mix(vec3(0.86, 0.74, 0.55), vec3(0.72, 0.45, 0.32), clamp((h - 12.0) / 25.0, 0.0, 1.0));
		c = mix(c, sand * (0.94 + 0.06 * texture(noise_tex, UV * 9.0).r), dsr);
	}
	COLOR = vec4(c, 1.0);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("noise_tex", Mats.tex("noise"))
	m.set_shader_parameter("desert_u", (-3080.0 + WorldGen.HALF) / (WorldGen.HALF * 2.0))
	bg.material = m
	viewport.add_child(bg)
	var p := Painter.new()
	p.gen = gen
	p.size = Vector2(SIZE, SIZE)
	viewport.add_child(p)
	texture = viewport.get_texture()
	return texture

static func world_to_map(p: Vector3) -> Vector2:
	return Vector2((p.x + WorldGen.HALF) / M_PER_PX, (p.z + WorldGen.HALF) / M_PER_PX)

static func map_to_world(m: Vector2) -> Vector3:
	return Vector3(m.x * M_PER_PX - WorldGen.HALF, 0, m.y * M_PER_PX - WorldGen.HALF)
