extends Node3D

func _ready() -> void:
    _setup_input()
    _make_world()
    _make_rescue_mission()
    _make_hud()
    _make_combat_ui()

func _setup_input() -> void:
    _add_key("move_forward", KEY_W)
    _add_key("move_back", KEY_S)
    _add_key("move_left", KEY_A)
    _add_key("move_right", KEY_D)
    _add_key("jump", KEY_SPACE)
    _add_key("run", KEY_SHIFT)
    if not InputMap.has_action("attack"):
        InputMap.add_action("attack")
    if not InputMap.has_action("aim"):
        InputMap.add_action("aim")
    _add_key("interact", KEY_E)

func _add_key(action: String, key: Key) -> void:
    if not InputMap.has_action(action):
        InputMap.add_action(action)
    var event := InputEventKey.new()
    event.physical_keycode = key
    InputMap.action_add_event(action, event)

func _make_world() -> void:
    var ground := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(180, 180)
    ground.mesh = plane
    ground.position.y = -0.08
    var ground_mat := StandardMaterial3D.new()
    ground_mat.albedo_color = Color(0.19, 0.27, 0.19)
    ground_mat.roughness = 1.0
    ground.material_override = ground_mat
    add_child(ground)

    var ground_body := StaticBody3D.new()
    var ground_collision := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size = Vector3(180, 0.2, 180)
    ground_collision.shape = box
    ground_collision.position.y = -0.1
    ground_body.add_child(ground_collision)
    add_child(ground_body)

    _add_road(Vector3(0, 0.01, -12), Vector3(100, 0.04, 9))
    _add_road(Vector3(-24, 0.02, 0), Vector3(8, 0.04, 100))

    # Small first district: buildings, warehouses and trees.
    for i in range(7):
        _building(Vector3(-30 + i * 10, 0, -29), Vector3(7, 8 + (i % 3) * 3, 8), Color(0.43, 0.45, 0.48))
        _building(Vector3(-30 + i * 10, 0, 25), Vector3(8, 6 + (i % 2) * 4, 9), Color(0.55, 0.39, 0.27))
    for i in range(12):
        _tree(Vector3(-48 + i * 8, 0, 42 + (i % 3) * 5))
        _tree(Vector3(48 - i * 8, 0, -43 - (i % 2) * 6))

    _building(Vector3(27, 0, 0), Vector3(15, 12, 18), Color(0.31, 0.35, 0.39))
    _building(Vector3(29, 0, -22), Vector3(18, 7, 12), Color(0.38, 0.39, 0.41))
    _sunlight()

func _add_road(pos: Vector3, size: Vector3) -> void:
    var road := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    road.mesh = mesh
    road.position = pos
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.12, 0.13, 0.14)
    mat.roughness = 0.95
    road.material_override = mat
    add_child(road)

func _building(pos: Vector3, size: Vector3, color: Color) -> void:
    var body := StaticBody3D.new()
    body.position = pos + Vector3(0, size.y / 2.0, 0)
    var mesh_instance := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    mesh_instance.mesh = mesh
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mat.roughness = 0.88
    mesh_instance.material_override = mat
    body.add_child(mesh_instance)
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    collision.shape = shape
    body.add_child(collision)
    add_child(body)

func _tree(pos: Vector3) -> void:
    var trunk := MeshInstance3D.new()
    var cylinder := CylinderMesh.new()
    cylinder.top_radius = 0.22
    cylinder.bottom_radius = 0.32
    cylinder.height = 2.2
    trunk.mesh = cylinder
    trunk.position = pos + Vector3(0, 1.1, 0)
    var bark := StandardMaterial3D.new()
    bark.albedo_color = Color(0.25, 0.16, 0.09)
    trunk.material_override = bark
    add_child(trunk)

    var crown := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 1.25
    sphere.height = 2.2
    crown.mesh = sphere
    crown.position = pos + Vector3(0, 2.7, 0)
    var leaves := StandardMaterial3D.new()
    leaves.albedo_color = Color(0.12, 0.28, 0.13)
    crown.material_override = leaves
    add_child(crown)

func _sunlight() -> void:
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -32, 0)
    sun.light_energy = 1.2
    sun.shadow_enabled = true
    add_child(sun)


