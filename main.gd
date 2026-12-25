extends Node3D

# Ohoom Ohoom - 2.5D Graybox Prototype
# Side-scrolling gameplay on the X/Y plane, with a fixed depth (Z).

const GRAVITY: float = 20.0
const JUMP_SPEED: float = 9.4
const MOVE_SPEED: float = 6.0
const TOTAL_CHICKS: int = 6

var bird: CharacterBody3D
var bird_body: MeshInstance3D
var bird_visual_root: Node3D
var bird_wing_left: Node3D
var bird_wing_right: Node3D
var chicks: Array[Node3D] = []
var cat: Node3D
var cat_direction: float = 1.0
var cat_speed: float = 2.1
var cat_left: float = -2.6
var cat_right: float = 1.8
var score: int = 0
var lives: int = 3
var invulnerable: bool = false
var game_over: bool = false
var world_time: float = 0.0
var hud: Label
var help_label: Label
var status_label: Label
var decorative_animals: Array[Node3D] = []
var cages_broken: int = 0


func _ready() -> void:
	_make_environment()
	_make_forest_background()
	_make_platform_course()
	_make_bird()
	_make_cages()
	_make_cat()
	_make_decorative_animals()
	_make_ui()
	_update_ui()


func _process(delta: float) -> void:
	world_time += delta
	_animate_bird()
	_animate_chicks(delta)
	_animate_cat(delta)
	_animate_background_animals()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(bird) or game_over or invulnerable:
		return

	var horizontal: float = Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left")
	if Input.is_key_pressed(KEY_D):
		horizontal = 1.0
	elif Input.is_key_pressed(KEY_A):
		horizontal = -1.0
	elif not Input.is_key_pressed(KEY_D) and not Input.is_key_pressed(KEY_A):
		if not Input.is_action_pressed("ui_right") and not Input.is_action_pressed("ui_left"):
			horizontal = 0.0

	bird.velocity.x = horizontal * MOVE_SPEED
	bird.velocity.z = 0.0
	if not bird.is_on_floor():
		bird.velocity.y -= GRAVITY * delta
	elif Input.is_key_just_pressed(KEY_SPACE) or Input.is_action_just_pressed("ui_accept"):
		bird.velocity.y = JUMP_SPEED

	bird.move_and_slide()
	bird.position.x = clampf(bird.position.x, -9.4, 9.4)
	bird.position.z = 0.0

	if bird.position.y < -5.0:
		_lose_life()
		return

	_check_cat_collision()


func _make_environment() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.48, 0.72, 0.82)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.88, 0.91)
	env.ambient_light_energy = 0.9
	world.environment = env
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38.0, -24.0, 0.0)
	sun.light_energy = 1.25
	add_child(sun)

	var camera := Camera3D.new()
	camera.name = "SideCamera25D"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 11.2
	camera.position = Vector3(0.0, 7.2, 23.0)
	camera.look_at(Vector3(0.0, 3.0, 0.0), Vector3.UP)
	camera.current = true
	add_child(camera)


func _make_forest_background() -> void:
	# Far forest layers are decorative only and never participate in collisions.
	_add_box(self, "DistantForestHaze", Vector3(0.0, 3.0, -8.0), Vector3(23.0, 11.0, 0.3), Color(0.49, 0.72, 0.67))
	for i in range(11):
		var x: float = -10.0 + float(i) * 2.0
		var trunk := _add_cylinder(self, "FarTreeTrunk", Vector3(x, 2.5 + float(i % 3) * 0.35, -6.5), 0.22, 5.5, Color(0.31, 0.23, 0.15))
		trunk.rotation.z = float((i % 3) - 1) * 0.07
		_add_sphere(self, "FarTreeCanopy", Vector3(x, 5.0 + float(i % 3) * 0.35, -6.7), Vector3(2.0, 2.3, 0.8), [Color(0.15, 0.39, 0.25), Color(0.19, 0.47, 0.29), Color(0.22, 0.52, 0.32)][i % 3])

	# A few layered leafy branches frame the playfield.
	for i in range(7):
		var x2: float = -9.0 + float(i) * 3.0
			var branch := _add_cylinder(self, "BackgroundBranch", Vector3(x2, 7.0, -4.8), 0.13, 4.2, Color(0.34, 0.22, 0.12))
		branch.rotation.z = 1.12
		_add_sphere(self, "LeafCluster", Vector3(x2 + 1.0, 7.8, -4.9), Vector3(1.2, 0.55, 0.65), Color(0.17, 0.48, 0.25))

	# Small waterfall and distant cabin add a sense of depth.
	_add_box(self, "DistantWaterfall", Vector3(7.8, 3.7, -7.2), Vector3(1.25, 5.4, 0.12), Color(0.30, 0.70, 0.82))
	_add_box(self, "DistantCabin", Vector3(-7.6, 5.0, -5.8), Vector3(2.0, 1.6, 0.9), Color(0.49, 0.29, 0.16))
	_add_box(self, "DistantCabinRoof", Vector3(-7.6, 6.0, -5.8), Vector3(2.5, 0.45, 1.1), Color(0.35, 0.18, 0.13))


