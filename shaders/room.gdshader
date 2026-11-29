shader_type canvas_item;
// 어두운 방: 벽 (낡은 벽지) · 책상 (나뭇결) · 위쪽 전등 · TV 가 벽 · 책상에 비치는 빛 · 필름 잡음.
uniform vec2 size = vec2(1280.0, 720.0);
uniform vec2 tv_center = vec2(640.0, 330.0);
uniform vec3 tv_light = vec3(0.35, 0.75, 0.65);
uniform float tv_power = 1.0;       // 화면 밝기에 따라 (지지직 · 이김 때 올라감)
uniform float desk_y = 0.80;        // 책상 윗변 (화면 높이 비율)
uniform float lamp = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	float a = hash(i), b = hash(i + vec2(1, 0)), c = hash(i + vec2(0, 1)), d = hash(i + vec2(1, 1));
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void fragment() {
	vec2 p = UV * size;
	float aspect = size.x / size.y;
	vec3 col;
	if (UV.y < desk_y) {
		// 벽지: 세로 줄무늬 + 얼룩
		float stripe = 0.5 + 0.5 * sin(p.x * 0.11);
		float stain = vnoise(p * 0.012) * 0.6 + vnoise(p * 0.05) * 0.4;
		col = mix(vec3(0.075, 0.085, 0.07), vec3(0.11, 0.115, 0.085), stripe * 0.35 + stain * 0.5);
		// 벽 아래 걸레받이
		float base = smoothstep(desk_y - 0.035, desk_y - 0.03, UV.y);
		col = mix(col, vec3(0.05, 0.04, 0.03), base);
	} else {
		// 책상: 나뭇결
		float gy = (UV.y - desk_y) / (1.0 - desk_y);
		float grain = sin(p.x * 0.02 + vnoise(vec2(p.x * 0.004, p.y * 0.08)) * 9.0) * 0.5 + 0.5;
		col = mix(vec3(0.16, 0.09, 0.05), vec3(0.24, 0.14, 0.075), grain);
		col *= 0.75 + 0.35 * vnoise(p * vec2(0.01, 0.2));
		col *= 1.0 - gy * 0.45;
		// 책상 앞 모서리 빛
		col += vec3(0.08, 0.05, 0.03) * smoothstep(0.012, 0.0, abs(UV.y - desk_y - 0.006));
	}
	// 위쪽 전등 (따뜻한 빛)
	vec2 lp = vec2(0.5 * aspect, -0.25);
	float ld = length(vec2(UV.x * aspect, UV.y) - lp);
	col += vec3(0.55, 0.38, 0.2) * lamp * 0.30 * exp(-ld * 1.8);
	// TV 빛 (벽 · 책상에 번짐)
	float td = length((p - tv_center) / size.y);
	col += tv_light * tv_power * 0.40 * exp(-td * 2.6);
	// TV 아래 책상에 비치는 빛
	if (UV.y > desk_y) {
		float rx = abs(p.x - tv_center.x) / size.y;
		col += tv_light * tv_power * 0.18 * exp(-rx * 4.0) * exp(-(UV.y - desk_y) * 7.0);
	}
	// 필름 잡음 · 가장자리 어둡게
	col += (hash(p + vec2(TIME * 37.0, TIME * 11.0)) - 0.5) * 0.035;
	vec2 c = UV - 0.5;
	col *= smoothstep(0.95, 0.3, length(c * vec2(1.0, 1.25)));
	COLOR = vec4(col, 1.0);
}
