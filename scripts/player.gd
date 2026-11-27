extends CharacterBody3D

signal died
signal stepped

const SWING_TIME := 0.42
var health: float = 100.0
var hunger: float = 85.0
var thirst: float = 85.0
var energy: float = 100.0
var temp: float = 36.8
var bleeding: bool = false
var dead: bool = false
var camera := Camera3D.new()
var hand := Node3D.new()
var tool_model := Node3D.new()
var equipped_item: String = ""
var carried_weight: float = 0
var foot_distance: float = 0
var stride_phase: float = 0
var breath_phase: float = 0
var recovery: float = 0
var hit_flash: float = 0
var exhausted: bool = false
var jump_held: bool = false
var hurt_overlay := ColorRect.new()

func setup(world: Node) -> void:
	floor_snap_length = 0.42
	floor_max_angle = deg_to_rad(49)
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.76
	capsule.radius = 0.34
	collision.shape = capsule
	add_child(collision)
	global_position = Vector3(0,float(world.call("height_at",0.0,0.0))+1.15,0)
	camera.name = "Camera"
	camera.position.y = 0.68
	camera.near = 0.045
	camera.fov = 74
	add_child(camera)
	camera.current = true
	camera.add_child(hand)
	hand.position = Vector3(0.32,-0.31,-0.48)
	piece(hand,Vector3(0,-0.07,0.12),Vector3(0.105,0.14,0.32),Color("#586655"))
	piece(hand,Vector3(0,0.006,-0.01),Vector3(0.11,0.105,0.13),Color("#bb8869"))
	hand.add_child(tool_model)
	var effects := CanvasLayer.new()
	effects.layer = 1
	add_child(effects)
	effects.add_child(hurt_overlay)
	hurt_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hurt_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hurt_overlay.color = Color(0.58,0.06,0.03,0)

func piece(parent: Node3D, pos: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.9
	mesh.material = mat
	var model := MeshInstance3D.new()
	model.mesh = mesh
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.position = pos
	parent.add_child(model)
	return model

func equip(id: String) -> void:
	if id == equipped_item: return
	equipped_item = id
	for child in tool_model.get_children():
		child.queue_free()
	if id in ["axe","iron_axe","pickaxe","stick"]:
		var shaft := piece(tool_model,Vector3(0,0.11,-0.035),Vector3(0.042,0.40,0.048),Color("#795538"))
		shaft.rotation.z = -0.06
		if id in ["axe","iron_axe"]:
			var tint := Color("#b6c9c8") if id == "iron_axe" else Color("#879389")
			var edge := piece(tool_model,Vector3(-0.045,0.24,-0.041),Vector3(0.16,0.087,0.055),tint)
			edge.rotation.z = -0.20
		elif id == "pickaxe":
			var spike := piece(tool_model,Vector3(0,0.26,-0.04),Vector3(0.28,0.047,0.05),Color("#73847e"))
			spike.rotation.z = -0.12
	elif id == "bandage":
		piece(tool_model,Vector3(-0.025,0.035,-0.08),Vector3(0.12,0.07,0.1),Color("#d3caa5"))

func look(relative: Vector2) -> void:
	if dead: return
	rotate_y(-relative.x*0.0023)
	camera.rotation.x = clampf(camera.rotation.x-relative.y*0.0023,-1.37,1.37)

func forward() -> Vector3:
	return -camera.global_basis.z

func tick(delta: float, weight: float, hour: float, rain: bool, warm: bool, covered: bool) -> void:
	if dead: return
	carried_weight = weight
	var burden := clampf((weight-16)/40,0,0.65)
	var movement := Vector2(
		float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))
	).limit_length()
	var running := Input.is_physical_key_pressed(KEY_SHIFT) and movement.length_squared()>0 and not exhausted and is_on_floor()
	var speed := (7.0 if running else 4.1)*(1-burden)
	var target := global_basis*Vector3(movement.x,0,movement.y)*speed
	var acceleration := 22.0 if is_on_floor() else 7.5
	velocity.x = move_toward(velocity.x,target.x,acceleration*delta)
	velocity.z = move_toward(velocity.z,target.z,acceleration*delta)
	var jumping := Input.is_physical_key_pressed(KEY_SPACE)
	if is_on_floor() and jumping and not jump_held and energy >= 8:
		velocity.y = 5.6
		energy -= 8
	jump_held = jumping
	velocity.y -= 19*delta
	var fall_speed := -velocity.y
	move_and_slide()
	if is_on_floor() and fall_speed > 10:
		hurt((fall_speed-10)*4.7)
	if dead: return
	recovery = maxf(0,recovery-delta)
	energy = clampf(energy+delta*(-11.0*(1+burden) if running else 6.0),0,100)
	if energy < 2: exhausted = true
	elif energy > 20: exhausted = false
	update_needs(delta,hour,rain,warm,covered,running)
	update_view(delta,running)

