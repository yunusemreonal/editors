shader_type canvas_item;
// Pictures scattered over the regions. INSTANCE_CUSTOM: picture index, province number (two parts of 1024), texture number + 32 * smooth.

uniform sampler2D atlas_sharp : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D atlas_smooth : source_color, filter_linear_mipmap, repeat_disable;
// Place of each picture in the atlas: position and size (0-1).
uniform sampler2D rects : filter_nearest, repeat_disable;
uniform sampler2D color_tex : filter_nearest, repeat_disable;
uniform float t_saturation = 1.0;
uniform vec3 t_tint = vec3(1.0);
uniform float t_tint_amount = 0.0;
uniform vec3 t_light = vec3(1.0);
uniform vec3 t_unknown = vec3(0.1);

varying vec2 local;
varying flat vec4 place;
varying flat float smooth_image;
varying flat float mist;

void vertex() {
	int id = int(INSTANCE_CUSTOM.y + 0.5) * 1024 + int(INSTANCE_CUSTOM.z + 0.5);
	int packed = int(INSTANCE_CUSTOM.w + 0.5);
	int info = int(texelFetch(color_tex, ivec2(id % 256, id / 256), 0).a * 255.0 + 0.5);
	int fog = (info / 64) % 4;
	local = UV;
	place = texelFetch(rects, ivec2(int(INSTANCE_CUSTOM.x + 0.5), 0), 0);
	smooth_image = float(packed / 32);
	mist = fog == 1 ? 1.0 : 0.0;
	// Pictures of an unexplored province, or one whose terrain just changed, are hidden.
	if (fog == 2 || info % 32 != packed % 32) VERTEX = vec2(0.0);
}

void fragment() {
	vec2 uv = place.xy + local * place.zw;
	vec4 color = smooth_image > 0.5 ? texture(atlas_smooth, uv) : texture(atlas_sharp, uv);
	color.rgb = mix(vec3(dot(color.rgb, vec3(0.3, 0.59, 0.11))), color.rgb, t_saturation);
	color.rgb = mix(color.rgb, t_tint, t_tint_amount * 0.6) * t_light;
	color.rgb = mix(color.rgb, mix(vec3(dot(color.rgb, vec3(0.3, 0.59, 0.11))), t_unknown, 0.55), mist);
	// A shrinking picture fades out so that it does not flicker from afar.
	float height = 1.0 / max(length(vec2(dFdx(local.y), dFdy(local.y))), 0.0001);
	color.a *= smoothstep(2.5, 6.0, height);
	COLOR = color;
}
