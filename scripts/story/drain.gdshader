shader_type canvas_item;
// Fades the picture behind it toward grey (used when the old memory loses its color).

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 grey = vec3(g) * vec3(0.96, 0.94, 0.9);
	COLOR = vec4(mix(c, grey, amount), 1.0);
}
