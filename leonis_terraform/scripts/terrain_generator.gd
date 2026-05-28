@tool
class_name EditorTerrainNode 
extends Node3D

## 3D Terrain Node for generating terrain meshes

@export_category("Terrain Configuration")
@export var height_map_texture : Texture2D
@export_range(512, 2048, 128) var cell_size : int = 1024
@export var max_height : float = 10
@export var clear_stored_meshes : bool
@export var enable_collision : bool = true
@export var seamless_cell : bool = true
var subdivision_steps : int

@export_category("Terrain Textures")
@export var splat_0 : splatResource
@export var enable_texture_variation : bool
@export var variation_texture : Texture2D

@export_category("Object Scattering")
@export var scatter_map : Texture2D
@export var scatter_objects : Array[PackedScene]
@export var _scatter_roots : ScatterResource

var _spawned_entities : Array

# Terrain Meshes for exporting
var lod_0_root : NavigationRegion3D
var _nav_mesh : NavigationMesh
var _terrain_lod_0_mesh : Mesh
var _terrain_lod_1_mesh : Mesh
var _terrain_lod_2_mesh : Mesh
var _terrain_lod_3_mesh : Mesh

# Terrain Mesh instances for instancing
var _terrain_lod_0 : MeshInstance3D
var _terrain_lod_1 : MeshInstance3D
var _terrain_lod_2 : MeshInstance3D
var _terrain_lod_3 : MeshInstance3D

var _terrain_material 		: ShaderMaterial
var _terrain_static_body 	: StaticBody3D

var _export_location = "res://content/terraform/"

# SplatMaps and color channels for edit mode
var _currentSplat	= 0
var _currentChannel = 0
var _active_colour : Color

var _brush_decal : Decal
var _brush_radius = 1

var _prev_position : Vector3

func _ready():
	await get_tree().process_frame
#	Only generate a mesh if the node has no children
	if _scatter_roots == null:
		_scatter_roots = ScatterResource.new()
	if get_child_count() == 0:
		generate_terrain_mesh()
	_add_scatter_roots()
	_preload_scatter_objects()

func _add_scatter_roots():
	for i in _scatter_roots.root_nodes:
		var scatter_root = ScatterNode3D.new()
		scatter_root.name = i
		add_child(scatter_root)

func _preload_scatter_objects():
	for j in _scatter_roots.spawned_objects:
		for i in j:
			var _s_obj = j[i]
			var _item = _s_obj[1].instantiate()
			_item.position = _s_obj[2]
			_item.scale = _s_obj[3]
			_item.rotation.y = _s_obj[4]
			get_node(_s_obj[0]).add_child(_item)

func _createBlankImage():
	var _img = Image.new().create(cell_size/4, cell_size/4, false, Image.FORMAT_RGBA8)
	_img.fill(Color.BLACK)
	return _img

func generateSplatMap(splatRes : splatResource):
	splatRes.splatMap = ImageTexture.create_from_image(_createBlankImage())
	
func generateScatterMap():
	scatter_map = ImageTexture.create_from_image(_createBlankImage())

func _handleSplatMaps():
	if splat_0 == null:
		splat_0 = splatResource.new()
	if splat_0 != null && splat_0.splatMap == null:
		generateSplatMap(splat_0)

# Starting function, I think?
# This one is called when the parent scene is loaded
# and when the user updates the terrain mesh
func generate_terrain_mesh():
	_remove_brush()
	subdivision_steps = cell_size/128
	if get_child_count() > 0:
		for child in get_children():
			if child is not ScatterNode3D and !clear_stored_meshes:
				child.free()
			else:
				child.free()
	if height_map_texture == null:
		height_map_texture = ImageTexture.create_from_image(_createBlankImage())
	if scatter_map == null:
		scatter_map = ImageTexture.create_from_image(_createBlankImage())
	_handleSplatMaps()
	_configure_material()
	_generate_terrain_meshses()
	_load_terrain_configs()
	_add_children()
	
func generate_collider():
	print("TODO")
	
func _add_children():
	lod_0_root = NavigationRegion3D.new()
	lod_0_root.add_child(_terrain_lod_0)
	add_child(lod_0_root)
	lod_0_root.owner = self
	add_child(_terrain_lod_1)
	_terrain_lod_1.owner = self
	add_child(_terrain_lod_2)
	_terrain_lod_2.owner = self
	add_child(_terrain_lod_3)
	_terrain_lod_3.owner = self

