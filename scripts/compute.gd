extends Node

var rd := RenderingServer.get_rendering_device()

var shader_file := preload("res://compute_shader.glsl")

var shader := rd.shader_create_from_spirv(shader_file.get_spirv())

var pipeline := rd.compute_pipeline_create(shader)
