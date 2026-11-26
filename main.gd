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
var endurance := 100.0
var shelter: Node3D
var climate: Environment
var beacon: MeshInstance3D

func cone(parent: Node3D, pos: Vector3, radius: float, height: float, tint: Color) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.radial_segments = 7
	shape.rings = 0
	shape.top_radius = 0
	shape.bottom_radius = radius
	shape.height = height
	model.mesh = shape
	model.material_override = material(tint)
	model.position = pos
	parent.add_child(model)
	return model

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

var land := FastNoiseLite.new()
var world_seed: int

func altitude(x: float,z: float) -> float:
	var coast := smoothstep(38,72,Vector2(x,z).length())
	var hills := land.get_noise_2d(x,z)
	var ground := 4.0 + hills * 6.0 - 9.0 * coast
	var spring := smoothstep(2,10,Vector2(x-17,z-8).length())
	return lerpf(-0.7,ground,spring)

func build_island() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in range(-80,80,2):
		for z in range(-80,80,2):
			for corner in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.ONE,Vector2i.ZERO,Vector2i.ONE,Vector2i.DOWN]:
				var px: int = x + 2*corner.x
				var pz: int = z + 2*corner.y
				var y := altitude(px,pz)
				var hue := Color("#d8bf89").lerp(Color("#79985b"),smoothstep(0.15,2,y))
				hue = hue.lerp(Color("#525f55"),smoothstep(4,7,y))
				surface.set_color(hue.lightened(0.07*(1+land.get_noise_2d(px*3,pz*3))))
				surface.add_vertex(Vector3(px,y,pz))
	surface.index()
	surface.generate_normals()
	var terrain := MeshInstance3D.new()
	terrain.mesh = surface.commit()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	terrain.material_override = paint
	add_child(terrain)
	terrain.create_trimesh_collision()
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(550,550)
	sea.mesh = plane
	var waves := Shader.new()
	waves.code = "shader_type spatial; varying vec2 water_pos; void vertex(){water_pos=VERTEX.xz;VERTEX.y+=0.06*sin(VERTEX.x*0.7+TIME)*cos(VERTEX.z*0.9+TIME);} void fragment(){float ripple=sin(water_pos.x*1.8+TIME*1.2+1.7*sin(water_pos.y*0.8+TIME)); ALBEDO=mix(vec3(0.035,0.28,0.29),vec3(0.24,0.59,0.56),smoothstep(0.84,1.0,ripple)*0.6);ROUGHNESS=0.32;}"
	var sea_paint := ShaderMaterial.new()
	sea_paint.shader = waves
	sea.material_override = sea_paint
	add_child(sea)

func _ready() -> void:
	randomize()
	world_seed = randi() & 0x7fffffff
	seed(world_seed)
	land.seed = world_seed
	land.frequency = 0.024
	land.fractal_octaves = 2
	var env := WorldEnvironment.new()
	var e := Environment.new()
	climate = e
	e.fog_enabled = true
	e.fog_density = 0.007
	for i in 32:
		var angle := TAU * i / 32
		var peak := Vector3(cos(angle)*110,0,sin(angle)*110)
		cone(self,peak,randf_range(17,31),randf_range(32,67),Color("#657d83"))
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	var sky_paint := ProceduralSkyMaterial.new()
	sky_paint.sky_top_color = Color("#42748e")
	sky_paint.sky_horizon_color = Color("#f1d6b7")
	e.sky.sky_material = sky_paint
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
	build_island()
	player = CharacterBody3D.new()
	player.position = Vector3(0,altitude(0,8)+1.4,8)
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
	for i in 360:
		var p := Vector3(randf_range(-60,60),0,randf_range(-60,60))
		if p.length() < 8: continue
		p.y = altitude(p.x,p.z)
		if p.y < 1.2 or land.get_noise_2d(p.x+130,p.z) < -0.23: continue
		var tree := Node3D.new()
		tree.position = p
		add_child(tree)
		box(tree,Vector3(0,1.7,0),Vector3(0.5,3.4,0.5),Color(0.32,0.22,0.13))
		for j in 3:
			cone(tree,Vector3(0,2.7+j,0),2.0-j*0.47,2.8,Color(0.08+j*0.035,0.25+j*0.05,0.17))
		tree.scale *= randf_range(0.78,1.4)
	for i in 42:
		var kind: String = ["wood","stone","berries"][i % 3]
		var p := Vector3(randf_range(-30,30),0,randf_range(-30,30))
		if p.length() < 5: p.x += 8
		if altitude(p.x,p.z) < 1: p.x = -absf(p.x)
		p.y = altitude(p.x,p.z)
		add_resource(kind,p)
	var antenna := Node3D.new()
	antenna.position = Vector3(0,altitude(0,-18),-18)
	antenna.set_meta("kind","antenna")
	add_child(antenna)
	box(antenna,Vector3(0,1,0),Vector3(1.4,2,1.1),Color(0.35,0.39,0.39))
	box(antenna,Vector3(0,3,0),Vector3(0.15,4,0.15),Color(0.68,0.7,0.66))
	box(antenna,Vector3(0,4.2,0),Vector3(2,0.12,0.12),Color(0.68,0.7,0.66))
	objects.append(antenna)
	beacon = cone(antenna,Vector3(0,5.4,0),0.38,0.8,Color.CORAL)
	var lamp := beacon.material_override as StandardMaterial3D
	lamp.emission_enabled = true
	lamp.emission = Color.ORANGE_RED
	var lake := Node3D.new()
	lake.position = Vector3(17,0,8)
	add_child(lake)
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
		var log_mesh := CylinderMesh.new()
		log_mesh.radial_segments = 8
		log_mesh.top_radius = 0.17
		log_mesh.bottom_radius = 0.23
		log_mesh.height = 1.4
		var log_piece := MeshInstance3D.new()
		log_piece.mesh = log_mesh
		log_piece.material_override = material(Color("#855636"))
		log_piece.position.y = 0.18
		log_piece.rotation.z = PI/2
		n.add_child(log_piece)
	elif kind == "stone":
		pebble(n,Vector3(0,0.12,0),Vector3(1.1,0.74,0.88),Color("#88938d"))
	else:
		pebble(n,Vector3(0,0.32,0),Vector3(1.4,1.0,1.2),Color("#526e39"))
		for i in 8:
			var angle := TAU*i/8
			pebble(n,Vector3(cos(angle)*0.49,0.62,sin(angle)*0.43),Vector3.ONE*0.16,Color("#bd3e48"))
	n.rotation.y = randf()*TAU
	objects.append(n)

