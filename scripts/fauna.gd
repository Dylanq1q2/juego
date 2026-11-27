extends Node3D

signal injured(amount: float)
signal slain(hostile: bool)

enum State { PATROL, FLEE, CHASE, WINDUP, RECOVER, STAGGER }

class Beast extends CharacterBody3D:
	var wolf: bool
	var hp: float
	var state: int = State.PATROL
	var timer: float = 0
	var alarm: float = 0
	var gait: float = 0
	var home: Vector3
	var goal: Vector3
	var recoil := Vector3.ZERO
	var figure := Node3D.new()
	var legs: Array[Node3D] = []

var terrain: Node
var survivor: CharacterBody3D
var animals: Array[Beast] = []
var paints: Dictionary = {}
var shell := SphereMesh.new()
var horn := CylinderMesh.new()

func setup(world: Node, player: CharacterBody3D) -> void:
	terrain = world
	survivor = player
	shell.radial_segments = 8
	shell.rings = 3
	horn.radial_segments = 6
	horn.top_radius = 0
	horn.rings = 0
	var anchors: Array[Vector2] = [Vector2(10,-13),Vector2(17,17),Vector2(-10,26),Vector2(32,-22),Vector2(-27,-16),Vector2(-16,-23)]
	for i in anchors.size():
		var p := anchors[i] + Vector2(randf_range(-2,2),randf_range(-2,2))
		spawn(i >= 4,Vector3(p.x,float(terrain.call("height_at",p.x,p.y))+0.4,p.y))

func part(parent: Node3D, pos: Vector3, size: Vector3, color: Color, pointed: bool = false) -> MeshInstance3D:
	if not paints.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 1
		paints[color] = mat
	var node := MeshInstance3D.new()
	node.mesh = horn if pointed else shell
	node.material_override = paints[color]
	node.position = pos
	node.scale = size
	parent.add_child(node)
	return node

func spawn(wolf: bool, pos: Vector3) -> void:
	var a := Beast.new()
	a.wolf = wolf
	a.hp = 60 if wolf else 28
	a.home = pos
	a.collision_layer = 4
	a.collision_mask = 1
	a.floor_snap_length = 0.65
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.34
	shape.height = 1.24
	collider.shape = shape
	collider.position.y = 0.62
	a.add_child(collider)
	a.add_child(a.figure)
	add_child(a)
	a.global_position = pos
	var fur := Color("#495359") if wolf else Color("#a1744d")
	var cream := Color("#a3afa7") if wolf else Color("#ddc396")
	var ink := Color("#2f2b28")
	var h := 0.80 if wolf else 1.10
	var head := h + (0.21 if wolf else 0.68)
	part(a.figure,Vector3(0,h,0),Vector3(0.83,0.76,1.6),fur)
	part(a.figure,Vector3(0,(h+head)*0.5,-0.52),Vector3(0.52,0.85,0.52),fur).rotation.x = -0.42
	part(a.figure,Vector3(0,head,-0.8),Vector3(0.5,0.54,0.63),fur)
	part(a.figure,Vector3(0,head-0.08,-1.08),Vector3(0.36,0.30,0.50),cream)
	part(a.figure,Vector3(0,head-0.06,-1.30),Vector3(0.18,0.15,0.12),ink)
	part(a.figure,Vector3(0,h-0.03,0.78),Vector3(0.27,0.28,0.83 if wolf else 0.36),cream).rotation.x = 0.51
	for side: float in [-1.0,1.0]:
		part(a.figure,Vector3(side*0.17,head+0.27,-0.67),Vector3(0.23,0.18,0.17),fur,true).rotation.z = -side*0.35
		part(a.figure,Vector3(side*0.21,head+0.06,-0.95),Vector3(0.08,0.09,0.07),ink)
		if not wolf:
			part(a.figure,Vector3(side*0.23,head+0.47,-0.65),Vector3(0.085,0.28,0.08),cream,true).rotation.z = -side*0.32
			part(a.figure,Vector3(side*0.33,head+0.45,-0.65),Vector3(0.075,0.16,0.07),cream,true).rotation.z = -side*0.72
		for end: float in [-1.0,1.0]:
			var hip := Node3D.new()
			a.figure.add_child(hip)
			hip.position = Vector3(side*0.26,h,end*0.48)
			part(hip,Vector3(0,-h*0.48,0),Vector3(0.18,h,0.22),fur)
			part(hip,Vector3(0,-h*0.91,-0.02),Vector3(0.17,0.19,0.24),ink)
			a.legs.append(hip)
	animals.append(a)
	choose_goal(a)

