class_name Prop
# Places one of the models in models/rescue/ at a chosen size, standing on `at`
# and centred on it, whatever scale and origin it was exported with.

static func _to(node: Node3D, child: Node3D) -> Transform3D:
	var t := child.transform
	var up := child.get_parent()
	while up != node and up is Node3D:
		t = up.transform * t
		up = up.get_parent()
	return t

static func bounds(node: Node3D) -> AABB:
	var box := AABB()
	var any := false
	# A rigged model is as big as its skeleton, whatever units its mesh is in.
	for skeleton: Skeleton3D in node.find_children("*", "Skeleton3D", true, false):
		var t := _to(node, skeleton)
		for i in skeleton.get_bone_count():
			var p := t * skeleton.get_bone_global_rest(i).origin
			box = box.expand(p) if any else AABB(p, Vector3.ZERO)
			any = true
	if any:
		return box
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
		var b := (mesh.transform if mesh == node else _to(node, mesh)) * mesh.get_aabb()
		box = box.merge(b) if any else b
		any = true
	return box

# `size` is the height, or with `by_length` the longest side.
static func place(root: Node3D, id: String, at: Vector3, size: float, yaw := 0.0, by_length := false) -> Node3D:
	var holder := Node3D.new()
	holder.name = id
	holder.add_to_group("prop", true)
	var model: Node3D = load("res://models/rescue/%s.glb" % id).instantiate()
	holder.add_child(model)
	var box := bounds(model)
	var span := box.get_longest_axis_size() if by_length else box.size.y
	var k := size / maxf(span, 0.0001)
	model.scale *= k
	model.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * k + model.position * k
	holder.position = at
	holder.rotation.y = yaw
	root.add_child(holder)
	LevelBuilder.retro(holder)
	return holder

# One material over the whole model: for the meshes that came without textures.
static func paint(holder: Node3D, material: Material) -> void:
	for mesh: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = material

# Darkens the model's own textures, or cuts out their transparent parts.
static func tint(holder: Node3D, shade: float, cutout := false) -> void:
	for mesh: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var m: Material = mesh.get_active_material(i)
			if m is ShaderMaterial:
				var own: ShaderMaterial = m.duplicate()
				own.set_shader_parameter("albedo", Color(shade, shade, shade))
				own.set_shader_parameter("cutout", cutout)
				mesh.set_surface_override_material(i, own)
