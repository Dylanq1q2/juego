extends Node3D

var player: CharacterBody3D
var camera: Camera3D
var hud: Label
var prompt: Label
var objects: Array[Node3D] = []
var wood := 0
var stone := 0
var berries := 0
var health := 100.0
var hunger := 100.0
var thirst := 100.0
var time := 0.0
var fire := false
var won := false
var dead := false
var message := "Encuentra recursos y repara la antena."
var msg_time := 6.0
var sun: DirectionalLight3D

func material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m

func box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	n.mesh = mesh
	n.material_override = material(color)
	n.position = pos
	parent.add_child(n)
	return n

func _ready() -> void:
	randomize()
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.48, 0.66, 0.76)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.67, 0.73, 0.8)
	e.ambient_light_energy = 0.7
	env.environment = e
	add_child(env)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -25, 0)
	sun.shadow_enabled = true
	add_child(sun)
	box(self, Vector3(0,-0.3,0), Vector3(150,0.5,150), Color(0.27,0.39,0.22))
	var floorbody := StaticBody3D.new()
	var floorcol := CollisionShape3D.new()
	var floorshape := BoxShape3D.new()
	floorshape.size = Vector3(150,0.5,150)
	floorcol.shape = floorshape
	floorbody.position.y = -0.3
	floorbody.add_child(floorcol)
	add_child(floorbody)
	player = CharacterBody3D.new()
	player.position = Vector3(0,1,8)
	var pc := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.7
	pc.shape = capsule
	player.add_child(pc)
	add_child(player)
	camera = Camera3D.new()
	camera.position.y = 0.65
	player.add_child(camera)
	for i in 100:
		var p := Vector3(randf_range(-60,60),0,randf_range(-60,60))
		if p.length() < 8: continue
		var tree := Node3D.new()
		tree.position = p
		add_child(tree)
		box(tree,Vector3(0,1.7,0),Vector3(0.5,3.4,0.5),Color(0.32,0.22,0.13))
		for j in 3:
			box(tree,Vector3(0,3.2+j*0.65,0),Vector3(2.8-j*0.6,1.2,2.8-j*0.6),Color(0.13+randf()*0.06,0.30+randf()*0.08,0.17))
	for i in 42:
		var kind: String = ["wood","stone","berries"][i % 3]
		var p := Vector3(randf_range(-30,30),0,randf_range(-30,30))
		if p.length() < 5: p.x += 8
		add_resource(kind,p)
	var antenna := Node3D.new()
	antenna.position = Vector3(0,0,-18)
	antenna.set_meta("kind","antenna")
	add_child(antenna)
	box(antenna,Vector3(0,1,0),Vector3(1.4,2,1.1),Color(0.35,0.39,0.39))
	box(antenna,Vector3(0,3,0),Vector3(0.15,4,0.15),Color(0.68,0.7,0.66))
	box(antenna,Vector3(0,4.2,0),Vector3(2,0.12,0.12),Color(0.68,0.7,0.66))
	objects.append(antenna)
	var lake := box(self,Vector3(17,0.01,8),Vector3(11,0.04,9),Color(0.15,0.42,0.56))
	lake.set_meta("kind","water")
	objects.append(lake)
	var canvas := CanvasLayer.new()
	add_child(canvas)
	hud = Label.new()
	hud.position = Vector2(24,20)
	hud.add_theme_font_size_override("font_size",20)
	canvas.add_child(hud)
	prompt = Label.new()
	prompt.position = Vector2(24,600)
	prompt.add_theme_font_size_override("font_size",22)
	canvas.add_child(prompt)
	var cross := Label.new()
	cross.text = "+"
	cross.position = Vector2(632,345)
	cross.add_theme_font_size_override("font_size",24)
	canvas.add_child(cross)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func add_resource(kind: String, pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	n.set_meta("kind",kind)
	add_child(n)
	if kind == "wood":
		box(n,Vector3(0,0.2,0),Vector3(1.0,0.3,0.3),Color(0.48,0.31,0.16))
	elif kind == "stone":
		box(n,Vector3(0,0.25,0),Vector3(0.6,0.5,0.55),Color(0.55,0.56,0.54))
	else:
		box(n,Vector3(0,0.45,0),Vector3(0.9,0.9,0.9),Color(0.19,0.42,0.16))
		box(n,Vector3(0,0.8,0),Vector3(0.4,0.25,0.4),Color(0.75,0.12,0.18))
	objects.append(n)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not dead and not won:
		player.rotate_y(-event.relative.x * 0.0025)
		camera.rotation.x = clamp(camera.rotation.x - event.relative.y * 0.0025,-1.4,1.4)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		if event.keycode == KEY_R and (dead or won): get_tree().reload_current_scene()
		if dead or won: return
		if event.keycode == KEY_E: interact()
		if event.keycode == KEY_F:
			if wood >= 4 and stone >= 3 and not fire:
				wood -= 4
				stone -= 3
				fire = true
				box(self,player.position + Vector3(0,-0.8,-1.5),Vector3(1,0.35,1),Color(1,0.4,0.05))
				say("Hoguera construida. La noche ya no te hace dano.")
			else: say("Hoguera: necesitas 4 madera y 3 piedra; solo puedes construir una.")
		if event.keycode == KEY_Q:
			if berries > 0:
				berries -= 1
				hunger = min(100.0,hunger+30)
				say("Has comido bayas.")
			else: say("No tienes bayas.")

func say(s: String) -> void:
	message = s
	msg_time = 4.0

func interact() -> void:
	var target: Node3D = null
	var best := 3.5
	for o in objects:
		if not is_instance_valid(o): continue
		var d := Vector2(o.global_position.x-player.position.x,o.global_position.z-player.position.z).length()
		if d < best:
			best = d
			target = o
	if target == null:
		say("No hay nada cerca para recoger.")
		return
	match target.get_meta("kind"):
		"wood":
			wood += 2
			say("+2 madera")
		"stone":
			stone += 2
			say("+2 piedra")
		"berries":
			berries += 2
			say("+2 bayas")
		"water":
			thirst = 100
			say("Has bebido agua.")
			return
		"antenna":
			if wood >= 12 and stone >= 8 and fire:
				won = true
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				say("SENAL ENVIADA. Has sobrevivido. Pulsa R para volver a jugar.")
			else: say("Antena: necesitas 12 madera, 8 piedra y una hoguera construida.")
			return
	objects.erase(target)
	target.queue_free()

func _physics_process(delta: float) -> void:
	if dead or won:
		prompt.text = message
		return
	time += delta
	hunger = max(0.0,hunger-delta*0.12)
	thirst = max(0.0,thirst-delta*0.18)
	var night := sin(time*0.025) < -0.2
	sun.light_energy = 0.18 if night else 1.0
	if hunger <= 0 or thirst <= 0: health -= delta*3
	if night and not fire: health -= delta*0.5
	if health <= 0:
		dead = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		message = "HAS MUERTO. Pulsa R para volver a empezar."
	var dir := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W): dir.z -= 1
	if Input.is_physical_key_pressed(KEY_S): dir.z += 1
	if Input.is_physical_key_pressed(KEY_A): dir.x -= 1
	if Input.is_physical_key_pressed(KEY_D): dir.x += 1
	dir = (player.transform.basis * dir.normalized())
	player.velocity.x = dir.x * 5
	player.velocity.z = dir.z * 5
	player.velocity.y -= 18*delta
	if player.is_on_floor() and Input.is_physical_key_pressed(KEY_SPACE): player.velocity.y = 6
	player.move_and_slide()
	player.position.x = clamp(player.position.x,-72,72)
	player.position.z = clamp(player.position.z,-72,72)
	msg_time -= delta
	hud.text = "ULTIMA SENAL  |  %s\nVida %d   Hambre %d   Sed %d\nMadera %d/12   Piedra %d/8   Bayas %d   Hoguera: %s\nObjetivo: repara la antena al norte del punto inicial." % ["NOCHE" if night else "DIA",health,hunger,thirst,wood,stone,berries,"SI" if fire else "NO"]
	prompt.text = (message + "\n" if msg_time > 0 else "") + "WASD mover  |  Raton mirar  |  E recoger / beber / reparar  |  Q comer  |  F hoguera  |  ESC liberar raton"