func generateNavigationMesh():
	if lod_0_root.navigation_mesh != null:
		lod_0_root.navigation_mesh.clear()
	_nav_mesh = NavigationMesh.new()
	_nav_mesh.agent_max_slope = 60
	_nav_mesh.cell_size = 0.5 * (cell_size / 512)
	_nav_mesh.cell_height = 0.25
	lod_0_root.navigation_mesh = _nav_mesh
	lod_0_root.bake_navigation_mesh()

func _updateSplatMaps():
	var _splats = {
		"splat_0":splat_0.splatMap,
	}
	for i in _splats:
		_terrain_material.set_shader_parameter(i, _splats[i])

# Function to update the terrain material without the whole mesh generation process
func _update_terrain_material():
	_configure_material()
	_terrain_lod_0.material_override = _terrain_material
	_terrain_lod_1.material_override = _terrain_material
	_terrain_lod_2.material_override = _terrain_material
	_terrain_lod_3.material_override = _terrain_material

# Sends over the textures and shader parameters onto the terrain material
func _configure_material():
	_terrain_material = ShaderMaterial.new()
	_terrain_material.shader = preload("res://addons/leonis_terraform/shaders/terrain_shader.gdshader")
#	Set a placeholder default texture when a cell is created/slot is null
	if splat_0.zeroTexture == null:
		var _placeholder_texture = preload("res://addons/leonis_terraform/resources/tex_terrain_blank.png")
		splat_0.zeroTexture = _placeholder_texture
	var _node_shader_params = {
		"splat_0":splat_0.splatMap,
#		------------------------------Splat_0 Textures------------------------------
		"splat_0_0":splat_0.zeroTexture, 	"splat_0_0_uv":splat_0.zeroUv,
		"splat_0_r":splat_0.redTexture, 	"splat_0_r_uv":splat_0.redUv,
		"splat_0_g":splat_0.greenTexture, 	"splat_0_g_uv":splat_0.greenUv,
		"splat_0_b":splat_0.blueTexture, 	"splat_0_b_uv":splat_0.blueUv,
#		------------------------------Normal Maps-----------------------------------
		"splat_0_0_normal":splat_0.zeroNormalMap,	"splat_0_r_normal":splat_0.redNormalMap,
		"splat_0_g_normal":splat_0.greenNormalMap,	"splat_0_b_normal":splat_0.blueNormalMap,
#		------------------------------Texture Noise---------------------------------
		"add_texture_variation" : enable_texture_variation, "variation_texture" : variation_texture
	}
	for i in _node_shader_params:
		_terrain_material.set_shader_parameter(i, _node_shader_params[i])

# Creates an array mesh using the heightmap texture to determine the height of each vertex
# Currently, this creates one large terrain cell, but will soon make split sections for smoother terrain sculpting
func _generate_lod_mesh(verts : int, height_map_tex : Texture2D) -> ArrayMesh:
	var arr_mesh : ArrayMesh = ArrayMesh.new()
	var surf = SurfaceTool.new()
	var original_img = height_map_tex.get_image()
	var final_y_coord
	surf.begin(Mesh.PRIMITIVE_TRIANGLES)
