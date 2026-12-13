shader_type canvas_item;
// Paints a car: the mask's white areas take the tint (shading from the base art is kept),
// everything else (glass, tires, chrome) stays as drawn.

uniform sampler2D mask : filter_linear;
uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec4 m = texture(mask, UV);
	float amount = m.a * m.r;
	COLOR = vec4(mix(base.rgb, base.rgb * tint.rgb, amount) * COLOR.rgb, base.a * COLOR.a);
}
