extends CharacterBody3D
@export var max_health := 100
@export var move_speed := 2.0
@export var attack_range := 1.8
@export var detection_range := 24.0
@export var damage := 7.0
var health := 100
var player: Node3D
var attack_timer := 0.0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

func _ready() -> void:
    health = max_health
    add_to_group("enemies")
    player = get_tree().get_first_node_in_group("player") as Node3D

func _physics_process(delta: float) -> void:
    if not is_instance_valid(player):
        player = get_tree().get_first_node_in_group("player") as Node3D
        return
    if not is_on_floor():
        velocity.y -= gravity * delta
    var offset := player.global_position - global_position
    offset.y = 0.0
    var distance := offset.length()
    if distance <= detection_range and distance > attack_range:
        var direction := offset.normalized()
        velocity.x = direction.x * move_speed
        velocity.z = direction.z * move_speed
        look_at(global_position + direction, Vector3.UP)
    else:
        velocity.x = move_toward(velocity.x, 0.0, move_speed * 3.0 * delta)
        velocity.z = move_toward(velocity.z, 0.0, move_speed * 3.0 * delta)
    if distance <= attack_range:
        attack_timer -= delta
        if attack_timer <= 0.0:
            attack_timer = 1.25
            if player.has_method("take_damage"):
                player.take_damage(damage)
    move_and_slide()

func take_hit(amount: int) -> void:
    health -= amount
    if health <= 0:
        queue_free()
