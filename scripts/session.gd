extends Node3D

const KITS := ["fire","wall","floor","shelter","bench"]
@onready var world: Node3D = $World
@onready var pack: Node = $Pack
@onready var player: CharacterBody3D = $Player
@onready var camp: Node3D = $Camp
@onready var fauna: Node3D = $Fauna
@onready var sound: Node = $Soundscape
@onready var ui: CanvasLayer = $Interface
var gather_wait := 0.0
var interface_wait := 0.0

func _ready() -> void:
	GameManager.reset()
	player.setup(world)
	fauna.setup(world,player)
	ui.setup(pack)
	ui.action.connect(command)
	GameManager.phase_changed.connect(change_screen)
	player.died.connect(func(): GameManager.set_phase("death"))
	player.stepped.connect(func(): sound.cue("step"))
	fauna.injured.connect(func(amount: float): player.hurt(amount); sound.cue("hurt"))
	fauna.slain.connect(func(hostile: bool): GameManager.kills += int(hostile))
	pack.changed.connect(sync_equipment)
	sync_equipment()
	world.daylight_update(GameManager.hour,false)
	GameManager.set_phase("start")

func sync_equipment() -> void:
	player.equip(pack.selected_item())

func snapshot() -> Dictionary:
	var data: Dictionary = GameManager.summary()
	data.merge(player.stats(),true)
	data["near_fire"] = camp.near_fire(player.position)
	data["near_bench"] = camp.near_bench(player.position)
	data["weight"] = pack.weight()
	return data

func change_screen(mode: String) -> void:
	world.process_mode = Node.PROCESS_MODE_INHERIT if mode == "play" else Node.PROCESS_MODE_DISABLED
	if mode != "play":
		camp.preview(world,player.position,player.forward(),"")
	sound.weather(GameManager.rain,mode == "play")
	ui.update_hud(snapshot(),"")
	ui.show_screen(mode,snapshot())

func _physics_process(delta: float) -> void:
	if GameManager.phase != "play": return
	GameManager.advance(delta)
	gather_wait = maxf(0,gather_wait-delta)
	var p := player.global_position
	world.daylight_update(GameManager.hour,GameManager.rain)
	player.tick(delta,pack.weight(),GameManager.hour,GameManager.rain,camp.near_fire(p),camp.sheltered(p))
	if GameManager.phase != "play": return
	fauna.tick(delta,GameManager.hour < 6 or GameManager.hour > 19)
	if GameManager.phase != "play": return
	var id: String = pack.selected_item()
	camp.preview(world,player.position,player.forward(),id if id in KITS else "")
	interface_wait -= delta
	if interface_wait <= 0:
		interface_wait = 0.12
		var hint: String = "" if id in KITS else world.target_hint(player.position,player.forward(),id)
		if hint.is_empty(): hint = camp.dismantle_hint(player.position,player.forward())
		var data := snapshot()
		if id in KITS:
			data.merge({"building":pack.label(id),"placement":camp.placement_note,"snap":camp.snap,"placement_status":camp.status})
		ui.update_hud(data,hint)
		sound.weather(GameManager.rain,true)

func _input(event: InputEvent) -> void:
	if not is_node_ready(): return
	if event is InputEventKey and event.pressed and not event.echo:
		var mode := GameManager.phase
		if event.physical_keycode == KEY_ESCAPE and mode in ["play","pause","inventory"]:
			command("pause" if mode == "play" else "resume")
		elif event.physical_keycode == KEY_TAB and mode in ["play","inventory"]:
			command("inventory" if mode == "play" else "resume")
		elif event.physical_keycode == KEY_B and mode in ["play","inventory"]:
			if mode == "play": command("inventory")
			ui.change_category("Construcción")
		elif mode == "inventory" and event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_6:
			pack.swap_slots(pack.selected,event.physical_keycode-KEY_1)
		elif mode == "play":
			match event.physical_keycode:
				KEY_E:
					if pack.selected_item() not in ["axe","iron_axe","pickaxe"] or player.swing():
						gather()
				KEY_Q: command("use")
				KEY_X: command("drop")
				KEY_R: dismantle()
				KEY_Z,KEY_C,KEY_V,KEY_PAGEUP,KEY_PAGEDOWN:
					if pack.selected_item() in KITS:
						match event.physical_keycode:
							KEY_Z: camp.adjust(-PI/12,0,false)
							KEY_C: camp.adjust(PI/12,0,false)
							KEY_V: camp.adjust(0,0,true)
							KEY_PAGEUP: camp.adjust(0,0.15,false)
							KEY_PAGEDOWN: camp.adjust(0,-0.15,false)
				KEY_U:
					var before: int = pack.amount("stone")
					ui.notify(camp.upgrade_at(player.position,player.forward(),pack))
					if before != pack.amount("stone"): sound.cue("build")
				_:
					if event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_6:
						pack.select_slot(event.physical_keycode-KEY_1)
		else: return
		get_viewport().set_input_as_handled()
	elif GameManager.phase == "play":
		if event is InputEventMouseMotion: player.look(event.relative)
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			primary()

