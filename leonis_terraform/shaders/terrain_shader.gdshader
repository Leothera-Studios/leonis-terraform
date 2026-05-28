shader_type spatial;

//Splat_0
uniform sampler2D splat_0;

uniform sampler2D splat_0_0;
uniform sampler2D splat_0_0_normal;
uniform vec2 splat_0_0_uv;

uniform sampler2D splat_0_r;
uniform sampler2D splat_0_r_normal;
uniform vec2 splat_0_r_uv;

uniform sampler2D splat_0_g;
uniform sampler2D splat_0_g_normal;
uniform vec2 splat_0_g_uv;

uniform sampler2D splat_0_b;
uniform sampler2D splat_0_b_normal;
uniform vec2 splat_0_b_uv;

uniform bool add_texture_variation;
uniform sampler2D variation_texture;

// Mix variables
varying vec3 mix_0_1;
varying vec3 mix_0_2;
varying vec3 mix_0_3;

varying vec3 norm_mix_0_1;
varying vec3 norm_mix_0_2;
varying vec3 norm_mix_0_3;

varying vec2 main_uv;
varying float normal_y;
varying float vert_y;

void vertex(){
	normal_y = NORMAL.y;
	vert_y = VERTEX.y;
}


void fragment() {
	vec3 splat_tex_0 = texture(splat_0, UV).rgb;

//	Splat 0
	vec3 tex_0 = texture(splat_0_0, UV * splat_0_0_uv * 100.0).rgb;
	vec3 tex_1 = texture(splat_0_r, UV * splat_0_r_uv * 100.0).rgb;
	vec3 tex_2 = texture(splat_0_g, UV * splat_0_g_uv * 100.0).rgb;
	vec3 tex_3 = texture(splat_0_b, UV * splat_0_b_uv * 100.0).rgb;
	vec3 tex_variation = texture(variation_texture, UV).rgb;

	vec3 norm_0 = texture(splat_0_0_normal, UV * splat_0_0_uv * 100.0).rgb;
	vec3 norm_1 = texture(splat_0_r_normal, UV * splat_0_r_uv * 100.0).rgb;
	vec3 norm_2 = texture(splat_0_g_normal, UV * splat_0_g_uv * 100.0).rgb;
	vec3 norm_3 = texture(splat_0_b_normal, UV * splat_0_b_uv * 100.0).rgb;

	mix_0_1 = mix(tex_0, tex_1, splat_tex_0.r);
	mix_0_2 = mix(mix_0_1, tex_2, splat_tex_0.g);
	mix_0_3 = mix(mix_0_2, tex_3, splat_tex_0.b);

	norm_mix_0_1 = mix(norm_0, norm_1, splat_tex_0.r);
	norm_mix_0_2 = mix(norm_mix_0_1, norm_2, splat_tex_0.g);
	norm_mix_0_3 = mix(norm_mix_0_2, norm_3, splat_tex_0.b);

	ALBEDO = add_texture_variation ? mix_0_3 * tex_variation : mix_0_3;
	NORMAL_MAP = norm_mix_0_3;
	//NORMAL_MAP_DEPTH = 1.0;
	SPECULAR = 0.0;
	METALLIC = 1.0;
	ROUGHNESS = 1.0;
}
