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
var snap := false
var turn := 0.0
var lift := 0.0
var status := 2
var _feet: Array[Vector3] = []
var _ghost_feet := Node3D.new()
var _anchor: StaticBody3D

func _ready() -> void:
	_query.shape = _volume
	_query.margin = 0.005
	add_child(_ghost_feet)
	for tint in [Color("#8ee1b494"),Color("#ffcc7099"),Color("#ff7d6a99")]:
		var paint := StandardMaterial3D.new()
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = tint
		_tints.append(paint)

func adjust(rotation_step: float, height_step: float, toggle_snap: bool) -> void:
	turn = wrapf(turn+rotation_step,-PI,PI)
	lift = clampf(lift+height_step,0,1.5)
	if toggle_snap: snap = not snap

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
		_sync_ghost_feet()
		can_place = false
		placement_note = ""
		return
	var heading := forward.slide(Vector3.UP).normalized()
	if heading.is_zero_approx(): heading = Vector3.FORWARD
	var eye := pos+Vector3.UP*0.68
	var ground_id: RID = world.ground_rid
	_query.exclude = [ground_id]
	var ray := PhysicsRayQueryParameters3D.create(eye,eye+forward*5.0,1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var point := pos+heading*3.0
	if not hit.is_empty() and eye.distance_to(hit.position) >= 1.35:
		point = hit.position
	point.y = 0
	var basis := Basis(Vector3.UP,turn)
	_anchor = null
	var anchor_height := -INF
	if snap:
		var anchor_result := _snap_point(point,kit,hit.get("collider"),hit.get("position",pos).y)
		if not anchor_result.is_empty():
			point = anchor_result.point
			basis = anchor_result.basis
			_anchor = anchor_result.anchor
			anchor_height = point.y
		else:
			point.x = snappedf(point.x,1.5)
			point.z = snappedf(point.z,1.5)
	_feet.clear()
	var samples: Array[Vector3] = []
	var high := -INF
	var missing := false
	for a in [-0.5,0.0,0.5]:
		for b in [-0.5,0.0,0.5]:
			var offset := Vector3(a*_volume.size.x,0,b*_volume.size.z)
			var corner := point+basis*offset
			var probe := PhysicsRayQueryParameters3D.create(corner+Vector3.UP*20,corner-Vector3.UP*20,32)
			var ground_hit := get_world_3d().direct_space_state.intersect_ray(probe)
			if ground_hit.is_empty():
				missing = true
				continue
			var altitude: float = ground_hit.position.y
			high = maxf(high,altitude)
			if absf(a)>0 and absf(b)>0: samples.append(Vector3(offset.x,altitude,offset.z))
	point.y = (world.height_at(point.x,point.z) if missing else maxf(high,anchor_height))+0.025
	if _anchor == null: point.y += lift
	var longest := 0.0
	if not missing and (_anchor == null or point.y>anchor_height+0.10):
		for foot in samples:
			var depth := point.y-foot.y
			longest = maxf(longest,depth)
			if depth > 0.08: _feet.append(Vector3(foot.x,depth,foot.z))
	_candidate = Transform3D(basis,point)
	_ghost.global_transform = _candidate
	if Vector2(point.x-pos.x,point.z-pos.z).length() > 4.6:
		placement_note = "Acércate"
	elif Vector2(point.x-10,point.z-5).length() < 4:
		placement_note = "Busca tierra seca"
	elif missing:
		placement_note = "Falta suelo firme"
	elif longest > 3.5:
		placement_note = "Los apoyos superarían 3,5 m"
	elif _anchor != null and point.y > anchor_height+0.1:
		placement_note = "El terreno invade el anclaje"
	elif _occupied():
		placement_note = "Espacio ocupado"
	else:
		placement_note = ""
	can_place = placement_note.is_empty()
	status = 2 if not can_place else (1 if not _feet.is_empty() else 0)
	if can_place:
		placement_note = "Con cimientos" if status == 1 else ("Anclaje listo" if _anchor else "Listo para colocar")
	for part in _ghost.get_children():
		if part is MeshInstance3D: part.material_override = _tints[status]
	_sync_ghost_feet()

func _snap_point(point: Vector3, kit: String, aimed_body: Object, aim_y: float) -> Dictionary:
	var best_score := INF
	var result := {}
	for piece in _placed:
		var kind: String = piece.get_meta("kit")
		var options: Array[Vector3] = []
		if kind == "floor":
			if kit == "wall":
				options.assign([Vector3(1.29,0.16,0),Vector3(-1.29,0.16,0),Vector3(0,0.16,1.29),Vector3(0,0.16,-1.29)])
			elif kit != "floor": options.append(Vector3.UP*0.16)
			else: options.assign([Vector3(2.75,0,0),Vector3(-2.75,0,0),Vector3(0,0,2.75),Vector3(0,0,-2.75)])
		elif kind == "wall" and kit == "wall":
			options.append(Vector3.UP*2.11)
		for offset in options:
			var p := piece.to_global(offset)
			var distance := Vector2(p.x-point.x,p.z-point.z).length()
			if distance >= 1.15: continue
			var score := distance + absf(p.y-aim_y)*0.20
			if aimed_body == piece: score -= 0.6
			if score >= best_score: continue
			best_score = score
			var alignment := piece.global_basis
			if kind == "floor" and kit == "wall" and offset.x != 0:
				alignment = alignment.rotated(Vector3.UP,PI/2)
			result = {"point":p,"basis":alignment,"anchor":piece if kit != "floor" else null}
	return result

func _support(parent: Node3D, foot: Vector3, ghost: bool) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	var width := 0.22 if _kit not in ["fire","bench"] else 0.30
	mesh.size = Vector3(width,foot.y+0.03,width)
	var at := Vector3(foot.x,-foot.y*0.5,foot.z)
	var post := _part(parent,mesh,at,"#777367" if _kit in ["fire","bench"] else "#503827")
	if not ghost: _solid(parent,at,mesh.size)
	return post

func _sync_ghost_feet() -> void:
	_ghost_feet.visible = _ghost != null
	if _ghost == null: return
	_ghost_feet.global_transform = _candidate
	for i in maxi(_ghost_feet.get_child_count(),_feet.size()):
		if i >= _feet.size():
			_ghost_feet.get_child(i).hide()
			continue
		var foot := _feet[i]
		var post := _support(_ghost_feet,foot,true) if i>=_ghost_feet.get_child_count() else _ghost_feet.get_child(i) as MeshInstance3D
		post.position = Vector3(foot.x,-foot.y*0.5,foot.z)
		var mesh := post.mesh as BoxMesh
		mesh.size = Vector3(mesh.size.x,foot.y+0.025,mesh.size.z)
		post.material_override = _tints[status]
		post.show()

func _occupied() -> bool:
	_query.collision_mask = 5
	_query.shape = _volume
	_query.transform = _candidate.translated(Vector3.UP*_volume.size.y*0.5)
	if not get_world_3d().direct_space_state.intersect_shape(_query,1).is_empty(): return true
	for foot in _feet:
		var leg := BoxShape3D.new()
		leg.size = Vector3(0.30,foot.y,0.30)
		_query.shape = leg
		_query.transform = _candidate * Transform3D(Basis.IDENTITY,Vector3(foot.x,-foot.y*0.5,foot.z))
		if not get_world_3d().direct_space_state.intersect_shape(_query,1).is_empty(): return true
	for piece in _placed:
		if piece.global_position.distance_squared_to(_candidate.origin)<0.08: return true
	return false

func place(kit: String) -> bool:
	if not can_place or kit != _kit or not SIZES.has(kit) or _occupied(): return false
	var piece := StaticBody3D.new()
	piece.set_meta("kit",kit)
	piece.set_meta("anchor",_anchor)
	add_child(piece)
	piece.global_transform = _candidate
	_design(piece,kit,false)
	for foot in _feet: _support(piece,foot,false)
	for part in piece.get_children():
		if part is MeshInstance3D:
			var target_pos: Vector3 = part.position
			part.position -= Vector3.UP*0.20
			piece.create_tween().tween_property(part,"position",target_pos,0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_dust(piece.global_position)
	_placed.append(piece)
	can_place = false
	built.emit(kit,piece.global_position)
	return true

func _dust(at: Vector3) -> void:
	var particles := CPUParticles3D.new()
	var grain := BoxMesh.new()
	grain.size = Vector3.ONE*0.075
	var dust_material := StandardMaterial3D.new()
	dust_material.albedo_color = Color("#bb9b70")
	grain.material = dust_material
	particles.mesh = grain
	particles.amount = 14
	particles.lifetime = 0.48
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.direction = Vector3.UP
	particles.spread = 78
	particles.initial_velocity_min = 0.5
	particles.initial_velocity_max = 1.8
	particles.emitting = false
	add_child(particles)
	particles.global_position = at+Vector3.UP*0.12
	particles.finished.connect(particles.queue_free)
	particles.emitting = true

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
	for child in _placed:
		if child.get_meta("anchor",null) == piece: return ""
	var id := String(piece.get_meta("kit"))
	_placed.erase(piece)
	_dust(piece.global_position)
	piece.collision_layer = 0
	removed.emit(id,piece.global_position)
	piece.queue_free()
	return id

func _near(id: String,pos: Vector3,reach: float) -> bool:
	for piece in _placed:
		if piece.get_meta("kit") == id and piece.global_position.distance_to(pos)<reach: return true
	return false

func near_fire(pos: Vector3) -> bool:
	for piece in _placed:
		if piece.get_meta("kit") != "fire": continue
		var reach := 6.5 if piece.has_meta("reinforced") else 4.0
		if piece.global_position.distance_to(pos) < reach: return true
	return false

func upgrade_at(pos: Vector3, forward: Vector3, pack: Node) -> String:
	var piece := _target(pos,forward)
	if piece == null or piece.get_meta("kit") != "fire" or piece.has_meta("reinforced"):
		return "Mira una hoguera sin mejorar"
	if not pack.remove_item("stone",4): return "La mejora requiere 4 de piedra"
	piece.set_meta("reinforced",true)
	_dust(piece.global_position)
	for i in 10:
		var stone := SphereMesh.new()
		stone.radial_segments = 6
		stone.rings = 3
		var direction := Vector3(cos(TAU*i/10),0,sin(TAU*i/10))
		_part(piece,stone,direction*0.61+Vector3.UP*0.28,"#909388").scale = Vector3(0.29,0.23,0.29)
	for child in piece.get_children():
		if child is OmniLight3D:
			piece.create_tween().tween_property(child,"omni_range",9.0,0.35)
	return "Hoguera reforzada · mayor alcance de calor"

func near_bench(pos: Vector3) -> bool:
	return _near("bench",pos,3.8)

func sheltered(pos: Vector3) -> bool:
	for piece in _placed:
		if piece.get_meta("kit") == "shelter":
			var p := piece.to_local(pos)
			if absf(p.x)<1.1 and absf(p.z)<1.35 and p.y > -0.3 and p.y < 2.3: return true
	return false