func _make_platform_course() -> void:
	# Four distinct wooden tiers. Their tops are at 0.0, 1.8, 3.6 and 5.4.
	# Adjacent platforms overlap horizontally so the jump route is readable.
	_make_platform("Tier_1_Ground", Vector3(-6.0, -0.28, 0.0), Vector3(7.0, 0.56, 3.2), Color(0.43, 0.27, 0.15))
	_make_platform("Tier_2_CabinWalk", Vector3(-0.8, 1.52, 0.0), Vector3(6.6, 0.56, 3.0), Color(0.48, 0.30, 0.16))
	_make_platform("Tier_3_BranchWalk", Vector3(4.0, 3.32, 0.0), Vector3(6.6, 0.56, 3.0), Color(0.43, 0.28, 0.15))
	_make_platform("Tier_4_Treehouse", Vector3(1.9, 5.12, 0.0), Vector3(6.4, 0.56, 3.0), Color(0.51, 0.32, 0.17))

	# Plank tops and moss strips make the simple blockout easier to read.
	_make_moss_edge(Vector3(-6.0, 0.015, -0.05), 7.0)
	_make_moss_edge(Vector3(-0.8, 1.815, -0.05), 6.6)
	_make_moss_edge(Vector3(4.0, 3.615, -0.05), 6.6)
	_make_moss_edge(Vector3(1.9, 5.415, -0.05), 6.4)

	# Chunky tree supports and little cabin structures are visual only.
	for p in [Vector3(-8.2, -0.1, -0.2), Vector3(-3.7, -0.1, -0.2), Vector3(-2.8, 1.7, -0.2), Vector3(1.1, 1.7, -0.2), Vector3(1.1, 3.5, -0.2), Vector3(6.7, 3.5, -0.2), Vector3(-0.7, 5.3, -0.2), Vector3(4.5, 5.3, -0.2)]:
		_add_cylinder(self, "TreehouseSupport", Vector3(p.x, p.y - 1.0, -0.7), 0.22, 2.0, Color(0.31, 0.20, 0.12))

	_make_cabin(Vector3(-7.0, 0.0, -0.9), 1.55)
	_make_cabin(Vector3(0.8, 1.8, -0.9), 1.15)
	_make_cabin(Vector3(5.8, 3.6, -0.9), 1.05)
	_make_cabin(Vector3(-0.2, 5.4, -0.9), 1.15)

	# Small non-colliding step logs visually hint at the route between tiers.
	_add_box(self, "StepLog_A", Vector3(-3.0, 0.75, 0.5), Vector3(1.5, 0.22, 1.5), Color(0.55, 0.35, 0.19))
	_add_box(self, "StepLog_B", Vector3(2.0, 2.55, 0.5), Vector3(1.5, 0.22, 1.5), Color(0.55, 0.35, 0.19))
	_add_box(self, "StepLog_C", Vector3(1.3, 4.35, 0.5), Vector3(1.5, 0.22, 1.5), Color(0.55, 0.35, 0.19))


func _make_platform(label: String, pos: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = label
	body.position = pos
	add_child(body)

	var mesh := BoxMesh.new()
	mesh.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	visual.material_override = mat
	body.add_child(visual)

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)

	# Front-facing log grain strips.
	for i in range(int(size.x / 1.1)):
		var plank_line := _add_box(body, "WoodGrain", Vector3(-size.x * 0.5 + 0.6 + float(i) * 1.1, 0.0, size.z * 0.5 + 0.012), Vector3(0.025, size.y * 0.72, 0.025), Color(0.30, 0.18, 0.10))
		plank_line.position.z = size.z * 0.5 + 0.012