func update_needs(delta: float, hour: float, rain: bool, warm: bool, covered: bool, running: bool) -> void:
	hunger = maxf(0,hunger-delta*(0.12 if running else 0.075))
	thirst = maxf(0,thirst-delta*(0.22 if running else 0.12))
	var target_temp := 36.8
	if (hour<6 or hour>=19) and not covered: target_temp -= 2.3
	if rain and not covered: target_temp -= 2.6
	if warm: target_temp = 37.1
	temp = move_toward(temp,target_temp,delta*(0.16 if warm else 0.055))
	var damage_rate := 0.0
	if thirst <= 0: damage_rate += 1.15
	if hunger <= 0: damage_rate += 0.65
	if temp < 35: damage_rate += (35-temp)*0.38
	if bleeding: damage_rate += 0.14
	if damage_rate>0:
		apply_loss(damage_rate*delta)
	elif warm and hunger>55 and thirst>55:
		health = minf(100,health+0.14*delta)

func update_view(delta: float, running: bool) -> void:
	var speed := Vector2(velocity.x,velocity.z).length() if is_on_floor() else 0.0
	var step_length := 1.8 if running else 1.63
	foot_distance += speed*delta
	if foot_distance >= step_length:
		stepped.emit()
		foot_distance = fmod(foot_distance,step_length)
	stride_phase += speed*delta*PI/step_length
	breath_phase += delta*(2.5 if exhausted else 1.25)
	var bob := sin(stride_phase*2)*minf(speed,7)*0.003
	camera.position.y = 0.68+bob+sin(breath_phase)*0.004
	camera.fov = move_toward(camera.fov,78.0 if running else 74.0,9*delta)
	var arc := sin(PI*clampf(recovery/SWING_TIME,0,1))
	hand.rotation.z = -0.12+arc*0.75
	hand.rotation.x = arc*0.55
	hand.position = Vector3(0.32-arc*0.17,-0.31+bob,-0.48-arc*0.20)
	hit_flash = move_toward(hit_flash,0,delta*0.8)
	hurt_overlay.color.a = hit_flash

func swing() -> bool:
	if dead or recovery>0 or energy<7: return false
	recovery = SWING_TIME
	energy -= 7
	return true

func apply_loss(amount: float) -> void:
	health = maxf(0,health-amount)
	if health<=0 and not dead:
		dead = true
		died.emit()

func hurt(amount: float) -> void:
	if dead or amount<=0: return
	if amount>=9: bleeding = true
	hit_flash = minf(0.34,0.1+amount*0.009)
	apply_loss(amount)

func consume(id: String) -> bool:
	if dead: return false
	match id:
		"water":
			if thirst>=100: return false
			thirst = 100
		"berries":
			if hunger>=100 and thirst>=100: return false
			hunger = minf(100,hunger+13)
			thirst = minf(100,thirst+3)
		"raw_meat":
			if hunger>=100: return false
			hunger = minf(100,hunger+8)
			thirst = maxf(0,thirst-5)
		"cooked_meat":
			if hunger>=100 and health>=100: return false
			hunger = minf(100,hunger+30)
			health = minf(100,health+6)
		"bandage":
			if not bleeding and health>=100: return false
			bleeding = false
			health = minf(100,health+18)
		_:
			return false
	return true

func stats() -> Dictionary:
	return {"health":health,"hunger":hunger,"thirst":thirst,"energy":energy,
		"temp":temp,"bleeding":bleeding,"weight":carried_weight}
