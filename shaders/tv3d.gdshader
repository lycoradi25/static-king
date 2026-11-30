shader_type spatial;
// 3D 방의 TV 유리 (14차): TV 속 화면 (SubViewport) 을 브라운관처럼. 빛을 받지 않고 스스로 빛남.
render_mode unshaded, cull_back;

uniform sampler2D screen_tex : filter_linear, source_color;
uniform float curve = 0.03;      // 가장자리 휘어짐
uniform float noise = 0.0;       // 지지직 (0 ~ 1)
uniform float glow = 0.0;        // 번쩍
uniform float power = 1.0;       // 꺼짐 0 ~ 켜짐 1

float rand(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	uv *= 1.0 + curve * dot(uv.yx, uv.yx);
	uv = uv * 0.5 + 0.5;
	vec3 c = vec3(0.0);
	if (uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0) {
		vec2 jit = vec2((rand(vec2(floor(uv.y * 120.0), TIME)) - 0.5) * 0.02 * noise, 0.0);
		c = texture(screen_tex, uv + jit).rgb;
		// 주사선
		c *= 0.86 + 0.14 * sin(uv.y * 480.0 * 3.14159);
		// 가장자리 어둡게
		vec2 v = uv * (1.0 - uv);
		c *= clamp(pow(v.x * v.y * 18.0, 0.22), 0.0, 1.0);
		c = mix(c, vec3(rand(uv * 300.0 + TIME)), noise * 0.55);
		c += vec3(1.0, 0.85, 0.6) * glow * 0.18;
	}
	ALBEDO = c * power * 1.15;
}
