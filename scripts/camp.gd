extends Node3D
## Kits de construcción, con retícula de tres metros y prueba física del volumen.
signal built(kit: String, location: Vector3)
signal removed(kit: String, location: Vector3)

const SIZES := {"fire":Vector3(1.6,0.9,1.6),"wall":Vector3(2.85,2.15,0.20),"floor":Vector3(2.73,0.24,2.73),"shelter":Vector3(2.70,2.40,2.70),"bench":Vector3(1.8,1.15,1.0)}
var can_place: bool = false
var placement_note: String = ""
var _kit: String = ""
var _ghost: Node3D
var _tints: Array[StandardMaterial3D] = []
var _candidate: Transform3D
var _query := PhysicsShapeQueryParameters3D.new()
var _volume := BoxShape3D.new()
var _placed: Array[StaticBody3D] = []
var _palette: Dictionary = {}

func _ready() -> void:
	_query.shape = _volume
	_query.margin = 0.005
	for tint in [Color("#ff7d6a99"), Color("#8ee1b494")]:
		var paint := StandardMaterial3D.new()
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = tint
		_tints.append(paint)

func preview(world: Node, pos: Vector3, forward: Vector3, kit: String) -> void:
	if kit != _kit:
		if is_instance_valid(_ghost):
			remove_child(_ghost)
			_ghost.queue_free()
		_ghost = null
		_kit = kit
		if SIZES.has(kit):
			_volume.size = SIZES[kit]
			_ghost = Node3D.new()
			add_child(_ghost)
			_design(_ghost,kit,true)
	if _ghost == null:
		can_place = false
		placement_note = ""
		return
	var heading := Vector3(forward.x,0,forward.z).normalized()
	var point := pos + heading*3.0
	point.x = snappedf(point.x,3.0)
	point.z = snappedf(point.z,3.0)
	var basis := Basis(Vector3.UP,snappedf(atan2(heading.x,heading.z),PI/2))
	if kit == "wall": point -= basis.z*1.5
	var low := INF
	var high := -INF
	for a in [-0.5,0.0,0.5]:
		for b in [-0.5,0.0,0.5]:
			var corner := point + basis*Vector3(a*_volume.size.x,0,b*_volume.size.z)
			var ground: float = world.height_at(corner.x,corner.z)
			low = minf(low,ground)
			high = maxf(high,ground)
	point.y = high + 0.035
	_candidate = Transform3D(basis,point)
	_ghost.global_transform = _candidate
	if Vector2(point.x-pos.x,point.z-pos.z).length() > 4.6:
		placement_note = "Acércate"
	elif Vector2(point.x-10,point.z-5).length() < 4:
		placement_note = "Busca tierra seca"
	elif high-low > 0.45:
		placement_note = "Terreno demasiado inclinado"
	elif _occupied():
		placement_note = "Espacio ocupado"
	else:
		placement_note = ""
	can_place = placement_note.is_empty()
	for part in _ghost.get_children():
		if part is MeshInstance3D: part.material_override = _tints[int(can_place)]

func _occupied() -> bool:
	_query.transform = _candidate.translated(Vector3.UP*_volume.size.y*0.5)
	if not get_world_3d().direct_space_state.intersect_shape(_query,1).is_empty(): return true
	for piece in _placed:
		if piece.global_position.distance_squared_to(_candidate.origin)<0.08: return true
	return false

func place(kit: String) -> bool:
	if not can_place or kit != _kit or not SIZES.has(kit) or _occupied(): return false
	var piece := StaticBody3D.new()
	piece.set_meta("kit",kit)
	add_child(piece)
	piece.global_transform = _candidate
	_design(piece,kit,false)
	_placed.append(piece)
	can_place = false
	built.emit(kit,piece.global_position)
	return true