func _make_moss_edge(pos: Vector3, width: float) -> void:
	_add_box(self, "MossStrip", pos, Vector3(width, 0.10, 3.08), Color(0.22, 0.48, 0.22))
	for i in range( int(width / 1.4) + 1):
		var x: float = pos.x - width * 0.5 + 0.6 + float(i) * 1.4
		_add_sphere(self, "MossTuft", Vector3(x, pos.y + 0.12, -1.1), Vector3(0.45, 0.20, 0.42), Color(0.25, 0.55, 0.23))


func _make_cabin(pos: Vector3, scale_value: float) -> void:
	_add_box(self, "WoodenHut", pos + Vector3(0.0, 0.9 * scale_value, -0.8), Vector3(2.1 * scale_value, 1.55 * scale_value, 1.2), Color(0.56, 0.34, 0.19))
	_add_box(self, "HutRoof", pos + Vector3(0.0, 1.82 * scale_value, -0.8), Vector3(2.55 * scale_value, 0.35 * scale_value, 1.5), Color(0.35, 0.18, 0.13))
	_add_box(self, "HutDoor", pos + Vector3(0.0, 0.48 * scale_value, -0.16), Vector3(0.48 * scale_value, 0.95 * scale_value, 0.08), Color(0.25, 0.15, 0.10))
	_add_box(self, "HutWindow", pos + Vector3(0.68 * scale_value, 1.0 * scale_value, -0.14), Vector3(0.34 * scale_value, 0.34 * scale_value, 0.08), Color(0.96, 0.70, 0.29))


func _make_bird() -> void:
	bird = CharacterBody3D.new()
	bird.name = "OhoomOhoom_Bird"
	bird.position = Vector3(-8.6, 0.06, 0.0)
	bird.floor_snap_length = 0.25
	add_child(bird)
	bird_visual_root = Node3D.new()
	bird_visual_root.name = "BirdVisuals"
	bird.add_child(bird_visual_root)

	bird_body = _add_sphere(bird_visual_root, "BlueBirdBody", Vector3(0.0, 0.63, 0.0), Vector3(0.88, 0.92, 0.82), Color(0.05, 0.39, 0.91))
	_add_sphere(bird_visual_root, "BlueBirdHead", Vector3(0.12, 1.15, -0.12), Vector3(0.65, 0.67, 0.64), Color(0.06, 0.49, 1.0))
	_add_sphere(bird_visual_root, "WhiteBelly", Vector3(0.0, 0.48, 0.39), Vector3(0.55, 0.57, 0.28), Color(0.91, 0.94, 0.92))
	_add_sphere(bird_visual_root, "Beak", Vector3(0.58, 1.08, -0.23), Vector3(0.32, 0.18, 0.24), Color(1.0, 0.57, 0.08))
	_add_sphere(bird_visual_root, "EyeWhite", Vector3(0.36, 1.30, -0.45), Vector3(0.17, 0.20, 0.09), Color.WHITE)
	_add_sphere(bird_visual_root, "EyePupil", Vector3(0.40, 1.30, -0.53), Vector3(0.075, 0.10, 0.045), Color(0.04, 0.07, 0.12))
	bird_wing_left = _make_wing(bird_visual_root, Vector3(-0.48, 0.78, 0.05))
	bird_wing_right = _make_wing(bird_visual_root, Vector3(0.46, 0.78, 0.05))
	_add_cylinder(bird_visual_root, "LeftLeg", Vector3(-0.20, 0.12, -0.02), 0.055, 0.30, Color(1.0, 0.55, 0.07))
	_add_cylinder(bird_visual_root, "RightLeg", Vector3(0.20, 0.12, -0.02), 0.055, 0.30, Color(1.0, 0.55, 0.07))

	var hitbox := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.35
	hitbox.shape = capsule
	hitbox.position = Vector3(0.0, 0.70, 0.0)
	bird.add_child(hitbox)


