extends Node3D

const SPRING := Vector2(10,5)
const PRODUCT := {"branch":"wood","flint":"stone","bush":"berries","flax":"fiber","tree":"wood","rock":"stone","vein":"ore","spring":"water"}
const VERB := {"branch":"Recoger ramas","flint":"Recoger sílex","bush":"Recoger bayas","flax":"Arrancar lino","tree":"Talar árbol","rock":"Picar roca","vein":"Picar veta","spring":"Beber agua limpia","drop":"Recoger objeto"}
class Source extends Node3D:
	var kind: String
	var item: String
	var count: int
	var durability := -1
	var respawn := 0.0
	var body: StaticBody3D

var world_seed: int = 0
var hills := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var sources: Array[Source] = []
var library: Dictionary = {}
var paint := StandardMaterial3D.new()
var sunlight := DirectionalLight3D.new()
var air := Environment.new()
var sky := ProceduralSkyMaterial.new()
var rainfx := CPUParticles3D.new()
var clock := 0.0
var tick := 0.0
var ground_rid: RID

func height_at(x:float,z:float) -> float:
	var high := 1.0 + hills.get_noise_2d(x,z)*6.0*smoothstep(4,25,Vector2(x,z).length())
	return lerpf(0.24,high,smoothstep(2.5,6,SPRING.distance_to(Vector2(x,z))))

func _ready() -> void:
	if world_seed == 0: world_seed = randi_range(1,2147483646)
	rng.seed = world_seed
	hills.seed = world_seed
	hills.frequency = 0.019
	hills.fractal_octaves = 3
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	build_land()
	build_library()
	populate()
	build_sky()
	daylight_update(8,false)

func triangle(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,tint:Color) -> void:
	var normal := (c-a).cross(b-a).normalized()
	for point:Vector3 in [a,b,c]:
		s.set_color(tint)
		s.set_normal(normal)
		s.add_vertex(point)

func surface() -> SurfaceTool:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_material(paint)
	return s

func display(parent:Node3D,mesh:Mesh) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	parent.add_child(n)
	return n

func loft(s:SurfaceTool,p:Vector3,rings:Array,n:int,tint:Color,stretch:=Vector3.ONE) -> void:
	var rays: Array[Vector3] = []
	for i in n:
		rays.append(Vector3(cos(i*TAU/n),0,sin(i*TAU/n))*rng.randf_range(0.88,1.13))
	for k in range(rings.size()-1):
		var low:Vector2 = rings[k]
		var high:Vector2 = rings[k+1]
		for i in n:
			var j := (i+1)%n
			var a := p+(rays[i]*low.y+Vector3.UP*low.x)*stretch
			var b := p+(rays[j]*low.y+Vector3.UP*low.x)*stretch
			var c := p+(rays[j]*high.y+Vector3.UP*high.x)*stretch
			var d := p+(rays[i]*high.y+Vector3.UP*high.x)*stretch
			var face := tint.lightened(rng.randf_range(0,0.065))
			triangle(s,a,b,c,face)
			triangle(s,a,c,d,face)

