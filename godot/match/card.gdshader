shader_type canvas_item;
// Rounds the card's corners and draws a thin edge, so stacked cards stay
// distinct. Turned solid black, it is also the shadow.

uniform float radius = 26.0;
uniform float edge_width = 5.0;
uniform vec2 size = vec2(512.0, 716.0);

void fragment() {
	vec2 q = abs((UV - 0.5) * size) - size * 0.5 + radius;
	float distance_to_edge = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	float edge = max(fwidth(distance_to_edge), 0.001);
	float rim = smoothstep(-edge_width - edge, -edge_width + edge, distance_to_edge);
	COLOR.rgb = mix(COLOR.rgb, vec3(0.42), rim * 0.55);
	COLOR.a *= 1.0 - smoothstep(-edge, edge, distance_to_edge);
}