func _make_wing(parent: Node3D, pos: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	parent.add_child(pivot)
	_add_sphere(pivot, "Wing", Vector3(0.0, 0.0, 0.0), Vector3(0.32, 0.18, 0.46), Color(0.02, 0.30, 0.78))
	return pivot


func _animate_bird() -> void:
	if not is_instance_valid(bird):
		return
	var moving: bool = absf(bird.velocity.x) > 0.2
	var airborne: bool = not bird.is_on_floor()
	if is_instance_valid(bird_wing_left):
		bird_wing_left.rotation.z = sin(world_time * (15.0 if airborne else 8.0)) * (0.55 if airborne else 0.20)
	if is_instance_valid(bird_wing_right):
		bird_wing_right.rotation.z = -sin(world_time * (15.0 if airborne else 8.0)) * (0.55 if airborne else 0.20)
	if is_instance_valid(bird_body):
		bird_body.position.y = 0.63 + (sin(world_time * 13.0) * 0.045 if moving and not airborne else 0.0)
	if bird.velocity.x < -0.1:
		bird_visual_root.scale.x = -1.0
	elif bird.velocity.x > 0.1:
		bird_visual_root.scale.x = 1.0


func _make_cages() -> void:
	# Three cages, each releases two chicks on contact.
	_create_cage(Vector3(-0.2, 1.86, -0.25), 2)
	_create_cage(Vector3(5.4, 3.66, -0.25), 2)
	_create_cage(Vector3(1.0, 5.46, -0.25), 2)


func _create_cage(pos: Vector3, chick_count: int) -> void:
	var cage := Node3D.new()
	cage.name = "BreakableChickCage"
	cage.position = pos
	add_child(cage)
	_add_box(cage, "CageWoodBase", Vector3(0.0, 0.12, 0.0), Vector3(1.35, 0.20, 1.0), Color(0.48, 0.29, 0.15))
	_add_box(cage, "CageWoodTop", Vector3(0.0, 1.48, 0.0), Vector3(1.35, 0.16, 1.0), Color(0.48, 0.29, 0.15))
	for x in [-0.62, 0.62]:
		for z in [-0.43, 0.43]:
			_add_cylinder(cage, "CageCorner", Vector3(x, 0.80, z), 0.055, 1.35, Color(0.35, 0.25, 0.16))
	for i in range(4):
		var xbar: float = -0.42 + float(i) * 0.28
		_add_cylinder(cage, "CageBarFront", Vector3(xbar, 0.80, -0.46), 0.025, 1.28, Color(0.67, 0.66, 0.57))
		_add_cylinder(cage, "CageBarBack", Vector3(xbar, 0.80, 0.46), 0.025, 1.28, Color(0.67, 0.66, 0.57))

	var area := Area3D.new()
	area.name = "CageTrigger"
	area.position = Vector3(0.0, 0.8, 0.0)
	area.collision_layer = 0
	area.collision_mask = 1
	cage.add_child(area)
	var trigger := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.55, 1.8, 1.4)
	trigger.shape = box
	area.add_child(trigger)
	area.body_entered.connect(_on_cage_body_entered.bind(cage, chick_count))


func _on_cage_body_entered(body: Node3D, cage: Node3D, chick_count: int) -> void:
	if body != bird or not is_instance_valid(cage) or cage.is_queued_for_deletion():
		return
	cages_broken += 1
	var release_position: Vector3 = cage.global_position
	cage.queue_free()
	for i in range(chick_count):
		_create_following_chick(release_position + Vector3((float(i) - 0.5) * 0.55, 0.0, 0.1))
	score += 100
	status_label.text = "قفس شکست! جوجه‌ها آزاد شدند!"
	_update_ui()


func _create_following_chick(pos: Vector3) -> void:
	var chick := Node3D.new()
	chick.name = "RescuedChick_%d" % (chicks.size() + 1)
	chick.position = pos
	chick.set_meta("following", true)
	chick.set_meta("follow_index", chicks.size())
	add_child(chick)
	_add_sphere(chick, "ChickBody", Vector3(0.0, 0.32, 0.0), Vector3(0.46, 0.48, 0.43), Color(1.0, 0.79, 0.12))
	_add_sphere(chick, "ChickHead", Vector3(0.08, 0.62, -0.10), Vector3(0.34, 0.34, 0.33), Color(1.0, 0.86, 0.22))
	_add_sphere(chick, "ChickBeak", Vector3(0.37, 0.58, -0.20), Vector3(0.16, 0.09, 0.12), Color(1.0, 0.48, 0.04))
	_add_sphere(chick, "ChickEye", Vector3(0.23, 0.70, -0.34), Vector3(0.055, 0.065, 0.035), Color(0.08, 0.08, 0.08))
	chicks.append(chick)