#	Note to self: For skirts, this will iterate from -1 to verts + 2. 
#	the indexing loop will then iterate to verts + 2 as well
#	Since there's a normals issue, the skirts will be ignored for now.
	for z in range(verts + 2):
		for x in range(verts + 1):
			var uv = Vector2(
				float(x) / verts,
				float(z) / verts
			)
			if z == -1: uv.y = 0
			if z == verts + 1: uv.y = verts
			var img_coords = Vector2(
				original_img.get_width() - 1, 
				original_img.get_height() - 1
			)
			var pix_coords = Vector2(
				clamp(int(uv.x * img_coords.x), 0.0, img_coords.x), 
				clamp(int(uv.y * img_coords.y), 0.0, img_coords.y)
			)
			var y = original_img.get_pixel(pix_coords.x, pix_coords.y).r * max_height * 4
			surf.set_uv(uv)
			var vert_vec3 = Vector3(
				(x * (cell_size / verts)),
				y,
				(z * (cell_size / verts))
			)
			if seamless_cell:
				if z == verts:
					vert_vec3.y = original_img.get_pixel(pix_coords.x, 0).r * max_height * 4
				if x == verts:
					vert_vec3.y = original_img.get_pixel(0, pix_coords.y).r * max_height * 4
				if x == verts and z == verts:
					vert_vec3.y = original_img.get_pixel(0, 0).r * max_height * 4
			var skirt_conditions = (z < 0 or z == verts + 1 or x < 0 or x == verts + 1)
			if skirt_conditions:
				vert_vec3.y = -10
				if z < 0:
					vert_vec3.z += cell_size/verts
				if z == verts + 1:
					vert_vec3.z -= cell_size/verts
				#if x < 0:
					#vert_vec3.x += cell_size/verts
				#if x > verts:
					#vert_vec3.x -= cell_size/verts
			surf.add_vertex(vert_vec3)

	for z in range(verts):
		for x in range(verts):
			var top_left = z * (verts+1) + x
			var top_right = top_left + 1
			var bottom_left = (z + 1) * (verts+1) + x
			var bottom_right = bottom_left + 1
			var _surf_vertices = [top_left, top_right, bottom_left, top_right, bottom_right, bottom_left]
			for i in _surf_vertices:
				surf.add_index(i)

	surf.generate_normals()
	arr_mesh = surf.commit()
	return arr_mesh

# This functions takes care of creating the array meshes for each LOD.
# The meshes will only be made if clear_stored_meshes is enabled, in which case nothing will happen
func _generate_terrain_meshses():
	if _terrain_lod_0_mesh == null or clear_stored_meshes:
		_terrain_lod_0_mesh = _generate_lod_mesh(256, height_map_texture)
	if _terrain_lod_1_mesh == null or clear_stored_meshes:
		_terrain_lod_1_mesh = _generate_lod_mesh(128, height_map_texture)
	if _terrain_lod_2_mesh == null or clear_stored_meshes:
		_terrain_lod_2_mesh = _generate_lod_mesh(64, height_map_texture)
	if _terrain_lod_3_mesh == null or clear_stored_meshes:
		_terrain_lod_3_mesh = _generate_lod_mesh(16, height_map_texture)

# This simply calls the functions to configure each LOD mesh
# Naming the nodes, setting the visibility ranges and the like
func _load_terrain_configs():
	_config_lod_0()
	_config_lod_1()
	_config_lod_2()
	_config_lod_3()

#------------------------------DRY------------------------------#
# For some reason, replacing this with 1 function with parameters messes up the whole thing 
# so repetition is important. Maybe having a LOD int parameter and a bunch of nested if statements will do...
func _config_lod_0():
	_terrain_lod_0 = MeshInstance3D.new()
	_terrain_lod_0.name = "TerrainCellLOD0"
	
	_terrain_lod_0.visibility_range_end = cell_size/2 + cell_size/4
	_terrain_lod_0.mesh = _terrain_lod_0_mesh
	_terrain_lod_0.set_layer_mask_value(2, true)
	_terrain_lod_0.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	if enable_collision:
		_terrain_lod_0.create_trimesh_collision()
		var _collider : StaticBody3D = _terrain_lod_0.get_node("TerrainCellLOD0_col")
		_collider.set_collision_mask_value(2, true)
		_collider.set_collision_layer_value(2, true)
	_terrain_lod_0.material_override = _terrain_material
	_terrain_static_body = _terrain_lod_0.get_child(0)

func _config_lod_1():
	_terrain_lod_1 = MeshInstance3D.new()
	_terrain_lod_1.name = "TerrainCellLOD1"
	_terrain_lod_1.visibility_range_begin = cell_size/2 + cell_size/4
	_terrain_lod_1.visibility_range_end = cell_size * 2
	_terrain_lod_1.mesh = _terrain_lod_1_mesh
	_terrain_lod_1.material_override = _terrain_material
	
func _config_lod_2():
	_terrain_lod_2 = MeshInstance3D.new()
	_terrain_lod_2.name = "TerrainCellLOD2"
	_terrain_lod_2.visibility_range_begin = cell_size * 2
	_terrain_lod_2.visibility_range_end = cell_size * 3
	_terrain_lod_2.mesh = _terrain_lod_2_mesh
	_terrain_lod_2.material_override = _terrain_material

