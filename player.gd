extends CharacterBody3D

@export var move_speed: float = 6.0
@export var run_speed: float = 9.0
@export var acceleration: float = 18.0
@export var jump_velocity: float = 5.0
@export var animation_rate: float = 9.0
@onready var pivot: Node3D = $CameraPivot

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var touch_move := Vector2.ZERO
var running := false
var health: float = 100.0
var shoot_cooldown: float = 0.0
var muzzle_flash: MeshInstance3D
var left_arm: Node3D
var right_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D
var anim_time := 0.0
var rifle: Node3D
var aiming := false
var touch_aiming := false
var recoil_amount := 0.0
var leg_swing := 0.0
var arm_swing := 0.0
var camera_default_fov := 75.0
var rifle_home_position := Vector3(0.10, -0.12, -0.22)

func _ready() -> void:
    add_to_group("player")
    var placeholder := get_node_or_null("Body")
    if placeholder:
        placeholder.visible = false
    _build_soldier_visual()
    _build_rifle()
    var camera := get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
    if camera:
        camera_default_fov = camera.fov

func _build_soldier_visual() -> void:
    var uniform := _mat(Color(0.20, 0.27, 0.17))
    var vest := _mat(Color(0.12, 0.16, 0.12))
    var skin := _mat(Color(0.64, 0.46, 0.32))
    var dark := _mat(Color(0.08, 0.10, 0.08))
    _part(CapsuleMesh.new(), Vector3(0, 1.12, 0), Vector3(0.78, 1.05, 0.48), vest)
    _part(SphereMesh.new(), Vector3(0, 1.91, 0), Vector3(0.48, 0.48, 0.48), skin)
    _part(SphereMesh.new(), Vector3(0, 2.08, 0), Vector3(0.58, 0.34, 0.58), uniform)
    _part(BoxMesh.new(), Vector3(0, 1.12, 0.28), Vector3(0.48, 0.72, 0.22), dark)
    left_arm = _make_limb_pivot("LeftArm", Vector3(-0.48, 1.55, 0), CapsuleMesh.new(), Vector3(0, -0.40, 0), Vector3(0.28, 0.92, 0.28), uniform)
    right_arm = _make_limb_pivot("RightArm", Vector3(0.48, 1.55, 0), CapsuleMesh.new(), Vector3(0, -0.40, 0), Vector3(0.28, 0.92, 0.28), uniform)
    left_leg = _make_limb_pivot("LeftLeg", Vector3(-0.22, 0.83, 0), CapsuleMesh.new(), Vector3(0, -0.38, 0), Vector3(0.34, 0.92, 0.34), uniform)
    right_leg = _make_limb_pivot("RightLeg", Vector3(0.22, 0.83, 0), CapsuleMesh.new(), Vector3(0, -0.38, 0), Vector3(0.34, 0.92, 0.34), uniform)
    _part(BoxMesh.new(), Vector3(-0.22, 0.12, -0.08), Vector3(0.38, 0.20, 0.62), dark)
    _part(BoxMesh.new(), Vector3(0.22, 0.12, -0.08), Vector3(0.38, 0.20, 0.62), dark)

func _make_limb_pivot(node_name: String, pos: Vector3, mesh: PrimitiveMesh, mesh_pos: Vector3, mesh_scale: Vector3, material: Material) -> Node3D:
    var pivot_node := Node3D.new()
    pivot_node.name = node_name
    pivot_node.position = pos
    add_child(pivot_node)
    var part := MeshInstance3D.new()
    part.mesh = mesh
    part.position = mesh_pos
    part.scale = mesh_scale
    part.material_override = material
    pivot_node.add_child(part)
    return pivot_node

func _mat(color: Color) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.95
    return material

func _part(mesh: PrimitiveMesh, pos: Vector3, scale_value: Vector3, material: Material) -> void:
    var node := MeshInstance3D.new()
    node.mesh = mesh
    node.position = pos
    node.scale = scale_value
    node.material_override = material
    add_child(node)

func _physics_process(delta: float) -> void:
    shoot_cooldown = maxf(0.0, shoot_cooldown - delta)
    recoil_amount = move_toward(recoil_amount, 0.0, delta * 4.5)
    aiming = Input.is_action_pressed("aim") or touch_aiming
    var camera := get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
    if camera:
        var target_fov := 52.0 if aiming else camera_default_fov
        camera.fov = lerpf(camera.fov, target_fov, minf(1.0, delta * 10.0))
    if is_instance_valid(rifle):
        rifle.position = rifle_home_position + Vector3(0.0, recoil_amount * 0.035, recoil_amount * 0.16)
    if Input.is_action_just_pressed("attack"):
        shoot()
    if not is_on_floor():
        velocity.y -= gravity * delta

    var keyboard := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    var input_dir := touch_move if touch_move.length() > 0.08 else keyboard
    var basis := pivot.global_transform.basis
    var direction := (basis.x * input_dir.x) + (-basis.z * input_dir.y)
    direction.y = 0.0
    direction = direction.normalized()

    var is_running := running or Input.is_action_pressed("run")
    var speed := run_speed if is_running else move_speed
    if direction.length() > 0.01:
        velocity.x = move_toward(velocity.x, direction.x * speed, acceleration * delta)
        velocity.z = move_toward(velocity.z, direction.z * speed, acceleration * delta)
        look_at(global_position + direction, Vector3.UP)
    else:
        velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
        velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)

    if Input.is_action_just_pressed("jump") and is_on_floor():
        velocity.y = jump_velocity

    move_and_slide()
    _animate_soldier(delta, is_running)

