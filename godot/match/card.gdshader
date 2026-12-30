shader_type canvas_item;
// Smooths the sides of tilted cards. Turned solid black, it is also the shadow.

uniform vec2 size = vec2(512.0, 716.0);

void fragment() {
	vec2 q = abs((UV - 0.5) * size) - size * 0.5;
	float distance_to_edge = max(q.x, q.y);
	float edge = max(fwidth(distance_to_edge), 0.001);
	COLOR.a *= 1.0 - smoothstep(-edge, edge, distance_to_edge);
}
