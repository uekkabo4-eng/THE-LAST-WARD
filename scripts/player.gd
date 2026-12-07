
class_name PlayerController
extends CharacterBody3D

@export var walk_speed: float = 3.5
@export var sprint_speed: float = 6.2
@export var mouse_sensitivity: float = 0.003
@export var camera_distance: float = 4.2

var gravity: float = 18.0
var camera: Camera3D
var camera_pivot: Node3D
var spring_arm: SpringArm3D
var flashlight: SpotLight3D

var mobile_move := Vector2.ZERO
var sprinting := false
var controls_enabled := true
var camera_yaw := 0.0
var camera_pitch := -0.18
var touch_look_id := -1
var bob_time := 0.0
var footstep_timer := 0.0

var footsteps: AudioStreamPlayer
var visual_body: Node3D

func _ready() -> void:
    _setup_input_actions()
    _create_collision()
    _create_character()
    _create_camera()
    _create_audio()

    if not OS.has_feature("mobile"):
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _create_collision() -> void:
    var capsule := CollisionShape3D.new()
    var shape := CapsuleShape3D.new()

    shape.radius = 0.34
    shape.height = 1.8

    capsule.shape = shape
    capsule.position.y = 0.9

    add_child(capsule)

func _create_character() -> void:
    visual_body = Node3D.new()
    visual_body.name = "VisibleCharacter"
    add_child(visual_body)

    var uniform := _material(
        Color(0.10, 0.13, 0.15),
        0.9
    )

    var skin := _material(
        Color(0.48, 0.37, 0.31),
        0.9
    )

    var boots := _material(
        Color(0.025, 0.025, 0.03),
        1.0
    )

    # Torso
    _add_capsule(
        visual_body,
        "Body",
        Vector3(0, 1.12, 0),
        0.29,
        0.72,
        uniform
    )

    # Head
    _add_sphere(
        visual_body,
        "Head",
        Vector3(0, 1.72, 0),
        0.19,
        skin
    )

    # Hair
    _add_sphere(
        visual_body,
        "Hair",
        Vector3(0, 1.82, 0.015),
        0.185,
        boots
    )

    # Arms
    _add_capsule(
        visual_body,
        "LeftArm",
        Vector3(-0.37, 1.15, 0),
        0.105,
        0.58,
        uniform
    )

    _add_capsule(
        visual_body,
        "RightArm",
        Vector3(0.37, 1.15, 0),
        0.105,
        0.58,
        uniform
    )

    # Legs
    _add_capsule(
        visual_body,
        "LeftLeg",
        Vector3(-0.16, 0.52, 0),
        0.13,
        0.65,
        boots
    )

    _add_capsule(
        visual_body,
        "RightLeg",
        Vector3(0.16, 0.52, 0),
        0.13,
        0.65,
        boots
    )

    # Shoes
    _add_box(
        visual_body,
        "LeftBoot",
        Vector3(-0.16, 0.13, -0.07),
        Vector3(0.24, 0.17, 0.38),
        boots
    )

    _add_box(
        visual_body,
        "RightBoot",
        Vector3(0.16, 0.13, -0.07),
        Vector3(0.24, 0.17, 0.38),
        boots
    )

func _create_camera() -> void:
    camera_pivot = Node3D.new()
    camera_pivot.name = "CameraPivot"
    camera_pivot.position = Vector3(0, 1.48, 0)
    add_child(camera_pivot)

    spring_arm = SpringArm3D.new()
    spring_arm.name = "CameraSpringArm"
    spring_arm.spring_length = camera_distance
    spring_arm.margin = 0.25
    spring_arm.collision_mask = 1
    camera_pivot.add_child(spring_arm)

    camera = Camera3D.new()
    camera.name = "ThirdPersonCamera"
    camera.position = Vector3(0, 0, 0)
    camera.fov = 72.0
    camera.current = true
    spring_arm.add_child(camera)

    camera_pivot.rotation.y = camera_yaw
    camera_pivot.rotation.x = camera_pitch

    flashlight = SpotLight3D.new()
    flashlight.position = Vector3(0, 0.05, -0.15)
    flashlight.light_color = Color(0.78, 0.87, 1.0)
    flashlight.light_energy = 3.5
    flashlight.spot_range = 20.0
    flashlight.spot_angle = 34.0
    flashlight.shadow_enabled = true
    camera.add_child(flashlight)

func _create_audio() -> void:
    footsteps = AudioStreamPlayer.new()
    footsteps.stream = load("res://audio/footsteps.wav")
    footsteps.volume_db = -7.0
    add_child(footsteps)

func _material(color: Color, rough: float) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mat.roughness = rough
    return mat