func _make_hud() -> void:
    var hud_layer := CanvasLayer.new()
    hud_layer.set_script(load("res://scripts/hud.gd"))
    hud_layer.player = get_node("Player")
    add_child(hud_layer)


var hostage: Node3D
var mission_complete := false
var mission_label: Label

func _process(_delta: float) -> void:
    _process_combat_ui()
    if mission_complete or not is_instance_valid(hostage):
        return
    var player := get_node_or_null("Player") as Node3D
    if player == null:
        return
    var distance := player.global_position.distance_to(hostage.global_position)
    if distance <= 2.8:
        mission_label.text = "اقتربت من الرهينة — اضغط E أو زر إنقاذ"
        if Input.is_action_just_pressed("interact"):
            _complete_rescue()
    else:
        mission_label.text = "المهمة: إنقاذ الرهينة  |  المسافة: %d متر" % int(distance)

func _make_rescue_mission() -> void:
    # Warehouse destination: an open-front room the player can enter.
    var floor_mat := _material(Color(0.22, 0.23, 0.24))
    var wall_mat := _material(Color(0.30, 0.32, 0.34))
    var trim_mat := _material(Color(0.12, 0.14, 0.16))
    _mission_box(Vector3(42, -0.12, -15), Vector3(18, 0.25, 20), floor_mat)
    _mission_box(Vector3(42, 5.0, -25), Vector3(18, 10, 0.5), wall_mat)
    _mission_box(Vector3(33, 5.0, -15), Vector3(0.5, 10, 20), wall_mat)
    _mission_box(Vector3(51, 5.0, -15), Vector3(0.5, 10, 20), wall_mat)
    _mission_box(Vector3(37, 5.0, -5), Vector3(8, 10, 0.5), wall_mat)
    _mission_box(Vector3(47, 5.0, -5), Vector3(8, 10, 0.5), wall_mat)
    _mission_box(Vector3(42, 10.1, -15), Vector3(18, 0.35, 20), trim_mat)

    # Entrance frame and warning lights.
    _mission_box(Vector3(42, 7.5, -5.15), Vector3(4, 0.35, 0.35), trim_mat, false)
    _mission_box(Vector3(39.8, 3.5, -5.15), Vector3(0.3, 7, 0.35), trim_mat, false)
    _mission_box(Vector3(44.2, 3.5, -5.15), Vector3(0.3, 7, 0.35), trim_mat, false)

    # Crates inside the warehouse.
    _mission_box(Vector3(36.5, 1.0, -18), Vector3(2.5, 2, 2.5), _material(Color(0.34, 0.25, 0.15)))
    _mission_box(Vector3(48.0, 0.8, -21), Vector3(2.0, 1.6, 2.0), _material(Color(0.34, 0.25, 0.15)))

    hostage = Node3D.new()
    hostage.name = "Hostage"
    hostage.position = Vector3(42, 0, -18)
    add_child(hostage)
    _make_person(hostage, Color(0.55, 0.42, 0.28), Color(0.18, 0.22, 0.26), true)

    # A glowing objective marker above the hostage.
    var marker := MeshInstance3D.new()
    marker.name = "ObjectiveMarker"
    var marker_mesh := CylinderMesh.new()
    marker_mesh.top_radius = 0.08
    marker_mesh.bottom_radius = 0.08
    marker_mesh.height = 1.8
    marker.mesh = marker_mesh
    marker.position = Vector3(0, 3.2, 0)
    var marker_mat := StandardMaterial3D.new()
    marker_mat.albedo_color = Color(1.0, 0.78, 0.12)
    marker_mat.emission_enabled = true
    marker_mat.emission = Color(1.0, 0.58, 0.05)
    marker.material_override = marker_mat
    hostage.add_child(marker)

    # Two active guards that pursue and attack the player.
    var guard_a := _make_guard("GuardA")
    guard_a.position = Vector3(38.5, 0, -3.5)
    _make_person(guard_a, Color(0.20, 0.27, 0.19), Color(0.10, 0.13, 0.10), false)
    var guard_b := _make_guard("GuardB")
    guard_b.position = Vector3(45.5, 0, -3.5)
    _make_person(guard_b, Color(0.20, 0.27, 0.19), Color(0.10, 0.13, 0.10), false)

    var ui := CanvasLayer.new()
    add_child(ui)
    mission_label = Label.new()
    mission_label.position = Vector2(24, 22)
    mission_label.size = Vector2(900, 54)
    mission_label.add_theme_font_size_override("font_size", 25)
    mission_label.add_theme_color_override("font_color", Color(1, 1, 1))
    mission_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
    mission_label.add_theme_constant_override("shadow_offset_x", 2)
    mission_label.add_theme_constant_override("shadow_offset_y", 2)
    mission_label.text = "المهمة: إنقاذ الرهينة — اتجه إلى المستودع والعلامة الصفراء"
    ui.add_child(mission_label)

