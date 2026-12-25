extends Node3D

const CHICK_COUNT := 5
const FIELD_X := 8.0
const FIELD_Z := 7.0
const BIRD_SPEED := 5.0
const GRAVITY := 20.0
const JUMP_SPEED := 7.0

var bird: CharacterBody3D
var chicks: Array[Node3D] = []
var cat: Node3D
var score := 0
var lives := 3
var invulnerable := false
var game_over := false
var hud: Label
var message: Label
var world_time := 0.0
var camera: Camera3D


func _ready() -> void:
	_make_world()
	_make_bird()
	_make_chicks()
	_make_cat()
	_make_ui()
	_update_ui()


func _process(delta: float) -> void:
	world_time += delta

	if is_instance_valid(cat):
		cat.position.x = sin(world_time * 0.65) * 5.0
		cat.rotation.y = 0.0 if cos(world_time * 0.65) > 0.0 else PI

	if is_instance_valid(bird):
		# Keep the camera above and behind the bird, looking toward the playfield.
		var desired := bird.global_position + Vector3(0.0, 10.5, 12.0)
		camera.global_position = camera.global_position.lerp(desired, min(delta * 5.0, 1.0))
		camera.look_at(bird.global_position + Vector3(0.0, 0.5, 0.0), Vector3.UP)

	for i in range(chicks.size()):
		var chick := chicks[i]
		if not is_instance_valid(chick):
			continue
		if chick.get_meta("following", false):
			var target := bird.global_position + Vector3(
				-1.0 - float(i % 3) * 0.55,
				0.0,
				1.1 + float(i) * 0.55
			)
			chick.global_position = chick.global_position.lerp(target, min(delta * 3.5, 1.0))
			chick.position.y = 0.25 + abs(sin(world_time * 7.0 + float(i))) * 0.08
		else:
			chick.rotation.y = sin(world_time * 1.5 + float(i)) * 0.15


func _physics_process(delta: float) -> void:
	if not is_instance_valid(bird) or invulnerable or game_over:
		return

	var input_dir := Vector2(
		Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
		Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
	)

	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_S):
		input_dir = Vector2(
			float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
			float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))
		)

	var direction := Vector3(input_dir.x, 0.0, input_dir.y).normalized()
	bird.velocity.x = direction.x * BIRD_SPEED
	bird.velocity.z = direction.z * BIRD_SPEED

	if not bird.is_on_floor():
		bird.velocity.y -= GRAVITY * delta
	elif Input.is_action_just_pressed("ui_accept"):
		bird.velocity.y = JUMP_SPEED

	bird.move_and_slide()
	bird.position.x = clamp(bird.position.x, -FIELD_X, FIELD_X)
	bird.position.z = clamp(bird.position.z, -FIELD_Z, FIELD_Z)

	if is_instance_valid(cat) and bird.global_position.distance_to(cat.global_position) < 1.15:
		_hit_by_cat()
		return

	for chick in chicks:
		if is_instance_valid(chick) and not chick.get_meta("following", false):
			if bird.global_position.distance_to(chick.global_position) < 1.0:
				chick.set_meta("following", true)
				_update_ui()

	if bird.global_position.distance_to(Vector3(0.0, 0.0, -5.8)) < 1.8:
		_deliver_chicks()


func _make_world() -> void:
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.48, 0.75, 0.91)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.8, 0.86, 1.0)
	environment.ambient_light_energy = 0.8
	env.environment = environment
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -25.0, 0.0)
	sun.light_energy = 1.2
	add_child(sun)

	# A visible floor AND a matching physics body. The old prototype only
	# created a mesh here, so the CharacterBody3D fell through the scenery.
	var floor_body := StaticBody3D.new()
	floor_body.name = "GrassFloor"
	floor_body.position = Vector3(0.0, -0.35, 0.0)
	add_child(floor_body)

	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(19.0, 0.6, 17.0)
	var floor_visual := MeshInstance3D.new()
	floor_visual.mesh = floor_mesh
	var grass_mat := StandardMaterial3D.new()
	grass_mat.albedo_color = Color(0.28, 0.62, 0.27)
	floor_visual.material_override = grass_mat
	floor_body.add_child(floor_visual)

	var floor_collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = floor_mesh.size
	floor_collision.shape = floor_shape
	floor_body.add_child(floor_collision)

	_box("Home", Vector3(0.0, 0.25, -6.0), Vector3(3.5, 1.1, 1.5), Color(0.75, 0.42, 0.2))
	_box("HomeRoof", Vector3(0.0, 1.15, -6.0), Vector3(4.0, 0.45, 1.9), Color(0.55, 0.18, 0.13))

	for x in [-8.5, 8.5]:
		_box("Fence", Vector3(x, 0.45, 0.0), Vector3(0.3, 1.5, 16.0), Color(0.55, 0.34, 0.18))
	for z in [-7.8, 7.8]:
		_box("Fence", Vector3(0.0, 0.45, z), Vector3(17.0, 1.5, 0.3), Color(0.55, 0.34, 0.18))

	for p in [Vector3(-6, 0, -4), Vector3(6, 0, -3), Vector3(-6, 0, 5), Vector3(6, 0, 5)]:
		_make_tree(p)

	camera = Camera3D.new()
	camera.position = Vector3(0.0, 10.5, 12.0)
	camera.rotation_degrees = Vector3(-38.0, 0.0, 0.0)
	camera.current = true
	add_child(camera)