func _add_capsule(
    parent: Node3D,
    label: String,
    pos: Vector3,
    radius: float,
    height: float,
    material: Material
) -> void:
    var mesh_instance := MeshInstance3D.new()
    mesh_instance.name = label

    var mesh := CapsuleMesh.new()
    mesh.radius = radius
    mesh.height = height

    mesh_instance.mesh = mesh
    mesh_instance.position = pos
    mesh_instance.material_override = material

    parent.add_child(mesh_instance)

func _add_sphere(
    parent: Node3D,
    label: String,
    pos: Vector3,
    radius: float,
    material: Material
) -> void:
    var instance := MeshInstance3D.new()
    instance.name = label

    var mesh := SphereMesh.new()
    mesh.radius = radius
    mesh.height = radius * 2.0

    instance.mesh = mesh
    instance.position = pos
    instance.material_override = material

    parent.add_child(instance)

func _add_box(
    parent: Node3D,
    label: String,
    pos: Vector3,
    size: Vector3,
    material: Material
) -> void:
    var instance := MeshInstance3D.new()
    instance.name = label

    var mesh := BoxMesh.new()
    mesh.size = size

    instance.mesh = mesh
    instance.position = pos
    instance.material_override = material

    parent.add_child(instance)

func _setup_input_actions() -> void:
    _add_key_action("move_forward", KEY_W)
    _add_key_action("move_back", KEY_S)
    _add_key_action("move_left", KEY_A)
    _add_key_action("move_right", KEY_D)
    _add_key_action("sprint", KEY_SHIFT)
    _add_key_action("flashlight", KEY_F)
    _add_key_action("interact", KEY_E)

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

    if event is InputEventMouseMotion:
        if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
            _look(event.relative)

    elif event is InputEventMouseButton:
        if event.pressed and not OS.has_feature("mobile"):
            Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

    elif event is InputEventKey and event.pressed:
        if event.keycode == KEY_ESCAPE:
            Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        elif event.keycode == KEY_F:
            toggle_flashlight()

    elif event is InputEventScreenTouch:
        var width := get_viewport().get_visible_rect().size.x

        if event.pressed:
            if event.position.x >= width * 0.48:
                touch_look_id = event.index
        elif event.index == touch_look_id:
            touch_look_id = -1

    elif event is InputEventScreenDrag:
        if event.index == touch_look_id:
            _look(event.relative * 0.65)

func _look(delta: Vector2) -> void:
    camera_yaw -= delta.x * mouse_sensitivity
    camera_pitch -= delta.y * mouse_sensitivity

    camera_pitch = clampf(
        camera_pitch,
        -0.65,
        0.25
    )

    camera_pivot.rotation.y = camera_yaw
    camera_pivot.rotation.x = camera_pitch

func set_move_direction(direction: Vector2) -> void:
    mobile_move = direction.limit_length(1.0)

func set_sprinting(value: bool) -> void:
    sprinting = value

func toggle_flashlight() -> void:
    if is_instance_valid(flashlight):
        flashlight.visible = not flashlight.visible

func set_controls_enabled(value: bool) -> void:
    controls_enabled = value

    if not value:
        velocity = Vector3.ZERO
        mobile_move = Vector2.ZERO
        sprinting = false

func _physics_process(delta: float) -> void:
    if not controls_enabled:
        return

    var keyboard := Vector2(
        Input.get_action_strength("move_right") -
        Input.get_action_strength("move_left"),

        Input.get_action_strength("move_back") -
        Input.get_action_strength("move_forward")
    )

    var input_direction := mobile_move

    if keyboard.length() > 0.05:
        input_direction = keyboard

    input_direction = input_direction.limit_length(1.0)

    var forward := Vector3(
        -sin(camera_yaw),
        0,
        -cos(camera_yaw)
    )

    var right := Vector3(
        cos(camera_yaw),
        0,
        -sin(camera_yaw)
    )

    var direction := (
        right * input_direction.x +
        forward * -input_direction.y
    ).normalized()

    var moving := direction.length() > 0.05

    var current_speed := (
        sprint_speed
        if sprinting or Input.is_action_pressed("sprint")
        else walk_speed
    )

    velocity.x = direction.x * current_speed
    velocity.z = direction.z * current_speed

    if not is_on_floor():
        velocity.y -= gravity * delta
    else:
        velocity.y = 0.0

    if moving:
        var target_angle := atan2(
            -direction.x,
            -direction.z
        )

        rotation.y = lerp_angle(
            rotation.y,
            target_angle,
            delta * 10.0
        )

    move_and_slide()

    if moving and is_on_floor():
        bob_time += delta * (
            14.0 if current_speed == sprint_speed else 9.0
        )

        visual_body.position.y = sin(bob_time) * 0.035

        footstep_timer -= delta

        if footstep_timer <= 0.0:
            if not footsteps.playing:
                footsteps.play()

            footstep_timer = (
                0.30 if current_speed == sprint_speed else 0.46
            )
    else:
        visual_body.position.y = lerpf(
            visual_body.position.y,
            0.0,
            delta * 8.0
        )

        footstep_timer = 0.0