func _part(parent: Node3D, mesh: PrimitiveMesh, at: Vector3, tint: String, tilt: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	if not _palette.has(tint):
		var paint := StandardMaterial3D.new()
		paint.roughness = 0.9
		paint.albedo_color = Color(tint)
		_palette[tint] = paint
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _palette[tint]
	node.position = at
	node.rotation = tilt
	parent.add_child(node)
	return node

func _beam(parent: Node3D, at: Vector3, size: Vector3, tint: String, tilt: Vector3 = Vector3.ZERO) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_part(parent,mesh,at,tint,tilt)

func _solid(parent: Node3D, at: Vector3, size: Vector3, tilt: Vector3 = Vector3.ZERO) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position = at
	node.rotation = tilt
	parent.add_child(node)

func _design(parent: Node3D, kit: String, ghost: bool) -> void:
	var wood := "#765236"
	var bark := "#503827"
	match kit:
		"floor":
			for i in 8:
				_beam(parent,Vector3((i-3.5)*0.34,0.08,0),Vector3(0.325,0.16,2.73),wood if i%3 else "#8a6240")
			if not ghost: _solid(parent,Vector3.UP*0.08,Vector3(2.73,0.16,2.73))
		"wall":
			for i in 9:
				_beam(parent,Vector3((i-4)*0.31,1.04,0),Vector3(0.30,2.08+0.1*sin(i),0.15),wood if i%2 else "#855e41")
			for h in [0.42,1.63]:
				_beam(parent,Vector3(0,h,0.08),Vector3(2.82,0.15,0.07),bark)
			if not ghost: _solid(parent,Vector3.UP*1.05,Vector3(2.83,2.10,0.20))
		"shelter":
			for side in [-1.0,1.0]:
				var tilt := Vector3(0,0,side*0.52)
				var roof := Vector3(side*0.67,1.16,0)
				for j in 7:
					_beam(parent,roof+Vector3(0,0,(j-3)*0.38),Vector3(0.12,2.63,0.39),"#aaa076" if j%2 else "#93885e",tilt)
				if not ghost: _solid(parent,roof,Vector3(0.14,2.66,2.70),tilt)
			_beam(parent,Vector3(0,2.32,0),Vector3(0.16,0.16,2.75),bark)
		"bench":
			for x in [-0.72,0.72]:
				for z in [-0.33,0.33]:
					_beam(parent,Vector3(x,0.48,z),Vector3(0.16,0.96,0.16),bark)
			for i in 4:
				_beam(parent,Vector3(0,0.98,(i-1.5)*0.24),Vector3(1.8,0.13,0.235),wood if i%2 else "#966f4c")
			_beam(parent,Vector3(0.48,1.09,0),Vector3(0.55,0.09,0.50),"#66726c")
			if not ghost: _solid(parent,Vector3.UP*0.52,Vector3(1.8,1.04,0.96))
		"fire":
			for i in 9:
				var rock := SphereMesh.new()
				rock.radial_segments = 6
				rock.rings = 3
				var a := TAU*i/9
				_part(parent,rock,Vector3(cos(a)*0.61,0.11,sin(a)*0.61),"#78786a").scale = Vector3(0.44,0.31,0.36)
			for j in 3:
				_beam(parent,Vector3(0,0.16+j*0.07,0),Vector3(0.18,0.16,0.95),bark,Vector3(0,j*1.1,0))
			for k in 3:
				var flame := CylinderMesh.new()
				flame.radial_segments = 6
				flame.top_radius = 0
				flame.bottom_radius = 0.24-k*0.025
				flame.height = 0.78-k*0.13
				var ember := _part(parent,flame,Vector3((k-1)*0.16,0.56,0),"#ffab42" if k%2 else "#f97829",Vector3(0,0,(k-1)*0.11))
				if not ghost:
					var glow := ember.material_override as StandardMaterial3D
					glow.emission_enabled = true
					glow.emission = glow.albedo_color
			if not ghost:
				var light := OmniLight3D.new()
				light.position.y = 0.85
				light.light_color = Color("#ffae64")
				light.light_energy = 2.0
				light.omni_range = 7
				parent.add_child(light)
				_solid(parent,Vector3.UP*0.17,Vector3(1.25,0.34,1.25))

func _target(pos: Vector3,forward: Vector3) -> StaticBody3D:
	var best := 3.8
	var target: StaticBody3D = null
	for piece in _placed:
		var offset := piece.global_position+Vector3.UP*0.65-pos
		if offset.length()<best and forward.normalized().dot(offset.normalized())>0.37:
			best = offset.length()
			target = piece
	return target

func dismantle_hint(pos: Vector3,forward: Vector3) -> String:
	var piece := _target(pos,forward)
	return "" if piece == null else String(piece.get_meta("kit"))

func dismantle(pos: Vector3,forward: Vector3) -> String:
	var piece := _target(pos,forward)
	if piece == null: return ""
	var id := String(piece.get_meta("kit"))
	_placed.erase(piece)
	removed.emit(id,piece.global_position)
	piece.queue_free()
	return id

func _near(id: String,pos: Vector3,reach: float) -> bool:
	for piece in _placed:
		if piece.get_meta("kit") == id and piece.global_position.distance_to(pos)<reach: return true
	return false

func near_fire(pos: Vector3) -> bool:
	return _near("fire",pos,4.0)

func near_bench(pos: Vector3) -> bool:
	return _near("bench",pos,3.8)

func sheltered(pos: Vector3) -> bool:
	for piece in _placed:
		if piece.get_meta("kit") == "shelter":
			var p := piece.to_local(pos)
			if absf(p.x)<1.1 and absf(p.z)<1.35 and p.y > -0.3 and p.y < 2.3: return true
	return false