func _box(label: String, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	instance.material_override = mat
	add_child(instance)
	return instance


func _make_tree(pos: Vector3) -> void:
	_box("TreeTrunk", pos + Vector3(0.0, 0.8, 0.0), Vector3(0.45, 1.6, 0.45), Color(0.35, 0.2, 0.1))
	var crown := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	crown.mesh = sphere
	crown.position = pos + Vector3(0.0, 2.0, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.42, 0.16)
	crown.material_override = mat
	add_child(crown)


func _make_bird() -> void:
	bird = CharacterBody3D.new()
	bird.name = "OhoomOhoom"
	add_child(bird)

	_sphere(bird, Vector3(0, 0.55, 0), Vector3(0.75, 0.65, 0.9), Color(0.05, 0.42, 0.95))
	_sphere(bird, Vector3(0, 0.9, -0.55), Vector3(0.48, 0.45, 0.48), Color(0.08, 0.52, 1.0))
	_sphere(bird, Vector3(0, 0.78, -0.98), Vector3(0.24, 0.13, 0.22), Color(1.0, 0.62, 0.05))
	_sphere(bird, Vector3(-0.22, 1.0, -0.82), Vector3(0.07, 0.07, 0.07), Color.WHITE)
	_sphere(bird, Vector3(0.22, 1.0, -0.82), Vector3(0.07, 0.07, 0.07), Color.WHITE)

	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.42
	shape.height = 1.25
	collision.shape = shape
	collision.position.y = 0.62
	bird.add_child(collision)


func _sphere(parent: Node3D, pos: Vector3, scale_value: Vector3, color: Color) -> void:
	var instance := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	instance.mesh = mesh
	instance.position = pos
	instance.scale = scale_value * 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	instance.material_override = mat
	parent.add_child(instance)


func _make_chicks() -> void:
	var positions := [
		Vector3(-4, 0.25, -1),
		Vector3(-2, 0.25, 3),
		Vector3(2, 0.25, 2),
		Vector3(4, 0.25, -2),
		Vector3(0, 0.25, 5)
	]
	for i in range(CHICK_COUNT):
		var chick := Node3D.new()
		chick.name = "Chick_%d" % (i + 1)
		chick.position = positions[i]
		chick.set_meta("following", false)
		add_child(chick)
		_sphere(chick, Vector3(0, 0.25, 0), Vector3(0.36, 0.36, 0.36), Color(1.0, 0.83, 0.18))
		_sphere(chick, Vector3(0, 0.48, -0.22), Vector3(0.24, 0.23, 0.24), Color(1.0, 0.88, 0.3))
		_sphere(chick, Vector3(0, 0.43, -0.43), Vector3(0.13, 0.08, 0.12), Color(1.0, 0.48, 0.05))
		chicks.append(chick)


func _make_cat() -> void:
	cat = Node3D.new()
	cat.name = "Cat"
	cat.position = Vector3(-5.0, 0.35, 0.0)
	add_child(cat)
	_sphere(cat, Vector3(0, 0.35, 0), Vector3(0.75, 0.55, 1.0), Color(0.35, 0.28, 0.3))
	_sphere(cat, Vector3(0, 0.7, -0.58), Vector3(0.5, 0.48, 0.5), Color(0.42, 0.34, 0.36))
	_sphere(cat, Vector3(-0.28, 1.05, -0.8), Vector3(0.18, 0.3, 0.16), Color(0.42, 0.34, 0.36))
	_sphere(cat, Vector3(0.28, 1.05, -0.8), Vector3(0.18, 0.3, 0.16), Color(0.42, 0.34, 0.36))


func _make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	hud = Label.new()
	hud.position = Vector2(20, 16)
	hud.add_theme_font_size_override("font_size", 24)
	hud.add_theme_color_override("font_color", Color(0.08, 0.1, 0.12))
	layer.add_child(hud)

	message = Label.new()
	message.position = Vector2(20, 54)
	message.add_theme_font_size_override("font_size", 18)
	message.add_theme_color_override("font_color", Color(0.08, 0.1, 0.12))
	layer.add_child(message)


func _update_ui() -> void:
	var following := 0
	for chick in chicks:
		if is_instance_valid(chick) and chick.get_meta("following", false):
			following += 1
	if is_instance_valid(hud):
		hud.text = "اوهوم اوهوم | جوجه‌ها: %d/%d | امتیاز: %d | جان: %d" % [following, CHICK_COUNT, score, lives]
	if is_instance_valid(message) and not game_over:
		message.text = "حرکت: WASD یا کلیدهای جهت‌دار | پرش: Space | جوجه‌ها را به خانه ببر!"


func _deliver_chicks() -> void:
	var delivered := 0
	for chick in chicks:
		if is_instance_valid(chick) and chick.get_meta("following", false):
			chick.queue_free()
			delivered += 1
	if delivered > 0:
		score += delivered * 100
		_update_ui()
		if score >= CHICK_COUNT * 100:
			message.text = "آفرین! همه جوجه‌ها به خانه رسیدند! برای بازی دوباره پنجره را ببند."
			game_over = true


func _hit_by_cat() -> void:
	if invulnerable or game_over:
		return
	lives -= 1
	invulnerable = true
	bird.global_position = Vector3(0.0, 0.1, 0.0)
	bird.velocity = Vector3.ZERO

	# Let the player recover briefly, then resume play if lives remain.
	if lives <= 0:
		game_over = true
		message.text = "اوهوم اوهوم بیهوش شد! بازی تمام شد."
		_update_ui()
		message.text = "اوهوم اوهوم بیهوش شد! بازی تمام شد."
		return

	_update_ui()
	message.text = "اوه! گربه گرفتت! چند لحظه استراحت..."
	await get_tree().create_timer(2.0).timeout
	if is_instance_valid(bird) and not game_over:
		invulnerable = false
		_update_ui()