func _material(color: Color) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mat.roughness = 0.9
    return mat

func _mission_box(pos: Vector3, size: Vector3, mat: Material, with_collision: bool = true) -> void:
    var mesh_node := MeshInstance3D.new()
    var box_mesh := BoxMesh.new()
    box_mesh.size = size
    mesh_node.mesh = box_mesh
    mesh_node.position = pos
    mesh_node.material_override = mat
    add_child(mesh_node)
    if with_collision:
        var body := StaticBody3D.new()
        body.position = pos
        var collision := CollisionShape3D.new()
        var shape := BoxShape3D.new()
        shape.size = size
        collision.shape = shape
        body.add_child(collision)
        add_child(body)

func _make_guard(guard_name: String) -> CharacterBody3D:
    var guard := CharacterBody3D.new()
    guard.name = guard_name
    guard.set_script(load("res://scripts/enemy.gd"))
    var collision := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.42
    capsule.height = 1.9
    collision.shape = capsule
    collision.position.y = 0.95
    guard.add_child(collision)
    add_child(guard)
    return guard

func _make_person(parent: Node3D, uniform_color: Color, vest_color: Color, tied: bool) -> void:
    var torso := MeshInstance3D.new()
    var torso_mesh := CapsuleMesh.new()
    torso_mesh.radius = 0.38
    torso_mesh.height = 1.25
    torso.mesh = torso_mesh
    torso.position = Vector3(0, 1.05, 0)
    torso.material_override = _material(uniform_color)
    parent.add_child(torso)

    var head := MeshInstance3D.new()
    var head_mesh := SphereMesh.new()
    head_mesh.radius = 0.25
    head_mesh.height = 0.5
    head.mesh = head_mesh
    head.position = Vector3(0, 1.9, 0)
    head.material_override = _material(Color(0.68, 0.49, 0.34))
    parent.add_child(head)

    var vest := MeshInstance3D.new()
    var vest_mesh := BoxMesh.new()
    vest_mesh.size = Vector3(0.72, 0.65, 0.42)
    vest.mesh = vest_mesh
    vest.position = Vector3(0, 1.15, -0.04)
    vest.material_override = _material(vest_color)
    parent.add_child(vest)

    if tied:
        var rope := MeshInstance3D.new()
        var rope_mesh := BoxMesh.new()
        rope_mesh.size = Vector3(0.82, 0.12, 0.5)
        rope.mesh = rope_mesh
        rope.position = Vector3(0, 1.35, 0.02)
        rope.material_override = _material(Color(0.72, 0.68, 0.52))
        parent.add_child(rope)

func _complete_rescue() -> void:
    mission_complete = true
    mission_label.text = "تم إنقاذ الرهينة! أحسنت — المهمة اكتملت"
    if is_instance_valid(hostage):
        var marker := hostage.get_node_or_null("ObjectiveMarker")
        if marker:
            marker.queue_free()


var combat_label: Label

func _make_combat_ui() -> void:
    var layer := CanvasLayer.new()
    layer.layer = 2
    add_child(layer)
    combat_label = Label.new()
    combat_label.position = Vector2(24, 82)
    combat_label.size = Vector2(700, 42)
    combat_label.add_theme_font_size_override("font_size", 22)
    combat_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.28))
    layer.add_child(combat_label)
    combat_label.text = "اشتباك: تخلّص من الحارسين قبل إنقاذ الرهينة"

func _process_combat_ui() -> void:
    if not is_instance_valid(combat_label):
        return
    var count := get_tree().get_nodes_in_group("enemies").size()
    if count == 0:
        combat_label.text = "المنطقة آمنة — اتجه لإنقاذ الرهينة"
    else:
        combat_label.text = "الحراس المتبقون: %d — اقترب واضغط هجوم" % count