func pebble(parent: Node3D, pos: Vector3, size: Vector3, tint: Color) -> void:
	var piece := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radial_segments = 7
	shape.rings = 3
	piece.mesh = shape
	piece.material_override = material(tint)
	piece.position = pos
	piece.scale = size
	parent.add_child(piece)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not dead and not won:
		player.rotate_y(-event.relative.x * 0.0025)
		camera.rotation.x = clamp(camera.rotation.x - event.relative.y * 0.0025,-1.4,1.4)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		if event.keycode == KEY_R and (dead or won): get_tree().reload_current_scene()
		if dead or won: return
		if event.keycode == KEY_B and shelter == null:
			if wood < 4:
				say("Refugio: reúne 4 de madera.")
			else:
				wood -= 4
				shelter = Node3D.new()
				shelter.position = Vector3(player.position.x,altitude(player.position.x,player.position.z),player.position.z)
				add_child(shelter)
				for side in [-1,1]:
					var roof := box(shelter,Vector3(side*1.1,1.5,0),Vector3(0.13,3.7,4),Color("#a56739"))
					roof.rotation.z = side*0.64
				say("Refugio listo. Aquí recuperas vida durante el temporal.")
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
	var storm := fmod(time,100.0) > 68.0
	var covered := shelter != null and player.position.distance_to(shelter.position) < 3.0
	climate.fog_density = move_toward(climate.fog_density,0.06 if storm else 0.007,delta*0.006)
	beacon.visible = fmod(time,1.5) < 1.0
	if storm:
		health = clampf(health + delta*(1.2 if covered else -0.7),0,100)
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
	var running := Input.is_physical_key_pressed(KEY_SHIFT) and dir.length_squared() > 0 and endurance > 2
	endurance = clampf(endurance + delta*(-14 if running else 8),0,100)
	var speed := 8.0 if running else 5.0
	player.velocity.x = dir.x * speed
	player.velocity.z = dir.z * speed
	player.velocity.y -= 18*delta
	if player.is_on_floor() and Input.is_physical_key_pressed(KEY_SPACE): player.velocity.y = 6
	player.move_and_slide()
	if player.position.y < -0.5:
		player.position = Vector3(0,altitude(0,8)+1.4,8)
		player.velocity = Vector3.ZERO
		say("La corriente te ha devuelto a tierra.")
	player.position.x = clamp(player.position.x,-72,72)
	player.position.z = clamp(player.position.z,-72,72)
	msg_time -= delta
	hud.text = "ULTIMA SENAL  |  %s\nVida %d   Hambre %d   Sed %d\nMadera %d/12   Piedra %d/8   Bayas %d   Hoguera: %s\nObjetivo: repara la antena al norte del punto inicial." % ["NOCHE" if night else "DIA",health,hunger,thirst,wood,stone,berries,"SI" if fire else "NO"]
	prompt.text = (message + "\n" if msg_time > 0 else "") + "WASD mover  |  Raton mirar  |  E recoger / beber / reparar  |  Q comer  |  F hoguera  |  ESC liberar raton"
	hud.text += "\nShift · correr   %d%%   |   B · refugio (4 madera)" % int(endurance)
	hud.text += "\n" + ("Bajo techo" if covered else "Temporal · busca refugio") if storm else "\nTemporal en %d s" % ceili(68-fmod(time,100))
