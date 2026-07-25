shader_type canvas_item;

void fragment() {
	vec4 data = texture(TEXTURE, UV);
	float type = data.r; // access red channel for material id
	
	if (type > 1.5) {
		COLOR = vec4(0.2,0.5,1,1);	
	} else if (type > 0.5) {
		COLOR = vec4(0.9,0.8,0.5,1);
	} else {
		COLOR = vec4(0.0,0.0,0.0,1.0);
	}
}