func choose_goal(a: Beast) -> void:
	a.goal = a.home + Vector3(randf_range(-8,8),0,randf_range(-8,8))
	a.timer = randf_range(3,6)

func clear_path(a: Beast, origin: Vector3, end: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(origin,end,1,[survivor.get_rid(),a.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func tick(delta: float, night: bool) -> void:
	for a in animals:
		var offset := survivor.global_position - a.global_position
		var distance := offset.length()
		var heading := offset.slide(Vector3.UP).normalized()
		var direction := Vector3.ZERO
		var speed := 1.25
		a.timer -= delta
		a.alarm = maxf(0,a.alarm-delta)
		if a.state == State.STAGGER and a.timer > 0:
			a.recoil = a.recoil.move_toward(Vector3.ZERO,delta*12)
		elif a.state == State.WINDUP:
			if a.timer <= 0:
				if distance < 2.7 and clear_path(a,a.global_position+Vector3.UP,survivor.global_position+Vector3.UP*0.6):
					injured.emit(9.0)
				a.state = State.RECOVER
				a.timer = 1.65
		elif a.state == State.RECOVER and a.timer > 0:
			pass
		elif a.wolf and distance < 19 and (night or a.alarm > 0 or distance < 5):
			a.state = State.CHASE
			direction = heading
			speed = 3.7
			if distance < 2.2:
				a.state = State.WINDUP
				a.timer = 0.58
		elif not a.wolf and (distance < 8 or a.alarm > 0):
			a.state = State.FLEE
			direction = -heading
			speed = 5.5
		else:
			if a.state != State.PATROL or a.timer <= 0: choose_goal(a)
			a.state = State.PATROL
			var delta_goal := (a.goal-a.global_position).slide(Vector3.UP)
			if delta_goal.length() > 0.5: direction = delta_goal.normalized()
		if a.state != State.STAGGER or a.timer <= 0: a.recoil = Vector3.ZERO
		if maxf(absf(a.position.x),absf(a.position.z)) > 67:
			direction = (a.home-a.position).slide(Vector3.UP).normalized()
		if direction != Vector3.ZERO:
			a.rotation.y = lerp_angle(a.rotation.y,atan2(-direction.x,-direction.z),minf(1.0,delta*6))
		a.velocity.x = direction.x*speed + a.recoil.x
		a.velocity.z = direction.z*speed + a.recoil.z
		a.velocity.y = -0.7 if a.is_on_floor() else a.velocity.y-18*delta
		a.move_and_slide()
		a.gait += delta*speed*6
		for i in a.legs.size():
			a.legs[i].rotation.x = sin(a.gait+(PI if i in [0,3] else 0.0))*0.55*direction.length()
		a.figure.rotation.x = -0.17 if a.state == State.WINDUP else 0.0

func strike(pos: Vector3, forward: Vector3, damage: float) -> bool:
	var target: Beast = null
	var closest := 3.0
	for a in animals:
		var center := a.global_position+Vector3.UP
		var offset := center-pos
		if offset.length() < closest and forward.normalized().dot(offset.normalized()) > 0.50 and clear_path(a,pos,center):
			target = a
			closest = offset.length()
	if target == null: return false
	target.hp -= damage
	if target.hp <= 0:
		terrain.call("drop_item",target.global_position,"raw_meat",1 if target.wolf else 2)
		animals.erase(target)
		slain.emit(target.wolf)
		target.queue_free()
	else:
		target.state = State.STAGGER
		target.timer = 0.36
		target.alarm = 12
		target.recoil = forward.slide(Vector3.UP).normalized()*4
	return true
