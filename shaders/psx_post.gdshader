shader_type canvas_item;
// 방 전체 화면 효과 (12-01 사용자 "전반적으로 클로버? 그거 느낌나게 쉐이더같은 가도 해봐"):
// 오래된 게임기 느낌 = 낮은 해상도 (큰 점) · 4x4 점 무늬 (디더) 로 색 줄이기 · 가장자리 어둡게 · 필름 잡티.
// 글을 읽어야 하는 시선 (TV · 단말기) 에서는 room3d.gd 가 pixel 을 1 로 낮춤.
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float pixel = 3.0;        // 점 크기 (화면 픽셀)
uniform float levels = 20.0;      // 색 단계 (낮을수록 거칠게)
uniform float dither = 1.0;       // 점 무늬 세기
uniform float vignette = 0.55;    // 가장자리 어둡게
uniform float grain = 0.05;       // 잡티
uniform float warm = 0.06;        // 따뜻한 색 (빨강 · 노랑 쪽)
uniform float contrast = 1.12;

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int i = x + y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return m[i] / 16.0 - 0.5;
}

float rand(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 cell = floor(SCREEN_UV * res / pixel);
	vec2 uv = (cell + 0.5) * pixel / res;
	vec3 c = texture(screen_tex, uv).rgb;
	// 대비 · 따뜻한 색
	c = (c - 0.5) * contrast + 0.5;
	c += vec3(warm, warm * 0.4, -warm * 0.6) * (1.0 - c);
	// 점 무늬로 색 줄이기
	c = floor(c * levels + 0.5 + bayer4(cell) * dither) / levels;
	// 가장자리
	vec2 v = SCREEN_UV - 0.5;
	c *= 1.0 - vignette * smoothstep(0.25, 0.8, length(v * vec2(1.0, 0.85)));
	// 잡티
	c += (rand(cell + fract(TIME * 7.0) * 61.0) - 0.5) * grain;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