func _animate_chicks(delta: float) -> void:
	if not is_instance_valid(bird):
		return
	for i in range(chicks.size()):
		var chick := chicks[i]
		if not is_instance_valid(chick):
			continue
		var spacing: float = 0.82 + float(i % 3) * 0.18
		var row: float = float(i / 3)
		var target := bird.global_position + Vector3(-1.0 - spacing * float(i % 3), -0.05 - row * 0.06, 0.15 + row * 0.35)
		chick.global_position = chick.global_position.lerp(target, minf(delta * 4.5, 1.0))
		chick.position.y += absf(sin(world_time * 8.0 + float(i))) * 0.018
		chick.rotation.z = sin(world_time * 6.0 + float(i)) * 0.05


func _make_cat() -> void:
	cat = Node3D.new()
	cat.name = "PatrollingCat"
	cat.position = Vector3(-2.2, 1.86, 0.15)
	add_child(cat)
	_add_sphere(cat, "CatBody", Vector3(0.0, 0.46, 0.0), Vector3(1.0, 0.68, 0.72), Color(0.63, 0.31, 0.17))
	_add_sphere(cat, "CatHead", Vector3(0.45, 0.82, -0.08), Vector3(0.62, 0.58, 0.60), Color(0.78, 0.42, 0.22))
	_add_sphere(cat, "CatMuzzle", Vector3(0.78, 0.68, -0.35), Vector3(0.28, 0.20, 0.20), Color(0.94, 0.78, 0.62))
	_add_sphere(cat, "CatEye", Vector3(0.62, 0.94, -0.40), Vector3(0.07, 0.11, 0.04), Color(0.06, 0.06, 0.05))
	_add_sphere(cat, "CatEarL", Vector3(0.18, 1.25, -0.05), Vector3(0.18, 0.28, 0.18), Color(0.67, 0.32, 0.18))
	_add_sphere(cat, "CatEarR", Vector3(0.70, 1.25, -0.05), Vector3(0.18, 0.28, 0.18), Color(0.67, 0.32, 0.18))
	var cat_tail := _add_cylinder(cat, "CatTail", Vector3(-0.72, 0.74, 0.12), 0.09, 1.1, Color(0.63, 0.31, 0.17))
	cat_tail.rotation.z = 1.0
	for x in [-0.45, 0.35]:
		_add_cylinder(cat, "CatLeg", Vector3(x, 0.12, 0.0), 0.09, 0.42, Color(0.49, 0.25, 0.16))


func _animate_cat(delta: float) -> void:
	if not is_instance_valid(cat):
		return
	cat.position.x += cat_direction * cat_speed * delta
	if cat.position.x > cat_right:
		cat.position.x = cat_right
		cat_direction = -1.0
	elif cat.position.x < cat_left:
		cat.position.x = cat_left
		cat_direction = 1.0
	cat.scale.x = 1.0 if cat_direction > 0.0 else -1.0
	cat.position.y = 1.86 + absf(sin(world_time * 8.0)) * 0.025


func _check_cat_collision() -> void:
	if not is_instance_valid(cat):
		return
	if absf(bird.position.y - cat.position.y) < 0.95 and absf(bird.position.x - cat.position.x) < 0.95:
		_lose_life()


func _lose_life() -> void:
	if invulnerable or game_over:
		return
	lives -= 1
	invulnerable = true
	bird.velocity = Vector3.ZERO
	bird.position = Vector3(-8.6, 0.06, 0.0)
	_update_ui()
	if lives <= 0:
		game_over = true
		status_label.text = "اوهوم اوهوم خسته شد! مرحله تمام شد."
		return
	status_label.text = "گربه گرفتت! چند لحظه استراحت..."
	await get_tree().create_timer(1.5).timeout
	if is_instance_valid(bird) and not game_over:
		invulnerable = false
		status_label.text = "دوباره تلاش کن؛ جوجه‌ها منتظرند!"
		_update_ui()


