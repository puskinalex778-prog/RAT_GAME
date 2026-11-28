shader_type spatial;
render_mode depth_draw_opaque, cull_back;
uniform vec3 col : source_color = vec3(0.68, 0.56, 0.41);
uniform vec3 col2 : source_color = vec3(0.80, 0.72, 0.58);
uniform int style = 0; // 0=бумажная, 1=кукурузная, 2=осиновая щепа, 3=флис, 4=луговое сено
uniform float dirt = 0.0;
varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec3 c = col;
	float rough = 0.96;

	if (style == 0) {
		// 0: Мягкая бумажная подстилка (гранулы целлюлозы)
		vec2 cell = floor(wp.xz * 10.0);
		float n = h(cell);
		vec2 f = fract(wp.xz * 10.0) - 0.5;
		float flake = smoothstep(0.5, 0.26, length(f + (vec2(h(cell + 1.3), h(cell + 7.1)) - 0.5) * 0.42));
		c = mix(col, col2, n * 0.45) * (0.86 + 0.14 * flake);
	} else if (style == 1) {
		// 1: Кукурузный наполнитель (мелкие золотистые круглые зёрнышки)
		vec2 cell = floor(wp.xz * 15.0);
		float n = h(cell);
		vec2 f = fract(wp.xz * 15.0) - 0.5;
		float grain = smoothstep(0.46, 0.18, length(f + (vec2(h(cell + 2.1), h(cell + 5.7)) - 0.5) * 0.36));
		c = mix(col, col2, n * 0.75) * (0.82 + 0.22 * grain);
		rough = 0.88;
	} else if (style == 2) {
		// 2: Осиновая щепа (удлинённые светлые древесные хлопья)
		vec2 p = wp.xz * 6.5;
		vec2 cell = floor(p);
		vec2 f = fract(p) - 0.5;
		float ang = h(cell) * 6.283;
		mat2 rot = mat2(vec2(cos(ang), -sin(ang)), vec2(sin(ang), cos(ang)));
		vec2 rf = rot * f;
		float chip = smoothstep(0.44, 0.22, max(abs(rf.x) * 0.85, abs(rf.y) * 2.1));
		c = mix(col, col2, h(cell + 4.2) * 0.65) * (0.84 + 0.18 * chip);
	} else if (style == 3) {
		// 3: Мягкий флисовый коврик (уютная скандинавская клетка + тканевый ворс)
		vec2 g = wp.xz * 1.45;
		float sx = smoothstep(0.42, 0.48, abs(fract(g.x) - 0.5));
		float sy = smoothstep(0.42, 0.48, abs(fract(g.y) - 0.5));
		float stripe = clamp(sx + sy * 0.85, 0.0, 1.0);
		float weave = 0.96 + 0.04 * sin(wp.x * 55.0) * sin(wp.z * 55.0);
		c = mix(col, col2, stripe * 0.55) * weave;
		rough = 0.98;
	} else {
		// 4: Душистое луговое сено с маленькими ромашками
		vec2 p = wp.xz * 8.0;
		vec2 cell = floor(p);
		vec2 f = fract(p) - 0.5;
		float ang = h(cell + 9.1) * 6.283;
		mat2 rot = mat2(vec2(cos(ang), -sin(ang)), vec2(sin(ang), cos(ang)));
		vec2 rf = rot * f;
		float straw = smoothstep(0.24, 0.08, abs(rf.y)) * smoothstep(0.50, 0.36, abs(rf.x));
		c = mix(col, col2, h(cell + 1.9) * 0.72) * (0.82 + 0.24 * straw);
		// Маленькие ромашки (редкие)
		vec2 fc = floor(wp.xz * 3.2);
		if (h(fc + 17.3) > 0.88) {
			vec2 ff = fract(wp.xz * 3.2) - 0.5;
			float d = length(ff);
			if (d < 0.11) c = vec3(0.96, 0.82, 0.22);
			else if (d < 0.22) c = vec3(0.97, 0.96, 0.92);
		}
	}

	vec2 dcell = floor(wp.xz * 8.0);
	c = mix(c, c * vec3(0.76, 0.72, 0.64), dirt * step(0.58, h(dcell + 3.0)));
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.05;
}
