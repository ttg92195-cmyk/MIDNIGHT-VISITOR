extends Node
## Distance based visibility culling for far away props.
##
## Small objects (switches, batteries, furniture...) are hidden once the player
## moves away and shown again when they come closer (with a small hysteresis
## margin so nothing flickers at the border). Their colliders keep working, so
## gameplay is unchanged; the map fog hides the switch-over. This removes most
## of the per-frame draw calls caused by far away props, which is the main
## stutter source on mobile.

const UPDATE_INTERVAL := 0.3
const SKIP_NAME_SUBSTRINGS := ["house", "sky", "lights", "plane", "ground", "world", "terrain"]
const SIZE_TIERS := [
	[1.2, 14.0],   # max dimension < 1.2 m  -> hide beyond 14 m
	[3.0, 20.0],   # < 3 m                  -> hide beyond 20 m
	[6.0, 28.0],   # < 6 m                  -> hide beyond 28 m
]
const FAR_TIER_DISTANCE := 40.0
const SHOW_MARGIN := 4.0       # show again this many metres before the hide radius
const DESCEND_MIN_CHILDREN := 4  # containers with many children are split per child

var enabled := true

var _scene: Node = null
var _items: Array = []         # [{node: Node3D, r_hide: float, r_show: float}]
var _timer := 0.0

func _process(delta: float) -> void:
	if not enabled:
		return
	var cs := get_tree().current_scene
	if cs != _scene:
		_scene = cs
		_items.clear()
		call_deferred("_scan_scene")
	if _items.is_empty():
		return
	_timer += delta
	if _timer < UPDATE_INTERVAL:
		return
	_timer = 0.0
	var player: Node3D = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	for it in _items:
		var node: Node3D = it.node
		if not is_instance_valid(node) or not node.is_inside_tree():
			continue
		var d := player.global_position.distance_to(node.global_position)
		if node.visible and d > it.r_hide:
			node.visible = false
		elif not node.visible and d < it.r_show:
			node.visible = true

# == SCANNING ==

func _scan_scene() -> void:
	if _scene == null or get_tree().current_scene != _scene:
		return
	var root: Node = _scene.get_node_or_null("World/Static_Objects")
	if root == null:
		root = _scene.find_child("Static_Objects", true, false)
	if root == null:
		return
	_items.clear()
	var region: Node = root.get_node_or_null("NavigationRegion3D")
	if region != null:
		for child in region.get_children():
			if _is_skipped(child.name):
				continue
			if child.name in ["Interactable_Objects", "hideable_objects"]:
				for sub in child.get_children():
					if sub.name == "Switchs":
						for sw in sub.get_children():
							_add_candidate(sw)
					else:
						_add_candidate(sub)
			else:
				_add_candidate(child)
	for child in root.get_children():
		if child == region or _is_skipped(child.name):
			continue
		# Large containers (e.g. a "Roads" node holding many fence/road pieces)
		# are split one level down so each piece can be culled on its own.
		if child is Node3D and child.get_script() == null and child.get_child_count() >= DESCEND_MIN_CHILDREN:
			for sub in child.get_children():
				if _is_skipped(sub.name):
					continue
				_add_candidate(sub)
		else:
			_add_candidate(child)
	if OS.is_debug_build():
		print("DistanceCuller: %d props registered for distance culling" % _items.size())

func _add_candidate(node: Node) -> void:
	if not (node is Node3D) or node.name in ["Switchs"]:
		return
	if node.has_method("light_on") or node.has_method("light_off"):
		return
	var aabb := _merged_aabb(node)
	if aabb.size == Vector3.ZERO:
		return
	var max_dim: float = maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	var r_hide := FAR_TIER_DISTANCE
	for tier in SIZE_TIERS:
		if max_dim < tier[0]:
			r_hide = tier[1]
			break
	_items.append({
		"node": node,
		"r_hide": r_hide,
		"r_show": r_hide - SHOW_MARGIN,
	})

func _merged_aabb(node: Node) -> AABB:
	var merged := AABB()
	var found := false
	var stack: Array = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var aabb: AABB = mi.global_transform * mi.get_aabb()
			if not found:
				merged = aabb
				found = true
			else:
				merged = merged.merge(aabb)
		stack.append_array(n.get_children())
	return merged

func _is_skipped(name: String) -> bool:
	var lower := name.to_lower()
	for s in SKIP_NAME_SUBSTRINGS:
		if lower.contains(s):
			return true
	return false
