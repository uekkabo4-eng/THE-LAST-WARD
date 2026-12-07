class_name PlayerController
extends CharacterBody3D

@export var walk_speed: float = 3.5
@export var sprint_speed: float = 5.8
@export var mouse_sensitivity: float = 0.0021
var gravity: float = 18.0
var camera: Camera3D
var flashlight: SpotLight3D
var mobile_move := Vector2.ZERO
var sprinting := false
var touch_look_id := -1
var joystick_id := -1
var joystick_origin := Vector2.ZERO
var joystick_radius := 82.0
var bob_time := 0.0
var footstep_timer := 0.0
var footsteps: AudioStreamPlayer
var controls_enabled := true

func _ready() -> void:
    _setup_input_actions()
    var capsule := CollisionShape3D.new()
    var shape := CapsuleShape3D.new()
    shape.radius = 0.34
    shape.height = 1.8
    capsule.shape = shape
    add_child(capsule)

    camera = Camera3D.new()
    camera.position = Vector3(0, 0.56, 0)
    camera.current = true
    camera.fov = 76.0
    add_child(camera)

    flashlight = SpotLight3D.new()
    flashlight.position = Vector3(0, 0.18, -0.12)
    flashlight.light_color = Color(0.78, 0.87, 1.0)
    flashlight.light_energy = 3.2
    flashlight.spot_range = 21.0
    flashlight.spot_angle = 34.0
    flashlight.shadow_enabled = true
    camera.add_child(flashlight)

    footsteps = AudioStreamPlayer.new()
    footsteps.stream = load("res://audio/footsteps.wav")
    footsteps.volume_db = -8.0
    add_child(footsteps)

    if not OS.has_feature("mobile"):
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _setup_input_actions() -> void:
    _add_key_action("move_forward", KEY_W)
    _add_key_action("move_back", KEY_S)
    _add_key_action("move_left", KEY_A)
    _add_key_action("move_right", KEY_D)
    _add_key_action("sprint", KEY_SHIFT)
    _add_key_action("flashlight", KEY_F)
    _add_key_action("restart", KEY_R)

func _add_key_action(action_name: String, key: Key) -> void:
    if not InputMap.has_action(action_name):
        InputMap.add_action(action_name)
    InputMap.action_erase_events(action_name)
    var event := InputEventKey.new()
    event.keycode = key
    InputMap.action_add_event(action_name, event)

func _unhandled_input(event: InputEvent) -> void:
    if not controls_enabled:
        return
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        _look(event.relative)
    elif event is InputEventMouseButton and event.pressed and not OS.has_feature("mobile"):
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    elif event is InputEventKey and event.pressed and event.keycode == KEY_F:
        toggle_flashlight()
    elif event is InputEventScreenTouch:
        var width := get_viewport().get_visible_rect().size.x
        if event.pressed and event.position.x < width * 0.44 and joystick_id == -1:
            joystick_id = event.index
            joystick_origin = event.position
            mobile_move = Vector2.ZERO
        elif event.pressed and event.position.x >= width * 0.44:
            touch_look_id = event.index
        elif not event.pressed:
            if event.index == joystick_id:
                joystick_id = -1
                mobile_move = Vector2.ZERO
            if event.index == touch_look_id:
                touch_look_id = -1
    elif event is InputEventScreenDrag:
        if event.index == joystick_id:
            mobile_move = ((event.position - joystick_origin) / joystick_radius).limit_length(1.0)
        elif event.index == touch_look_id:
            _look(event.relative * 0.72)

func _look(delta: Vector2) -> void:
    rotate_y(-delta.x * mouse_sensitivity)
    camera.rotation.x = clampf(camera.rotation.x - delta.y * mouse_sensitivity, -1.2, 1.2)

func toggle_flashlight() -> void:
    flashlight.visible = not flashlight.visible

func set_sprinting(value: bool) -> void:
    sprinting = value

func set_controls_enabled(value: bool) -> void:
    controls_enabled = value
    if not value:
        velocity = Vector3.ZERO
        mobile_move = Vector2.ZERO

func _physics_process(delta: float) -> void:
    if not controls_enabled:
        return
    var keys := Vector2(
        Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
        Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
    )
    var move_input := mobile_move if mobile_move.length() > 0.05 else keys
    move_input = move_input.limit_length(1.0)
    var direction := (transform.basis * Vector3(move_input.x, 0, move_input.y)).normalized()
    var moving := direction.length() > 0.05
    var speed := sprint_speed if sprinting or Input.is_action_pressed("sprint") else walk_speed
    velocity.x = direction.x * speed
    velocity.z = direction.z * speed
    if not is_on_floor():
        velocity.y -= gravity * delta
    else:
        velocity.y = 0.0
    move_and_slide()

    if moving and is_on_floor():
        bob_time += delta * (12.0 if speed == sprint_speed else 8.5)
        camera.position.y = 0.56 + sin(bob_time) * 0.025
        footstep_timer -= delta
        if footstep_timer <= 0.0:
            footsteps.play()
            footstep_timer = 0.34 if speed == sprint_speed else 0.48
    else:
        camera.position.y = lerpf(camera.position.y, 0.56, delta * 8.0)
        footstep_timer = 0.0
