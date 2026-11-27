extends Node
signal changed
const Supplies = preload("res://resources/supplies.gd")
const SLOT_COUNT := 18
const HOTBAR_SIZE := 6
var selected: int = 0
var slots: Array[Dictionary] = []

func _init() -> void:
	for i: int in SLOT_COUNT:
		slots.append({})

func label(id: String) -> String:
	return Supplies.ITEMS[id][0] if Supplies.ITEMS.has(id) else "Manos libres"

func max_durability(id: String) -> int:
	return Supplies.ITEMS[id][3] if Supplies.ITEMS.has(id) else 0

func amount(id: String) -> int:
	var total := 0
	for slot: Dictionary in slots:
		if slot.get("id","") == id:
			total += int(slot.get("count",0))
	return total

func weight() -> float:
	var total := 0.0
	for slot: Dictionary in slots:
		if not slot.is_empty():
			total += float(Supplies.ITEMS[slot.id][1]) * int(slot.count)
	return total

func select_slot(i: int) -> void:
	if i >= 0 and i < slots.size() and i != selected:
		selected = i
		changed.emit()

func swap_slots(a: int, b: int) -> void:
	if a == b or mini(a,b) < 0 or maxi(a,b) >= slots.size() or slots[a].is_empty():
		return
	var old := slots[a]
	slots[a] = slots[b]
	slots[b] = old
	selected = b
	changed.emit()

func selected_item() -> String:
	return String(slots[selected].get("id",""))

func selected_count() -> int:
	return int(slots[selected].get("count",0))

func selected_durability() -> int:
	return int(slots[selected].get("durability",0))

func add_worn(id: String, durability: int) -> int:
	if max_durability(id) == 0 or durability <= 0:
		return 0
	return add_item(id,1,durability)

func add_item(id: String, n: int, durability: int = -1) -> int:
	var accepted := _insert(slots,id,n,durability)
	if accepted > 0:
		changed.emit()
	return accepted

func _insert(target: Array[Dictionary], id: String, n: int, durability: int = -1) -> int:
	if not Supplies.ITEMS.has(id) or n <= 0:
		return 0
	var remaining := n
	var limit: int = Supplies.ITEMS[id][2]
	var uses := max_durability(id)
	if uses > 0 and durability >= 0:
		uses = clampi(durability,1,uses)
	for slot: Dictionary in target:
		if slot.get("id","") == id:
			var added := mini(limit - int(slot.count),remaining)
			slot.count += added
			remaining -= added
			if remaining == 0:
				return n
	for i: int in target.size():
		if target[i].is_empty():
			var taken := mini(limit,remaining)
			target[i] = {"id":id,"count":taken,"durability":uses}
			remaining -= taken
			if remaining == 0:
				break
	return n-remaining

func remove_item(id: String, n: int) -> bool:
	if n <= 0 or not Supplies.ITEMS.has(id) or amount(id) < n:
		return false
	_take(slots,id,n)
	changed.emit()
	return true

func _take(target: Array[Dictionary], id: String, n: int) -> void:
	for offset: int in target.size():
		var i := (selected + offset) % target.size()
		var slot := target[i]
		if slot.get("id","") != id:
			continue
		var taken := mini(n,int(slot.count))
		slot.count -= taken
		n -= taken
		if slot.count <= 0:
			target[i] = {}
		if n == 0:
			break

func wear_tool() -> void:
	if max_durability(selected_item()) == 0:
		return
	slots[selected].durability -= 1
	if slots[selected].durability <= 0:
		slots[selected] = {}
	changed.emit()

func recipe_ids() -> Array[String]:
	var ids: Array[String] = []
	ids.assign(Supplies.RECIPES.keys())
	return ids

func recipe_text(id: String, batches: int = 1) -> String:
	if not Supplies.RECIPES.has(id):
		return ""
	var recipe: Dictionary = Supplies.RECIPES[id]
	var parts := PackedStringArray()
	for ingredient: String in recipe.needs:
		parts.append("%s %d/%d" % [label(ingredient),amount(ingredient),recipe.needs[ingredient]*batches])
	if recipe.get("hearth",false):
		parts.append("Junto al fuego")
	if recipe.get("bench",false):
		parts.append("En la mesa de trabajo")
	if int(recipe.get("yield",1)) > 1:
		parts.append("Produce %d" % recipe["yield"])
	var detail: String = recipe.get("detail","")
	return " · ".join(parts) if detail.is_empty() else " · ".join(parts)+"\n"+detail

func recipe_item(id: String) -> String:
	return str(Supplies.RECIPES.get(id,{}).get("output",id))

func recipe_output(id: String) -> int:
	return int(Supplies.RECIPES.get(id,{}).get("yield",1))

func recipe_category(id: String) -> String:
	return str(Supplies.RECIPES.get(id,{}).get("category","Suministros"))

func _craft_result(id: String, near_fire: bool, near_bench: bool, batches: int) -> Array[Dictionary]:
	if not Supplies.RECIPES.has(id) or batches < 1 or batches > 5:
		return []
	var recipe: Dictionary = Supplies.RECIPES[id]
	if (recipe.get("hearth",false) and not near_fire) or (recipe.get("bench",false) and not near_bench):
		return []
	var result: Array[Dictionary] = slots.duplicate(true)
	for ingredient: String in recipe.needs:
		var required: int = recipe.needs[ingredient]*batches
		if amount(ingredient) < required:
			return []
		_take(result,ingredient,required)
	var produced: int = recipe_output(id)*batches
	if _insert(result,recipe_item(id),produced) != produced:
		return []
	return result

func can_craft(id: String, near_fire: bool = false, near_bench: bool = false, batches: int = 1) -> bool:
	return not _craft_result(id,near_fire,near_bench,batches).is_empty()

func craft(id: String, near_fire: bool = false, near_bench: bool = false, batches: int = 1) -> bool:
	var result := _craft_result(id,near_fire,near_bench,batches)
	if result.is_empty():
		return false
	slots = result
	changed.emit()
	return true