func _make_decorative_animals() -> void:
	# These woodland creatures are scenery only: no collision, no gameplay effect.
	for i in range(3):
		var deer := Node3D.new()
		deer.name = "BackgroundDeer_%d" % i
		deer.position = Vector3(-7.0 + float(i) * 6.0, 0.5 + float(i % 2) * 1.4, -5.0)
		add_child(deer)
		_add_sphere(deer, "DeerBody", Vector3.ZERO, Vector3(0.85, 0.48, 0.38), Color(0.55, 0.34, 0.18))
		_add_sphere(deer, "DeerHead", Vector3(0.52, 0.43, -0.04), Vector3(0.36, 0.38, 0.32), Color(0.62, 0.40, 0.22))
		_add_cylinder(deer, "DeerLeg1", Vector3(-0.38, -0.45, 0.0), 0.055, 0.55, Color(0.34, 0.23, 0.15))
		_add_cylinder(deer, "DeerLeg2", Vector3(0.35, -0.45, 0.0), 0.055, 0.55, Color(0.34, 0.23, 0.15))
		deer.set_meta("base_x", deer.position.x)
		deer.set_meta("phase", float(i) * 1.7)
		decorative_animals.append(deer)

	for i in range(4):
		var butterfly := Node3D.new()
		butterfly.name = "BackgroundButterfly_%d" % i
		butterfly.position = Vector3(-8.0 + float(i) * 5.0, 6.0 + float(i % 2), -3.8)
		add_child(butterfly)
		_add_sphere(butterfly, "ButterflyBody", Vector3.ZERO, Vector3(0.10, 0.24, 0.08), Color(0.16, 0.16, 0.17))
		_add_sphere(butterfly, "ButterflyWingL", Vector3(-0.18, 0.04, 0.0), Vector3(0.25, 0.18, 0.07), Color(0.94, 0.46, 0.70))
		_add_sphere(butterfly, "ButterflyWingR", Vector3(0.18, 0.04, 0.0), Vector3(0.25, 0.18, 0.07), Color(0.97, 0.76, 0.24))
		butterfly.set_meta("base_x", butterfly.position.x)
		butterfly.set_meta("base_y", butterfly.position.y)
		butterfly.set_meta("phase", float(i) * 1.2)
		decorative_animals.append(butterfly)


func _animate_background_animals() -> void:
	for animal in decorative_animals:
		if not is_instance_valid(animal):
			continue
		var phase: float = float(animal.get_meta("phase", 0.0))
		var base_x: float = float(animal.get_meta("base_x", animal.position.x))
		var base_y: float = float(animal.get_meta("base_y", animal.position.y))
		animal.position.x = base_x + sin(world_time * 0.45 + phase) * 0.55
		animal.position.y = base_y + sin(world_time * 1.8 + phase) * 0.10


func _make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(16.0, 14.0)
	panel.add_theme_stylebox_override("panel", _make_panel_style())
	layer.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	panel.add_child(column)

	hud = Label.new()
	hud.add_theme_font_size_override("font_size", 22)
	hud.add_theme_color_override("font_color", Color(0.97, 0.96, 0.82))
	column.add_child(hud)

	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 17)
	status_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.64))
	column.add_child(status_label)

	help_label = Label.new()
	help_label.anchor_left = 0.0
	help_label.anchor_top = 1.0
	help_label.anchor_right = 1.0
	help_label.anchor_bottom = 1.0
	help_label.offset_left = 18.0
	help_label.offset_top = -42.0
	help_label.offset_right = -18.0
	help_label.offset_bottom = -12.0
	help_label.text = "حرکت: A / D یا ← →     پرش: Space     قفس‌ها را بشکن و جوجه‌ها را نجات بده"
	help_label.add_theme_font_size_override("font_size", 17)
	help_label.add_theme_color_override("font_color", Color(0.10, 0.16, 0.12))
	layer.add_child(help_label)


func _make_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.16, 0.13, 0.82)
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


func _update_ui() -> void:
	if not is_instance_valid(hud):
		return
	hud.text = "اوهوم اوهوم   |   جوجه‌های نجات‌یافته: %d/%d   |   امتیاز: %d   |   جان: %d" % [chicks.size(), TOTAL_CHICKS, score, lives]
	if is_instance_valid(status_label) and status_label.text.is_empty():
		status_label.text = "سه قفس در چهار طبقه پنهان شده‌اند!"


func _add_box(parent: Node3D, label: String, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.position = pos
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	instance.material_override = material
	parent.add_child(instance)
	return instance


func _add_sphere(parent: Node3D, label: String, pos: Vector3, scale_value: Vector3, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.position = pos
	instance.scale = scale_value * 2.0
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
	instance.material_override = material
	parent.add_child(instance)
	return instance


func _add_cylinder(parent: Node3D, label: String, pos: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.position = pos
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	instance.material_override = material
	parent.add_child(instance)
	return instance
