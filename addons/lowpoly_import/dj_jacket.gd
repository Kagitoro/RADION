@tool
extends RefCounted
## Refit the underside of the two DJ_Game sleeves in their authored T-pose.
## Run on import, before Godot generates LODs, shadow meshes and FP arm copies.

const JACKET_MATERIAL := &"tripo_material_7b170dcc-aea7-4ca5-ad7e-1467bd254f80"

static func fit(scene: Node) -> void:
	for part in scene.find_children("*","ImporterMeshInstance3D",true,false):
		var mesh: ImporterMesh = part.get_mesh()
		var skin: Skin = part.get_skin()
		if mesh == null or skin == null:
			continue
		for i in mesh.get_surface_count():
			var material := mesh.get_surface_material(i)
			if material != null and material.resource_name == JACKET_MATERIAL:
				part.set_mesh(with_sleeves(mesh,i,skin))
				return

static func with_sleeves(source: ImporterMesh, jacket: int, skin: Skin) -> ImporterMesh:
	var binds := {}
	for i in skin.get_bind_count():
		binds[String(skin.get_bind_name(i))] = i
	if not binds.has_all(["LeftArm","RightArm","LeftForeArm","RightForeArm","Spine"]):
		return source
	var result := ImporterMesh.new()
	result.resource_name = source.resource_name
	result.set_blend_shape_mode(source.get_blend_shape_mode())
	for i in source.get_blend_shape_count():
		result.add_blend_shape(source.get_blend_shape_name(i))
	for i in source.get_surface_count():
		var arrays := source.get_surface_arrays(i)
		if i == jacket:
			refit(arrays,binds)
		var morphs := []
		for shape in source.get_blend_shape_count():
			morphs.append(source.get_surface_blend_shape_arrays(i,shape))
		if i == jacket:
			fit_profile(arrays)
			# The imported DJ morphs store absolute vertex positions, including
			# the jacket. A blink must not blend back to the original sleeves.
			if source.get_blend_shape_mode() == Mesh.BLEND_SHAPE_MODE_NORMALIZED:
				for morph: Array in morphs:
					fit_profile(morph)
		var lods := {}
		for lod in source.get_surface_lod_count(i):
			lods[source.get_surface_lod_size(i,lod)] = source.get_surface_lod_indices(i,lod)
		result.add_surface(source.get_surface_primitive_type(i),arrays,morphs,lods,source.get_surface_material(i),source.get_surface_name(i),source.get_surface_format(i))
	return result

## T-pose coordinates in metres. The scanned underarm hangs up to 20 cm
## below the shoulder axis; that slack folds through the pockets in the gait.
static func sleeve_lift(x: float, y: float) -> float:
	var span := smoothstep(0.156, 0.265, absf(x)) * (1.0 - smoothstep(0.45, 0.71, absf(x)))
	var height := smoothstep(1.06, 1.22, y) * (1.0 - smoothstep(1.49, 1.54, y))
	return span * height * (0.080 + 0.54 * (1.40 - y))

static func fit_profile(arrays: Array) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	const STEP := 0.0001
	for i in points.size():
		var p := points[i]
		var lift := sleeve_lift(p.x, p.y)
		if lift == 0.0:
			continue
		points[i].y += lift
		# Transform the tangent along the fitted surface and its normal by
		# the inverse transpose. Preserve authored seams and tangent handedness.
		var dx := (sleeve_lift(p.x + STEP, p.y) - sleeve_lift(p.x - STEP, p.y)) / (2.0 * STEP)
		var dy := 1.0 + (sleeve_lift(p.x, p.y + STEP) - sleeve_lift(p.x, p.y - STEP)) / (2.0 * STEP)
		var n := normals[i]
		n.y /= dy
		normals[i] = Vector3(n.x - dx * n.y, n.y, n.z).normalized()
		if not tangents.is_empty():
			var k := i * 4
			var t := Vector3(tangents[k], dx * tangents[k] + dy * tangents[k + 1], tangents[k + 2]).normalized()
			tangents[k] = t.x
			tangents[k + 1] = t.y
			tangents[k + 2] = t.z
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	if not tangents.is_empty():
		arrays[Mesh.ARRAY_TANGENT] = tangents

static func refit(arrays: Array, binds: Dictionary) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	if bones.size() != vertices.size()*4:
		return
	for i in vertices.size():
		var p := vertices[i]
		var x := absf(p.x)
		var mix := smoothstep(.125,.19,x)*(1.0-smoothstep(.52,.60,x))*smoothstep(1.07,1.16,p.y)*(1.0-smoothstep(1.38,1.44,p.y))
		if mix <= 0:
			continue
		# Ease through the armpit at the chest, then through the elbow at x=.47 m.
		var side := "Left" if p.x > 0 else "Right"
		var height := smoothstep(1.15,1.41,p.y)
		var arm := smoothstep(lerpf(.21,.132,height),lerpf(.39,.26,height),x)
		var forearm := smoothstep(.407,.525,x)
		var fitted := {
			binds.Spine: mix*(1.0-arm),
			binds[side+"Arm"]: mix*arm*(1.0-forearm),
			binds[side+"ForeArm"]: mix*arm*forearm,
		}
		var offset := i*4
		for j in 4:
			var bone := bones[offset+j]
			fitted[bone] = fitted.get(bone,0.0)+(1.0-mix)*weights[offset+j]
		var ranked := fitted.keys()
		ranked.sort_custom(func(a,b): return fitted[a]>fitted[b])
		var total := 0.0
		for j in mini(4,ranked.size()):
			total += fitted[ranked[j]]
		for j in 4:
			bones[offset+j] = ranked[j] if j < ranked.size() else 0
			weights[offset+j] = fitted[ranked[j]]/total if j < ranked.size() else 0.0
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
