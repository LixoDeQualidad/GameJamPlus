shader_type canvas_item;

uniform float blur : hint_range(0.0, 1.0) = 1.0;
uniform float raio_max = 14.0;   // intensidade máxima do borrão, em pixels

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * blur * raio_max;
	vec4 soma = vec4(0.0);
	float total = 0.0;

	for (int x = -3; x <= 3; x++) {
		for (int y = -3; y <= 3; y++) {
			vec2 off = vec2(float(x), float(y)) / 3.0;
			float peso = 1.0 - 0.5 * length(off);
			vec4 c = texture(TEXTURE, UV + off * px);
			soma += vec4(c.rgb * c.a, c.a) * peso;
			total += peso;
		}
	}

	float alfa = soma.a / total;
	vec3 cor = soma.rgb / max(soma.a, 0.0001);
	COLOR = vec4(cor, alfa);
}

//void light() {
//	// Called for every pixel for every light affecting the CanvasItem.
//	// Uncomment to replace the default light processing function with this one.
//}
