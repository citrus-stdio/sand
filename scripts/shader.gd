extends Node2D

@onready var texture_rect = $TextureRect

const width = 256
const height = 256

var rd: RenderingDevice
var shader: RID
var pipeline: RID

var texture_a: RID
var texture_b: RID
var uniform_set_a: RID
var uniform_set_b: RID

var frame_flip = false

func _ready():
	rd = RenderingServer.get_rendering_device()
	if not rd:
		set_process(false)
		print("compute shaders not supported")
		return
	
	# load + compiling compute shader	
	var shader_file = load("res://scripts/compute_shader.glsl")
	var shader_spirv= shader_file.get_spirv()
	shader = rd.shader_create_from_spirv(shader_spirv)
	pipeline = rd.compute_pipeline_create(shader)
	
	# inital data grid using a godot image
	var image_data = Image.create(width,height,false,Image.FORMAT_RGBAF)
	
	# Spawn a block of Sand (ID: 1.0)
	for y in range(20, 60):
		for x in range(100, 140):
			image_data.set_pixel(x, y, Color(1.0, 0.0, 0.0, 1.0)) # R=1.0 (Sand), G=0.0 (Velocity)

	# Spawn a block of Water (ID: 2.0)
	for y in range(20, 60):
		for x in range(150, 190):
			image_data.set_pixel(x, y, Color(2.0, 0.0, 0.0, 1.0)) # R=2.0 (Water), G=0.0 (Velocity)
	
	print(image_data)
	# initialize gpu textures
	texture_a = _create_gpu_texture(image_data.get_data())
	texture_b = _create_gpu_texture(image_data.get_data())
	
	# create uniform data sets for threading
	uniform_set_a = _create_uniform_set(texture_a,texture_b) # frame a - read a write b
	uniform_set_b = _create_uniform_set(texture_b,texture_a) # frame b - read b write a
	
	print("Uniform Set A Valid: ", uniform_set_a.is_valid())
	print("Uniform Set B Valid: ", uniform_set_b.is_valid())
	
	var rd_texture = Texture2DRD.new()
	rd_texture.texture_rd_rid = texture_a
	texture_rect.texture = rd_texture
	
func _process(_delta):
	_run_simulation_step()

func _run_simulation_step():
	var active_set = uniform_set_b if frame_flip else uniform_set_a
	var current_output_texture = texture_b if frame_flip else texture_a
	var historical_texture = texture_a if frame_flip else texture_b
	
	if texture_rect.texture is Texture2DRD:
		(texture_rect.texture as Texture2DRD).texture_rd_rid = historical_texture
	
	# clear upcoming write texture
	rd.texture_clear(current_output_texture, Color(0.0, 0.0, 0.0, 0.0),0,1,0,1)
	
	var compute_list = rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(compute_list,pipeline)
	rd.compute_list_bind_uniform_set(compute_list, active_set,0)
	
	var x_groups = ceili(width/8.0)
	var y_groups = ceili(height/8.0)
	rd.compute_list_dispatch(compute_list,x_groups,y_groups,1)
	rd.compute_list_end()

	# flip frame_flip variable
	frame_flip = not frame_flip
	
func _create_gpu_texture(data: PackedByteArray) -> RID:
	var fmt = RDTextureFormat.new()
	fmt.width = width
	fmt.height = height
	fmt.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
	fmt.usage_bits = (
		RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT | 
		RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | 
		RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | 
		RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT |
		RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	)
	
	var view = RDTextureView.new()
	
	var tex_rid = rd.texture_create(fmt,view,[])
	print(tex_rid)
	if tex_rid.is_valid():
		rd.texture_update(tex_rid,0,data)
	else:
		print("gpu texture allocation failed")
	
	return tex_rid
	
func _create_uniform_set(read_tex: RID, write_tex: RID) -> RID:
	var uniform_read = RDUniform.new()
	uniform_read.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	uniform_read.binding = 0
	uniform_read.add_id(read_tex)
	
	var uniform_write = RDUniform.new()
	uniform_write.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	uniform_write.binding = 1
	uniform_write.add_id(write_tex)
	
	return rd.uniform_set_create([uniform_read,uniform_write],shader,0)
	
# clean up clean up everbody everywhere clean up clean up everybody do your share
func _notification(what):
	# if this node is gonna be obliterated...
	if what == NOTIFICATION_PREDELETE:
		if rd:
			rd.free_rid(shader)
			rd.free_rid(texture_a)
			rd.free_rid(texture_b)