func build_land() -> void:
	var s := surface()
	for x in range(-82,82,2):
		for z in range(-82,82,2):
			var pts: Array[Vector3] = []
			for offset:Vector2i in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.ONE,Vector2i.DOWN]:
				var px := x+2*offset.x
				var pz := z+2*offset.y
				pts.append(Vector3(px,height_at(px,pz),pz))
			var tint := Color("#84915d").lerp(Color("#52684c"),clampf(0.5+hills.get_noise_2d(x*2,z*2),0,1))
			if SPRING.distance_to(Vector2(x,z))<4: tint = Color("#bca984")
			triangle(s,pts[0],pts[1],pts[2],tint)
			triangle(s,pts[0],pts[2],pts[3],tint)
	var ground := display(self,s.commit())
	ground.create_trimesh_collision()
	var ground_body := ground.get_child(0) as StaticBody3D
	ground_body.set_collision_layer_value(6,true)
	ground_rid = ground_body.get_rid()
	for i in 4:
		var edge := StaticBody3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(164,22,1) if i<2 else Vector3(1,22,164)
		edge.position = [Vector3(0,6,-81),Vector3(0,6,81),Vector3(-81,6,0),Vector3(81,6,0)][i]
		var collider := CollisionShape3D.new()
		collider.shape = box
		edge.add_child(collider)
		add_child(edge)
	var ridges := surface()
	for i in 44:
		var angle := TAU*i/44
		var center := Vector3(cos(angle),0,sin(angle))*rng.randf_range(135,164)
		var h := rng.randf_range(29,68)
		loft(ridges,center,[Vector2(-7,39),Vector2(h*0.65,15),Vector2(h,0.2)],9,Color("#607285"))
		if h>46: loft(ridges,center,[Vector2(h*0.8,9.0),Vector2(h+0.5,0.1)],9,Color("#e4dfcf"))
	display(self,ridges.commit())
	var meadow := surface()
	for i in 4600:
		var x := rng.randf_range(-76,76)
		var z := rng.randf_range(-76,76)
		if SPRING.distance_to(Vector2(x,z))<4: continue
		var p := Vector3(x,height_at(x,z)-0.04,z)
		for j in 3:
			var edge := Vector3(cos(j*2.1),0,sin(j*2.1))*0.12
			triangle(meadow,p-edge,p+Vector3.UP*rng.randf_range(0.26,0.66)+edge*1.4,p+edge,Color("#a9ab6d"))
	display(self,meadow.commit()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func build_library() -> void:
	for key:String in ["pine","birch","bush","flax","branch","flint","rock","vein","drop"]:
		var s := surface()
		match key:
			"pine":
				loft(s,Vector3.ZERO,[Vector2(0,0.32),Vector2(6,0.06)],8,Color("#614738"))
				for j in 4:
					var r := 2.0-j*0.37
					loft(s,Vector3.UP*(1.4+j*1.1),[Vector2(0,0.28),Vector2(0.16,r),Vector2(0.85,r*0.68),Vector2(2.4,0.04)],11,Color("#2c5149").lightened(j*0.027))
			"birch":
				loft(s,Vector3.ZERO,[Vector2(0,0.25),Vector2(3.6,0.16),Vector2(7,0.058)],8,Color("#dbd0b7"))
				for j in 6:
					var center := Vector3(cos(j*2.4)*1.0,3.2+j*0.5,sin(j*2.4)*1.0)
					loft(s,center,[Vector2(0,0.4),Vector2(0.7,1.65),Vector2(1.6,1.35),Vector2(2.3,0.04)],8,Color("#9a9844").lerp(Color("#dcae51"),j/6.0))
			"flax":
				for j in 9:
					var p := Vector3(cos(j*2.4)*0.34,0,sin(j*2.4)*0.34)
					var h := rng.randf_range(0.57,0.94)
					loft(s,p,[Vector2(0,0.025),Vector2(h,0.012)],3,Color("#829957"))
					loft(s,p+Vector3.UP*h,[Vector2(0,0.03),Vector2(0.035,0.15),Vector2(0.08,0.02)],5,Color("#aea4ee"))
			"bush":
				loft(s,Vector3.ZERO,[Vector2(0,0.36),Vector2(0.42,0.83),Vector2(0.81,0.63),Vector2(1,0.03)],9,Color("#536c3e"))
				for j in 12:
					var p := Vector3(cos(j*2.4)*0.67,0.65,sin(j*2.4)*0.67)
					loft(s,p,[Vector2(-0.07,0.01),Vector2(0,0.105),Vector2(0.09,0.01)],5,Color("#e46152"))
			"branch":
				loft(s,Vector3.ZERO,[Vector2(0,0.68),Vector2(0.16,0.64),Vector2(0.3,0.03)],6,Color("#b07d55"),Vector3(1.5,1,0.40))
			_:
				var size := Vector3(1.33,1.05,1.1) if key in ["rock","vein"] else Vector3(0.61,0.46,0.54)
				loft(s,Vector3.ZERO,[Vector2(-0.08,0.67),Vector2(0.3,1),Vector2(0.85,0.69),Vector2(1,0.02)],8,Color("#798281") if key!="drop" else Color("#bd8c54"),size)
				if key=="vein":
					for j in 5:
						var p := Vector3(cos(j*2.4)*0.83,0.55,sin(j*2.4)*0.74)
						loft(s,p,[Vector2(0,0.18),Vector2(0.35,0.23),Vector2(0.58,0)],5,Color("#b47750"))
		library[key] = s.commit()

func source(kind:String,p:Vector2,model:String,count:int,scale_factor:=1.0) -> Source:
	var n := Source.new()
	n.kind = kind
	n.item = PRODUCT.get(kind,"")
	n.count = count
	n.position = Vector3(p.x,height_at(p.x,p.y),p.y)
	add_child(n)
	if library.has(model):
		var mesh := display(n,library[model])
		mesh.scale *= scale_factor
		mesh.rotation.y = rng.randf()*TAU
	if kind in ["tree","rock","vein"]:
		n.body = StaticBody3D.new()
		var c := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = (0.27 if kind=="tree" else 0.82)*scale_factor
		shape.height = (3.0 if kind=="tree" else 0.86)*scale_factor
		c.shape = shape
		c.position.y = shape.height/2
		n.body.add_child(c)
		n.add_child(n.body)
	sources.append(n)
	return n

func populate() -> void:
	var well := source("spring",SPRING,"",1)
	var disc := CylinderMesh.new()
	disc.top_radius = 3.4
	disc.bottom_radius = 3.4
	disc.height = 0.07
	var water := StandardMaterial3D.new()
	water.albedo_color = Color("#5db2ac")
	water.roughness = 0.18
	disc.material = water
	display(well,disc).position.y = 0.18
	var types := ["branch","flint","flax","bush","tree","rock","vein"]
	for i in types.size():
		var a := TAU*i/types.size()
		source(types[i],Vector2(sin(a),-cos(a))*(4+i*0.85),"pine" if types[i]=="tree" else types[i],3)
	for i in 320:
		var p := Vector2(rng.randf_range(-76,76),rng.randf_range(-76,76))
		if p.length()<11 or p.distance_to(SPRING)<6: continue
		var density := hills.get_noise_2d(p.x+224,p.y-41)
		if density > -0.27: source("tree",p,"birch" if density<0.10 else "pine",6,rng.randf_range(0.78,1.45))
	for i in 155:
		var p := Vector2(rng.randf_range(-68,68),rng.randf_range(-68,68))
		if p.length()<10 or p.distance_to(SPRING)<5: continue
		var k:String = ["branch","flint","flax","bush","rock","vein"][i%6]
		source(k,p,k,3)
	for i in 8:
		var k := "vein" if i%3==0 else "rock"
		source(k,Vector2(-22,-18)+Vector2(cos(i*2.4),sin(i*2.4))*4,k,5,1.4)

func build_sky() -> void:
	air.background_mode = Environment.BG_SKY
	air.sky = Sky.new()
	air.sky.sky_material = sky
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.fog_enabled = true
	var env := WorldEnvironment.new()
	env.environment = air
	add_child(env)
	sunlight.shadow_enabled = true
	sunlight.directional_shadow_max_distance = 66
	add_child(sunlight)
	var streak := BoxMesh.new()
	streak.size = Vector3(0.023,0.43,0.023)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#aabac5")
	streak.material = mat
	rainfx.mesh = streak
	rainfx.amount = 260
	rainfx.lifetime = 0.8
	rainfx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rainfx.emission_box_extents = Vector3(7,1.8,7)
	rainfx.direction = Vector3(0.15,-1,0)
	rainfx.spread = 4
	rainfx.initial_velocity_min = 12
	rainfx.initial_velocity_max = 16
	rainfx.local_coords = false
	rainfx.emitting = false
	rainfx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rainfx)