func _config_lod_3():
	_terrain_lod_3 = MeshInstance3D.new()
	_terrain_lod_3.name = "TerrainCellLOD3"
	_terrain_lod_3.visibility_range_begin = cell_size * 3
	_terrain_lod_3.visibility_range_end = cell_size * 6
	_terrain_lod_3.mesh = _terrain_lod_3_mesh
	_terrain_lod_3.material_override = _terrain_material
#---------------------------------------------------------------#

# This just creates a seperate scene for the terrain cell (LOD0 only)
# Since there isn't a function to do it via script (I think...), exporting to .glb will need to be done manually
# (Scene -> Export As... -> glTF 2.0 Scene...)
func export_terrain_mesh():
	var _export_mesh_instance = MeshInstance3D.new()
	_export_mesh_instance.name = "ExportedTerraformCell"
	_export_mesh_instance.mesh = _terrain_lod_0_mesh
	var _temp_export_scene = PackedScene.new()
	var _scene = _temp_export_scene.pack(_export_mesh_instance)
	if _scene == OK:
		print("Scene setup complete!")
		var _location = "res://content/terraform/"+ name +"_export.tscn"
#		TODO: Validate save location before saving
		var err = ResourceSaver.save(_temp_export_scene, _location)
		if err == OK:
			print("Scene exported successfully!")
		else:
			print(err)

func _configure_terrain_brush():
	_brush_decal = Decal.new()
	_brush_decal.texture_albedo = preload("res://addons/leonis_terraform/resources/terrain_brush.png")
	_brush_decal.modulate = Color(1, 1, 1, 0.8)
	_brush_decal.size = Vector3(_brush_radius*10, 20, _brush_radius*10)
	_brush_decal.cull_mask = 2
	_brush_decal.name = "terrainBrush"

func setTerrainBrushRadius(new_radius : int):
	_brush_radius = new_radius
	_brush_decal.size = Vector3(_brush_radius*10, 20, _brush_radius*10)

func _remove_brush():
	for i in get_children():
			if i.name == "terrainBrush":
				i.queue_free()

func _edit_splatmap(edit_active:bool, brush_scale : int):
	_brush_radius = brush_scale
	if edit_active:
	#	Ensure SplatMaps exist before editing
		_handleSplatMaps()
		_remove_brush()
		_configure_terrain_brush()
		add_child(_brush_decal)
	else:
		_remove_brush()

func _scatter_object(scatter_active:bool, object_id : int):
	_brush_radius = 1
	if scatter_active:
		_remove_brush()
		_configure_terrain_brush()
		add_child(_brush_decal)
		if scatter_objects.size() > 0:
			var selected_obj = wrap(object_id, 0, scatter_objects.size())
	else:
		_remove_brush()

func handleBrushPosition(mouse_position:Vector3):
	_brush_decal.position = mouse_position

func _place_object(mouse_position:Vector3, delete_mode:bool, draw_mode:bool, object_id:int):
	var _brush_offset = _brush_radius*5
	if delete_mode and draw_mode:
		_remove_scattered_object(wrap(object_id, 0, scatter_objects.size()), mouse_position)
	elif scatter_objects.size() > 0 and draw_mode:
		if _prev_position == mouse_position:
			return
		else:
			_prev_position = mouse_position
		var _obj_id = wrap(object_id, 0, scatter_objects.size())
		var _node_relative_position = Vector3(
			clamp(mouse_position.x, position.x + _brush_offset, (position.x + cell_size) - _brush_offset),
			mouse_position.y,
			clamp(mouse_position.z, position.z + _brush_offset, (position.z + cell_size) - _brush_offset)
		)
		handleBrushPosition(_node_relative_position)
		if !get_node(str(_obj_id)):
			var scatter_root = ScatterNode3D.new()
			scatter_root.name = str(_obj_id)
			add_child(scatter_root)
			_scatter_roots.root_nodes.append(scatter_root.name)
			_add_object(_obj_id, mouse_position)
		else:
			_add_object(_obj_id, mouse_position)

func _add_object(obj_id:int, spawn_position:Vector3):
	var object_scene = scatter_objects[obj_id].instantiate()
	get_node(str(obj_id)).add_child(object_scene)
	object_scene.position = spawn_position
	var _rs = randf_range(1.0, 2.4)
	object_scene.scale = Vector3(_rs, _rs, _rs)
	var _rr = randf_range(0, 360)
	object_scene.rotation.y = deg_to_rad(_rr)
	_scatter_roots.spawned_objects.append({_scatter_roots.spawned_objects.size():[str(obj_id), scatter_objects[obj_id], object_scene.position, object_scene.scale, object_scene.rotation.y]})

