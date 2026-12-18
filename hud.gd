extends CanvasLayer

var player: CharacterBody3D
var stick_touch := -1
var stick_center := Vector2(120, 0)
var stick_vector := Vector2.ZERO
var stick_radius := 78.0
var active_touches := {}

func _ready() -> void:
    set_process_input(true)
    set_process(true)
    var viewport_size := get_viewport().get_visible_rect().size
    stick_center = Vector2(118, viewport_size.y - 118)
    queue_redraw()

func _process(_delta: float) -> void:
    queue_redraw()

func _draw() -> void:
    # Center-screen reticle; tighter while aiming.
    var view_size := get_viewport().get_visible_rect().size
    var center := view_size * 0.5
    var aiming_now := Input.is_action_pressed("aim")
    if player and player.has_method("is_aiming"):
        aiming_now = player.is_aiming()
    var gap := 4.0 if aiming_now else 8.0
    var arm := 11.0 if aiming_now else 8.0
    var reticle_color := Color(1.0, 0.88, 0.35, 0.95)
    draw_line(center + Vector2(-gap-arm, 0), center + Vector2(-gap, 0), reticle_color, 2.0)
    draw_line(center + Vector2(gap, 0), center + Vector2(gap+arm, 0), reticle_color, 2.0)
    draw_line(center + Vector2(0, -gap-arm), center + Vector2(0, -gap), reticle_color, 2.0)
    draw_line(center + Vector2(0, gap), center + Vector2(0, gap+arm), reticle_color, 2.0)
    draw_circle(center, 1.8, reticle_color)
    # Virtual joystick
    draw_circle(stick_center, stick_radius, Color(0.05, 0.07, 0.09, 0.38))
    draw_arc(stick_center, stick_radius, 0, TAU, 48, Color(1, 1, 1, 0.55), 3.0)
    draw_circle(stick_center + stick_vector * 48.0, 30, Color(0.82, 0.88, 0.94, 0.75))
    # Buttons on the right
    var size := get_viewport().get_visible_rect().size
    _draw_button(Vector2(size.x - 105, size.y - 112), 43, "قفز", Color(0.2, 0.55, 0.95, 0.72))
    _draw_button(Vector2(size.x - 205, size.y - 82), 38, "جري", Color(0.15, 0.7, 0.38, 0.72))
    _draw_button(Vector2(size.x - 105, size.y - 218), 43, "إطلاق", Color(0.85, 0.22, 0.18, 0.78))
    _draw_button(Vector2(size.x - 210, size.y - 218), 43, "إنقاذ", Color(0.95, 0.68, 0.12, 0.82))
    _draw_button(Vector2(size.x - 210, size.y - 320), 40, "تصويب", Color(0.35, 0.42, 0.82, 0.82))

func _draw_button(center: Vector2, radius: float, label: String, color: Color) -> void:
    draw_circle(center, radius, color)
    draw_arc(center, radius, 0, TAU, 40, Color(1, 1, 1, 0.8), 2.5)
    var font := ThemeDB.fallback_font
    var font_size := 18 if label != "إطلاق" else 16
    var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
    draw_string(font, center + Vector2(-width / 2.0, 6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)

func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            _touch_start(event.index, event.position)
        else:
            _touch_end(event.index)
    elif event is InputEventScreenDrag and event.index == stick_touch:
        _update_stick(event.position)

func _touch_start(index: int, pos: Vector2) -> void:
    var size := get_viewport().get_visible_rect().size
    if pos.x < size.x * 0.42 and stick_touch == -1:
        stick_touch = index
        _update_stick(pos)
    else:
        if _inside(pos, Vector2(size.x - 105, size.y - 112), 48):
            Input.action_press("jump")
            active_touches[index] = "jump"
        elif _inside(pos, Vector2(size.x - 205, size.y - 82), 43):
            if player: player.set_running(true)
            active_touches[index] = "run"
        elif _inside(pos, Vector2(size.x - 105, size.y - 218), 48):
            Input.action_press("attack")
            active_touches[index] = "attack"
        elif _inside(pos, Vector2(size.x - 210, size.y - 218), 48):
            Input.action_press("interact")
            active_touches[index] = "interact"
        elif _inside(pos, Vector2(size.x - 210, size.y - 320), 45):
            Input.action_press("aim")
            if player: player.set_aiming(true)
            active_touches[index] = "aim"

func _touch_end(index: int) -> void:
    if index == stick_touch:
        stick_touch = -1
        stick_vector = Vector2.ZERO
        if player: player.set_touch_move(Vector2.ZERO)
        queue_redraw()
    if active_touches.has(index):
        var action: String = active_touches[index]
        if action == "jump" or action == "attack" or action == "interact" or action == "aim":
            Input.action_release(action)
            if action == "aim" and player: player.set_aiming(false)
        elif action == "run" and player:
            player.set_running(false)
        active_touches.erase(index)

func _update_stick(pos: Vector2) -> void:
    stick_vector = ((pos - stick_center) / stick_radius).limit_length(1.0)
    if player: player.set_touch_move(Vector2(stick_vector.x, -stick_vector.y))
    queue_redraw()

func _inside(point: Vector2, center: Vector2, radius: float) -> bool:
    return point.distance_to(center) <= radius