func daylight_update(hour:float,rain:bool) -> void:
	var angle := TAU*(hour-6)/24
	var elevation := sin(angle)
	var brightness := smoothstep(-0.16,0.38,elevation)
	var warm := 1.0-smoothstep(0.03,0.6,absf(elevation))
	sunlight.rotation = Vector3(-angle,-0.72,0)
	sunlight.light_color = Color("#fff3d5").lerp(Color("#ffb277"),warm)
	sunlight.light_energy = brightness*(0.58 if rain else 1.17)
	air.ambient_light_color = Color("#7383b2").lerp(Color("#dbd9cc"),brightness)
	air.ambient_light_energy = 0.4+brightness*0.39
	sky.sky_top_color = Color("#121e38").lerp(Color("#568fb2") if not rain else Color("#6c808b"),brightness)
	sky.sky_horizon_color = Color("#303d57").lerp(Color("#dbd9c9"),brightness).lerp(Color("#edb791"),warm*0.55)
	sky.ground_horizon_color = sky.sky_horizon_color
	air.fog_light_color = sky.sky_horizon_color
	air.fog_density = 0.014 if rain else 0.0032
	rainfx.emitting = rain

func _process(delta:float) -> void:
	clock += delta
	tick += delta
	var cam := get_viewport().get_camera_3d()
	if rainfx.emitting and cam: rainfx.global_position = cam.global_position+Vector3.UP*5
	if tick<1: return
	tick = 0
	for n in sources:
		if n.respawn>0 and clock>=n.respawn:
			n.respawn = 0
			n.show()
			if n.body: n.body.collision_layer = 1