func _remove_scattered_object(obj_id:int, erase_position:Vector3):
	for i in get_node(str(obj_id)).get_children():
		for x in range(erase_position.x - _brush_radius * 5, erase_position.x + _brush_radius * 5):
			for y in range(erase_position.z - _brush_radius * 5, erase_position.z + _brush_radius * 5):
				var _in_range_x = (i.global_position.x <= erase_position.x + _brush_radius * 5) and (i.global_position.x >= erase_position.x - _brush_radius * 5)
				var _in_range_z = (i.global_position.z <= erase_position.z + _brush_radius * 5) and (i.global_position.z >= erase_position.z - _brush_radius * 5)
				if _in_range_x and _in_range_z:
					i.queue_free()
	for j in _scatter_roots.spawned_objects:
		for i in j:
			var _target = j[i]
			var _irx = (_target[2].x <= erase_position.x + _brush_radius * 5) and (_target[2].x >= erase_position.x - _brush_radius * 5)
			var _irz = (_target[2].z <= erase_position.z + _brush_radius * 5) and (_target[2].z >= erase_position.z - _brush_radius * 5)
			if _irx and _irz:
				_scatter_roots.spawned_objects.erase(j)

func _paint_texture(mouse_position:Vector3, erase_mode : bool, draw_mode : bool, brush_scale : int, brush_strength : float):
#	Ensure SplatMaps exist before editing
	_handleSplatMaps()
	_brush_radius = brush_scale
	var _brush_offset = _brush_radius*5
	var _node_relative_position = Vector3(
		clamp(mouse_position.x, position.x + _brush_offset, (position.x + cell_size) - _brush_offset),
		mouse_position.y,
		clamp(mouse_position.z, position.z + _brush_offset, (position.z + cell_size) - _brush_offset)
	)
	handleBrushPosition(_node_relative_position)
	var _selected_colour : Color
	if draw_mode:
		var _splatMaps = {0:splat_0}
		var uv_coords = Vector2((mouse_position.x - position.x)/cell_size, (mouse_position.z - position.z)/cell_size)
		var splat_coords = Vector2(uv_coords.x * (cell_size/4), uv_coords.y * (cell_size/4))
		var active_splat : splatResource = _splatMaps[_currentSplat]
		var img = active_splat.splatMap.get_image()
		var new_img = img.duplicate()
		_brush_decal.modulate.a = 0.6
		_selected_colour = Color.BLACK if erase_mode else _active_colour
		_selected_colour *= brush_strength
		_selected_colour.a = 1.0
		
		if _brush_radius == 1:
			new_img.set_pixel(splat_coords.x, splat_coords.y, _selected_colour)
		else:
			for ix in range(-_brush_radius, _brush_radius+1):
				for iy in range(-_brush_radius, _brush_radius+1):
					if (ix * ix) + (iy * iy) <= _brush_radius * _brush_radius:
						var _paint_coords = Vector2(
							clamp(splat_coords.x + ix, 0.0, splat_0.splatMap.get_width()-1),
							clamp(splat_coords.y + iy, 0.0, splat_0.splatMap.get_height() - 1)
						)
						new_img.set_pixel(_paint_coords.x, _paint_coords.y, _selected_colour)
		active_splat.splatMap = ImageTexture.new().create_from_image(new_img)
		_updateSplatMaps()
	else:
		_brush_decal.modulate.a = 0.8
	_brush_decal.visible = false if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else true

# This sets the colour to apply on the splatmap
# TODO: Add a strength parameter
func _setCurrentChannel(new_channel:int):
	var _colourChannels = {0:Color.RED, 1:Color.GREEN, 2:Color.BLUE}
	_currentChannel = new_channel
	_active_colour = _colourChannels[_currentChannel]

# This function will be for handling more than 4 terrain textures
# For now, it'll just be one splat with RGB values
func _setCurrentSplat(new_splat:int):
	var _splatMaps = {0:splat_0}
	_currentSplat = new_splat

func scatter_foliage():
	var foliage_multimesh : MultiMeshInstance3D = MultiMeshInstance3D.new()
	foliage_multimesh.multimesh = MultiMesh.new()
	foliage_multimesh.multimesh.mesh = SphereMesh.new()
	foliage_multimesh.multimesh.instance_count = 200
