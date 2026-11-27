extends CanvasLayer
signal action(id: String)

const DARK := Color("#192925")
const PANEL := Color("#21332df5")
const GOLD := Color("#e6c082")
const PAPER := Color("#f0e9d0")
const LINE := Color("#596958")
const NEEDS := {"health":"Vida","hunger":"Hambre","thirst":"Sed","energy":"Energía"}
const COLORS := [Color("#cf8071"),Color("#d6ad71"),Color("#72b4bf"),Color("#a2be81")]
const KEYS := "WASD · caminar     Mayús · correr     Espacio · saltar\nE · recoger o beber     Clic · atacar o colocar una pieza\nTab · mochila     1–6 · seleccionar     Q · consumir\nX · soltar     R · desmontar     Esc · pausa"
var pack: Node
var root := Control.new()
var hud := Control.new()
var shade := ColorRect.new()
var climate := Label.new()
var warnings := Label.new()
var hint := Label.new()
var toast := Label.new()
var quick := HBoxContainer.new()
var bars: Dictionary = {}
var stats: Dictionary = {}
var mode := "play"
var page: Control
var grid: GridContainer
var recipes: VBoxContainer
var weight_label: Label
var use_btn: Button
var drop_btn: Button
var notice_time := 0.0
var build_card: PanelContainer
var build_title := Label.new()
var build_status := Label.new()
var category := "Fabricación"
var batches := 1

