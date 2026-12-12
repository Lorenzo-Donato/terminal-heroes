shader_type canvas_item;
render_mode unshaded;

varying vec2 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec2 pixel = floor(mundo / 2.0) * 2.0;
	vec2 corrente = vec2(0.038, 0.092);
	vec2 retorno = vec2(-0.057, 0.036);
	float crista = sin(dot(pixel, corrente) - TIME * 0.72 + sin(pixel.x * 0.023 + TIME * 0.22));
	float ondulacao = sin(dot(pixel, retorno) + TIME * 0.48);
	float mar = (1.0 - smoothstep(0.19, 0.40, base.g)) * step(0.08, base.b - base.r);
	vec3 luz = vec3(0.025, 0.095, 0.124) * (smoothstep(0.65, 0.94, crista) * 0.58 + smoothstep(0.35, 0.97, ondulacao) * 0.33);
	COLOR = vec4(base.rgb + mar * luz, base.a);
}