func command(id: String) -> void:
	match id:
		"start","resume": GameManager.set_phase("play")
		"retry": get_tree().reload_current_scene()
		"inventory","pause": GameManager.set_phase(id)
		"drop":
			var item: String = pack.selected_item()
			var uses: int = pack.selected_durability()
			if item != "" and pack.remove_item(item,1):
				world.drop_item(player.position+player.forward()*1.7,item,1,uses)
				ui.notify("Has soltado " + pack.label(item))
		"use":
			var item: String = pack.selected_item()
			if item != "" and player.consume(item):
				pack.remove_item(item,1)
				sound.cue("use")
			else: ui.notify("No puedes usarlo ahora")
		_:
			if id.begins_with("craft:"):
				var fields := id.split(":")
				var recipe := fields[1]
				var count := int(fields[2]) if fields.size() > 2 else 1
				if pack.craft(recipe,camp.near_fire(player.position),camp.near_bench(player.position),count):
					sound.cue("forge")
					ui.notify("Fabricado · %s ×%d" % [pack.label(pack.recipe_item(recipe)),pack.recipe_output(recipe)*count])
				else: ui.notify("Comprueba los materiales, la estación y el espacio")
			elif id.begins_with("select:"):
				pack.select_slot(id.trim_prefix("select:").to_int())

func gather() -> void:
	if gather_wait > 0: return
	gather_wait = 0.32
	var tool: String = pack.selected_item()
	var found: Dictionary = world.harvest(player.position,player.forward(),tool)
	if found.is_empty(): return
	var item := str(found.get("item",""))
	if item == "water":
		player.consume("water")
		sound.cue("use")
		ui.notify("Has bebido del manantial")
		return
	var count := int(found.get("count",0))
	if count <= 0: return
	var uses := int(found.get("durability",-1))
	var accepted: int = pack.add_item(item,count,uses)
	if count > accepted: world.drop_item(player.position+player.forward(),item,count-accepted,uses)
	if found.get("wear",false): pack.wear_tool()
	GameManager.gathered += accepted
	ui.notify("+%d %s" % [accepted,pack.label(item)] if accepted > 0 else "Mochila llena")
	sound.cue("gather")

func primary() -> void:
	var item: String = pack.selected_item()
	if item in KITS:
		camp.preview(world,player.position,player.forward(),item)
		if camp.place(item):
			pack.remove_item(item,1)
			sound.cue("build")
		else: ui.notify(camp.placement_note)
		return
	if not player.swing(): return
	var damage := 31.0 if item in ["axe","pickaxe"] else 12.0
	if item == "iron_axe": damage = 43.0
	var origin := get_viewport().get_camera_3d().global_position
	if fauna.strike(origin,player.forward(),damage):
		pack.wear_tool()
		sound.cue("hit")
	else: gather()

func dismantle() -> void:
	var kit: String = camp.dismantle(player.position,player.forward())
	if kit != "":
		if pack.add_item(kit,1) == 0: world.drop_item(player.position,kit,1)
		ui.notify("Recuperado · "+pack.label(kit))
		sound.cue("build")
	elif not camp.dismantle_hint(player.position,player.forward()).is_empty():
		ui.notify("Retira primero las piezas ancladas")