func surface(color: Color, border: Color, margin: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.content_margin_left = margin
	s.content_margin_top = margin
	s.content_margin_right = margin
	s.content_margin_bottom = margin
	return s

func card(margin: int=14) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel",surface(PANEL,LINE,margin))
	return p

func txt(s: String, px: int=16,c: Color=PAPER) -> Label:
	var l := Label.new()
	l.text=s
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",c)
	return l

func btn(s: String, event: String, active: bool=false) -> Button:
	var b := Button.new()
	b.text=s
	b.add_theme_color_override("font_color",PAPER)
	b.add_theme_color_override("font_disabled_color",Color("#adb5a2"))
	b.add_theme_stylebox_override("normal",surface(Color("#435d49") if active else DARK,GOLD if active else LINE,7))
	b.add_theme_stylebox_override("hover",surface(Color("#425647"),GOLD,7))
	b.add_theme_stylebox_override("disabled",surface(Color("#24312b"),Color("#3b493d"),7))
	b.pressed.connect(func() -> void: action.emit(event))
	return b

func pin(node: Control, parent: Control, corner: Control.LayoutPreset, r: Rect2) -> void:
	parent.add_child(node)
	node.set_anchors_and_offsets_preset(corner)
	node.offset_left=r.position.x
	node.offset_top=r.position.y
	node.offset_right=r.end.x
	node.offset_bottom=r.end.y

func setup(bag: Node) -> void:
	pack=bag
	layer=9
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var plate:=card()
	pin(plate,hud,Control.PRESET_TOP_LEFT,Rect2(18,18,270,0))
	var vitals:=VBoxContainer.new()
	plate.add_child(vitals)
	vitals.add_child(climate)
	climate.add_theme_color_override("font_color",GOLD)
	var i:=0
	for key: String in NEEDS:
		var row:=HBoxContainer.new()
		vitals.add_child(row)
		var l:=txt(NEEDS[key],14)
		l.custom_minimum_size.x=56
		row.add_child(l)
		var bar:=ProgressBar.new()
		bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		bar.custom_minimum_size.y=9
		bar.show_percentage=false
		bar.add_theme_stylebox_override("background",surface(DARK,DARK,0))
		bar.add_theme_stylebox_override("fill",surface(COLORS[i],COLORS[i],0))
		row.add_child(bar)
		bars[key]=bar
		i+=1
	vitals.add_child(warnings)
	warnings.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	warnings.add_theme_color_override("font_color",GOLD)
	var aim:=txt("·",30)
	pin(aim,hud,Control.PRESET_CENTER,Rect2(-12,-22,24,44))
	aim.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	pin(hint,hud,Control.PRESET_CENTER,Rect2(-330,22,660,32))
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_constant_override("outline_size",5)
	pin(quick,hud,Control.PRESET_CENTER_BOTTOM,Rect2(-355,-78,710,58))
	quick.alignment=BoxContainer.ALIGNMENT_CENTER
	build_card = card(10)
	pin(build_card,hud,Control.PRESET_BOTTOM_RIGHT,Rect2(-318,-198,300,108))
	var construction := VBoxContainer.new()
	build_card.add_child(construction)
	construction.add_child(build_title)
	construction.add_child(build_status)
	construction.add_child(txt("Clic · colocar     Z/C · girar     V · anclaje\nRe Pág / Av Pág · altura (modo libre)",13))
	build_card.hide()
	root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color=Color("#111d18a6")
	shade.hide()
	pin(toast,root,Control.PRESET_CENTER_BOTTOM,Rect2(-360,-125,720,36))
	toast.mouse_filter=Control.MOUSE_FILTER_IGNORE
	toast.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_constant_override("outline_size",6)
	pack.connect("changed",refresh_pack)
	refresh_pack()

func erase_children(node: Node) -> void:
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()

func slot_button(index: int, compact: bool) -> Button:
	var entry: Dictionary=pack.slots[index]
	var name_id:=str(entry.get("id",""))
	var n:=str(index+1)
	var b:=btn(n+"\n—","select:%d"%index,index==pack.selected)
	if not name_id.is_empty():
		b.text=n+"   ×"+str(entry.count)+"\n"+pack.label(name_id)
		b.tooltip_text=pack.label(name_id)
	b.custom_minimum_size=Vector2(109 if compact else 85,55 if compact else 60)
	b.clip_text=true
	b.add_theme_font_size_override("font_size",13)
	if not compact:
		b.set_drag_forwarding(begin_slot_drag.bind(index,b),accept_slot_drag.bind(index),end_slot_drag.bind(index))
	return b

func begin_slot_drag(_pos: Vector2, index: int, button: Button) -> Variant:
	var entry: Dictionary = pack.slots[index]
	if entry.is_empty(): return null
	var preview := card(8)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.add_child(txt("%s  ×%d" % [pack.label(entry.id),entry.count],16,GOLD))
	button.set_drag_preview(preview)
	return {"pack_slot":index}

func accept_slot_drag(_pos: Vector2, data: Variant, index: int) -> bool:
	if mode != "inventory" or not data is Dictionary: return false
	var source: int = data.get("pack_slot",-1)
	return source >= 0 and source < pack.slots.size() and source != index and not pack.slots[source].is_empty()

func end_slot_drag(pos: Vector2, data: Variant, index: int) -> void:
	if accept_slot_drag(pos,data,index): pack.swap_slots(data.pack_slot,index)

func refresh_pack() -> void:
	erase_children(quick)
	for i: int in 6: quick.add_child(slot_button(i,true))
	if mode!="inventory" or not is_instance_valid(grid): return
	erase_children(grid)
	for i: int in pack.slots.size(): grid.add_child(slot_button(i,false))
	var item: String=pack.selected_item()
	weight_label.text="%.1f kg   ·   %s"%[pack.weight(),pack.label(item) if not item.is_empty() else "Hueco vacío"]
	if pack.max_durability(item)>0: weight_label.text+="   ·   Durabilidad %d/%d"%[pack.selected_durability(),pack.max_durability(item)]
	use_btn.disabled=item not in ["berries","bandage","cooked_meat","raw_meat","berry_stew"]
	drop_btn.disabled=item.is_empty()
	erase_children(recipes)
	for recipe: String in pack.recipe_ids():
		var group: String = pack.recipe_category(recipe)
		if (category == "Construcción") != (group == "Construcción"): continue
		var title := "%s   ×%d" % [pack.label(pack.recipe_item(recipe)),pack.recipe_output(recipe)*batches]
		var b:=btn("%s · %s\n%s"%[group,title,pack.recipe_text(recipe,batches)],"craft:%s:%d"%[recipe,batches])
		b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.disabled=not pack.can_craft(recipe,bool(stats.get("near_fire",false)),bool(stats.get("near_bench",false)),batches)
		recipes.add_child(b)

func notify(s: String) -> void:
	toast.text=s
	notice_time=3.0

func _process(delta: float) -> void:
	if notice_time>0:
		notice_time-=delta
		if notice_time<=0: toast.text=""

func update_hud(snapshot: Dictionary, context: String) -> void:
	stats=snapshot
	if mode!="play": return
	var h:=float(stats.get("hour",8))
	climate.text="%02d:%02d  ·  %s  ·  %.1f °C"%[int(h)%24,int(fposmod(h,1)*60),"Lluvia" if stats.get("rain",false) else "Despejado",stats.get("temp",37)]
	var flags:=PackedStringArray()
	for k: String in bars: bars[k].value=stats.get(k,100)
	if stats.get("bleeding",false): flags.append("Sangrado")
	if float(stats.get("temp",37))<35.5: flags.append("Frío")
	if float(stats.get("hunger",100))<25: flags.append("Hambre")
	if float(stats.get("thirst",100))<25: flags.append("Sed")
	if float(stats.get("energy",100))<18: flags.append("Agotamiento")
	warnings.text=" · ".join(flags)
	warnings.visible=not flags.is_empty()
	hint.text=context
	build_card.visible = stats.has("building")
	if build_card.visible:
		build_title.text = "%s  ·  %s" % [stats.building,"Anclaje" if stats.snap else "Libre"]
		build_status.text = stats.placement
		build_status.modulate = [Color("#94e0ae"),GOLD,Color("#ff967d")][int(stats.placement_status)]

func show_screen(id: String, snapshot: Dictionary={}) -> void:
	mode=id
	if not snapshot.is_empty(): stats=snapshot
	if is_instance_valid(page):
		shade.remove_child(page)
		page.queue_free()
		page=null
	grid=null
	toast.text=""
	hud.visible=mode=="play"
	shade.visible=not hud.visible
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if hud.visible else Input.MOUSE_MODE_VISIBLE
	if hud.visible: return
	page=card(22)
	page.modulate.a = 0
	page.create_tween().tween_property(page,"modulate:a",1,0.16)
	if mode=="inventory":
		pin(page,shade,Control.PRESET_CENTER,Rect2(-506,-274,1012,548))
		inventory_page()
		return
	pin(page,shade,Control.PRESET_CENTER,Rect2(-290,-214,580,428))
	var body:=VBoxContainer.new()
	body.add_theme_constant_override("separation",13)
	page.add_child(body)
	if mode=="start":
		body.add_child(txt("Última Señal",46))
		body.add_child(txt("Supervivencia en la frontera",21,GOLD))
		var guide:=txt("Busca ramas, piedra y fibra. Fabrica un hacha y enciende una hoguera antes de que caiga la noche.",18)
		guide.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		body.add_child(guide)
		body.add_child(txt(KEYS,15))
		body.add_child(btn("Entrar en el bosque","start",true))
	elif mode=="pause":
		body.add_child(txt("Partida en pausa",34))
		body.add_child(txt(KEYS,16))
		body.add_child(btn("Continuar","resume",true))
		body.add_child(btn("Abrir cuaderno","inventory"))
	else:
		body.add_child(txt("Fin de la expedición",34))
		var seconds:=int(stats.get("seconds",0))
		body.add_child(txt("Tiempo sobrevivido   %d min %02d s"%[seconds/60,seconds%60],23,GOLD))
		body.add_child(txt("Días   %d\nEnemigos abatidos   %d\nRecursos recogidos   %d"%[stats.get("days",0),stats.get("kills",0),stats.get("gathered",0)],20))
		body.add_child(btn("Iniciar otra expedición","retry",true))

func inventory_page() -> void:
	var body:=VBoxContainer.new()
	page.add_child(body)
	body.add_theme_constant_override("separation",14)
	var header:=HBoxContainer.new()
	body.add_child(header)
	var title:=txt("Cuaderno de campo",34)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(btn("Volver   [Tab]","resume"))
	var cols:=HBoxContainer.new()
	cols.add_theme_constant_override("separation",22)
	cols.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_child(cols)
	var left:=VBoxContainer.new()
	cols.add_child(left)
	left.add_child(txt("Mochila",21,GOLD))
	grid=GridContainer.new()
	grid.columns=6
	left.add_child(grid)
	weight_label=txt("")
	left.add_child(weight_label)
	var row:=HBoxContainer.new()
	left.add_child(row)
	use_btn=btn("Usar","use",true)
	drop_btn=btn("Soltar unidad","drop")
	row.add_child(use_btn)
	row.add_child(drop_btn)
	left.add_child(txt("Arrastra entre casillas para intercambiar objetos.\nO selecciona uno y pulsa 1–6 para asignarlo a la barra.",14))
	var right:=VBoxContainer.new()
	right.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	var filters := HBoxContainer.new()
	right.add_child(filters)
	for label in ["Fabricación","Construcción"]:
		var tab := Button.new()
		tab.text = label
		tab.pressed.connect(change_category.bind(label))
		filters.add_child(tab)
	var quantity := OptionButton.new()
	for count in range(1,6):
		quantity.add_item("%d lote%s" % [count,"" if count == 1 else "s"])
	quantity.select(batches-1)
	quantity.item_selected.connect(change_batches)
	filters.add_child(quantity)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	right.add_child(scroll)
	recipes=VBoxContainer.new()
	recipes.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(recipes)
	refresh_pack()

func change_category(value: String) -> void:
	category = value
	refresh_pack()

func change_batches(index: int) -> void:
	batches = index+1
	refresh_pack()