func target(pos:Vector3,forward:Vector3) -> Source:
	var nearest:Source
	var best := INF
	for n in sources:
		if not n.visible: continue
		var offset := n.global_position-pos
		var distance := Vector2(offset.x,offset.z).length()
		if distance>(5.3 if n.kind=="spring" else 4.0) or absf(offset.y)>5: continue
		var alignment := forward.normalized().dot((offset+Vector3.UP*0.57).normalized())
		if alignment<0.18 and distance>0.95: continue
		var score := distance+2.4*(1.0-alignment)
		if score<best:
			best = score
			nearest = n
	return nearest

func missing_tool(kind:String,tool:String) -> String:
	if kind=="tree" and tool not in ["axe","iron_axe"]: return "Necesitas un hacha"
	if kind in ["rock","vein"] and tool!="pickaxe": return "Necesitas un pico"
	return ""

func target_hint(pos:Vector3,forward:Vector3,tool:String) -> String:
	var n := target(pos,forward)
	if not n: return ""
	var missing := missing_tool(n.kind,tool)
	return missing if missing!="" else VERB.get(n.kind,"Recoger")

func harvest(pos:Vector3,forward:Vector3,tool:String) -> Dictionary:
	var n := target(pos,forward)
	if not n or missing_tool(n.kind,tool)!="": return {}
	var wear := n.kind in ["tree","rock","vein"]
	var result := {"item":n.item,"count":n.count,"wear":wear,"durability":n.durability}
	if n.kind=="spring": return result
	if n.kind=="drop":
		sources.erase(n)
		n.queue_free()
	else:
		n.hide()
		n.respawn = clock+(155 if wear else 82)
		if n.body: n.body.collision_layer = 0
	return result

func drop_item(pos:Vector3,item:String,count:int,durability:int=-1) -> void:
	if count<=0: return
	var model:String = {"wood":"branch","stone":"flint","berries":"bush","fiber":"flax","ore":"vein"}.get(item,"drop")
	var n := source("drop",Vector2(pos.x,pos.z),model,count,0.8)
	n.item = item
	n.durability = durability