func _animate_soldier(delta: float, is_running: bool) -> void:
    var horizontal_speed := Vector2(velocity.x, velocity.z).length()
    var moving := horizontal_speed > 0.35
    var blend := clampf(horizontal_speed / run_speed, 0.0, 1.0)
    var airborne := not is_on_floor()
    if moving:
        anim_time += delta * animation_rate * (1.35 if is_running else 1.0)

    var target_swing := sin(anim_time) * (0.62 if is_running else 0.42) * blend
    if aiming:
        target_swing *= 0.28
    leg_swing = lerpf(leg_swing, target_swing, minf(1.0, delta * 12.0))
    arm_swing = lerpf(arm_swing, -target_swing * 0.72, minf(1.0, delta * 12.0))

    var jump_pose := -0.22 if airborne and velocity.y > 0.0 else (0.18 if airborne else 0.0)
    if left_leg:
        left_leg.rotation.x = leg_swing + jump_pose
    if right_leg:
        right_leg.rotation.x = -leg_swing + jump_pose

    var aim_pose := 0.95 if aiming else 0.0
    var left_target := aim_pose + arm_swing
    var right_target := aim_pose + arm_swing - recoil_amount * 0.32
    if airborne:
        left_target += 0.12
        right_target += 0.12
    if left_arm:
        left_arm.rotation.x = lerpf(left_arm.rotation.x, left_target, minf(1.0, delta * 10.0))
    if right_arm:
        right_arm.rotation.x = lerpf(right_arm.rotation.x, right_target, minf(1.0, delta * 10.0))

    if not moving and not aiming:
        var idle_breath := sin(Time.get_ticks_msec() * 0.0018) * 0.018
        if left_arm:
            left_arm.rotation.z = lerpf(left_arm.rotation.z, idle_breath, delta * 3.0)
        if right_arm:
            right_arm.rotation.z = lerpf(right_arm.rotation.z, -idle_breath, delta * 3.0)
    else:
        if left_arm: left_arm.rotation.z = lerpf(left_arm.rotation.z, 0.0, delta * 5.0)
        if right_arm: right_arm.rotation.z = lerpf(right_arm.rotation.z, 0.0, delta * 5.0)

func set_touch_move(value: Vector2) -> void:
    touch_move = value.limit_length(1.0)

func set_running(value: bool) -> void:
    running = value

func set_aiming(value: bool) -> void:
    touch_aiming = value

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
        _rotate_camera(event.relative)
    elif event is InputEventScreenDrag and event.position.x > get_viewport().size.x * 0.42:
        _rotate_camera(event.relative)

func _rotate_camera(relative: Vector2) -> void:
    pivot.rotate_y(-relative.x * 0.004)
    pivot.rotation.x = clamp(pivot.rotation.x - relative.y * 0.004, -0.8, 0.35)

func _build_rifle() -> void:
    rifle = Node3D.new()
    rifle.name = "Rifle"
    rifle.position = rifle_home_position
    if is_instance_valid(right_arm):
        right_arm.add_child(rifle)
    else:
        add_child(rifle)
    var body := MeshInstance3D.new()
    var body_mesh := BoxMesh.new()
    body_mesh.size = Vector3(0.16, 0.16, 0.9)
    body.mesh = body_mesh
    body.material_override = _mat(Color(0.075, 0.085, 0.075))
    body.position = Vector3(0, 0, -0.25)
    rifle.add_child(body)
    var stock := MeshInstance3D.new()
    var stock_mesh := BoxMesh.new()
    stock_mesh.size = Vector3(0.13, 0.22, 0.28)
    stock.mesh = stock_mesh
    stock.material_override = _mat(Color(0.16, 0.18, 0.15))
    stock.position = Vector3(0, -0.02, 0.28)
    rifle.add_child(stock)
    muzzle_flash = MeshInstance3D.new()
    var flash_mesh := SphereMesh.new()
    flash_mesh.radius = 0.16
    flash_mesh.height = 0.32
    muzzle_flash.mesh = flash_mesh
    var flash_mat := StandardMaterial3D.new()
    flash_mat.albedo_color = Color(1.0, 0.72, 0.18)
    flash_mat.emission_enabled = true
    flash_mat.emission = Color(1.0, 0.42, 0.05)
    muzzle_flash.material_override = flash_mat
    muzzle_flash.position = Vector3(0, 0, -0.78)
    muzzle_flash.visible = false
    rifle.add_child(muzzle_flash)

func shoot() -> void:
    if shoot_cooldown > 0.0:
        return
    shoot_cooldown = 0.32
    recoil_amount = 1.0
    if is_instance_valid(muzzle_flash):
        muzzle_flash.visible = true
        get_tree().create_timer(0.075).timeout.connect(func():
            if is_instance_valid(muzzle_flash):
                muzzle_flash.visible = false
        )

    var camera := get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
    if camera == null:
        return

    # Real physics ray from the center of the camera view.
    var origin := camera.global_position
    var direction := -camera.global_transform.basis.z.normalized()
    var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 60.0)
    query.collision_mask = 1
    query.exclude = [get_rid()]
    query.collide_with_areas = true
    query.collide_with_bodies = true
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    if hit.is_empty():
        return

    var collider := hit.get("collider") as Node
    if collider and collider.has_method("take_hit"):
        collider.take_hit(50)
    elif collider and collider.get_parent() and collider.get_parent().has_method("take_hit"):
        collider.get_parent().take_hit(50)

func take_damage(amount: float) -> void:
    health = maxf(0.0, health - amount)
    if health <= 0.0:
        health = 100.0
        global_position = Vector3(0, 1, 0)
