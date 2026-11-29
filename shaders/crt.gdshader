shader_type canvas_item;
// 브라운관 화면: 휘어짐 · 주사선 · 색 어긋남 · 번짐 · 지지직 · 깜빡임.
// 입력 좌표를 화면 속 좌표로 바꾸는 식은 scripts/view/room.gd screen_to_content() 와 같아야 한다.
uniform float curve = 0.025;
uniform float noise_amt = 0.0;      // 0 ~ 1 (지지직)
uniform float aberr = 0.45;          // 색 어긋남 (화소)
uniform float scan = 0.08;          // 주사선 세기
uniform float glow = 0.18;          // 번짐
uniform float bright = 1.0;
uniform vec2 res = vec2(640.0, 480.0);
uniform float roll = 0.0;           // 0 ~ 1 세로 흔들림

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

vec2 distort(vec2 uv) {
	vec2 c = uv - 0.5;
	float r2 = dot(c, c);
	return 0.5 + c * (1.0 + curve * r2 * 4.0) / (1.0 + curve);
}


void fragment() {
	vec2 uv = distort(UV);
	uv.y = fract(uv.y + roll * sin(TIME * 30.0) * 0.01);
	uv.x += noise_amt * (hash(vec2(floor(uv.y * 120.0), floor(TIME * 24.0))) - 0.5) * 0.03;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
		vec2 px = vec2(aberr / res.x, 0.0);
		vec3 col = vec3(texture(TEXTURE, uv + px).r, texture(TEXTURE, uv).g, texture(TEXTURE, uv - px).b);
		// 번짐: 이웃을 조금 더함
		vec2 o = 1.6 / res;
		vec3 blur = (texture(TEXTURE, uv + vec2(o.x, 0.0)).rgb + texture(TEXTURE, uv - vec2(o.x, 0.0)).rgb
			+ texture(TEXTURE, uv + vec2(0.0, o.y)).rgb + texture(TEXTURE, uv - vec2(0.0, o.y)).rgb
			+ texture(TEXTURE, uv + o * 2.0).rgb + texture(TEXTURE, uv - o * 2.0).rgb) / 6.0;
		col += blur * blur * glow;
		// 주사선
		float s = 0.5 + 0.5 * sin(FRAGCOORD.y * 3.14159 * 0.66);
		col *= 1.0 - scan * s;
		// 형광 점 (세로 줄무늬)
		float m = mod(FRAGCOORD.x, 3.0);
		col *= vec3(m < 1.0 ? 1.02 : 0.98, (m >= 1.0 && m < 2.0) ? 1.02 : 0.98, m >= 2.0 ? 1.02 : 0.98);
		// 지지직
		float n = hash(uv * res + vec2(TIME * 61.0, TIME * 17.0));
		col = mix(col, vec3(n), clamp(noise_amt, 0.0, 1.0) * 0.85);
		col += (n - 0.5) * 0.015;
		// 천천히 내려가는 밝은 띠 + 깜빡임
		col *= 1.0 + 0.015 * sin(uv.y * 6.0 - TIME * 1.7) + 0.005 * sin(TIME * 53.0);
		// 가장자리 어둡게
		vec2 c = UV - 0.5;
		col *= mix(1.0, smoothstep(0.85, 0.35, length(c * vec2(1.0, 1.15))), 0.5);
		COLOR = vec4(col * bright, 1.0);
	}
}
