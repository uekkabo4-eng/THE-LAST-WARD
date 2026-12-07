
extends Node3D

const PLAYER_SCENE = preload("res://scenes/player.tscn")
const MONSTER_SCENE = preload("res://scenes/monster.tscn")

var player: PlayerController
var monster: MonsterController

var evidence_found := false
var game_over := false
var won := false

var prompt: Label
var objective: Label
var overlay: ColorRect
var result_label: Label

var evidence_area: Area3D
var exit_door: StaticBody3D
var exit_area: Area3D

var ambience: AudioStreamPlayer
var pickup_sound: AudioStreamPlayer
var growl_sound: AudioStreamPlayer
var door_sound: AudioStreamPlayer
var victory_sound: AudioStreamPlayer
var scare_sound: AudioStreamPlayer

var room_doors: Array[Dictionary] = []
var opened_rooms: Array[int] = []
var nearby_door: int = -1

var touch_buttons: Dictionary = {}


func _ready() -> void:
    _build_world()

    player = PLAYER_SCENE.instantiate()
    player.position = Vector3(0, 0.95, 7)
    add_child(player)

    monster = MONSTER_SCENE.instantiate()
    monster.position = Vector3(0, 1.0, -18)
    monster.target = player
    monster.caught_player.connect(_on_caught)
    add_child(monster)

    _build_audio()
    _build_hud()

    _status("استكشف المستشفى وابحث عن ملف 13.")


func _build_world() -> void:
    var world := WorldEnvironment.new()
    var env := Environment.new()

    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(0.004, 0.006, 0.009)
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.48, 0.52, 0.55)
    env.ambient_light_energy = 0.52
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.glow_enabled = true
    env.glow_intensity = 0.35

    world.environment = env
    add_child(world)

    var key := DirectionalLight3D.new()
    key.rotation_degrees = Vector3(-48, -25, 0)
    key.light_energy = 0.12
    key.shadow_enabled = true
    add_child(key)

    var floor_mat := _textured_material(
        "res://art/textures/floor_tiles.png",
        Color(0.66, 0.68, 0.70),
        0.92
    )

    var wall_mat := _textured_material(
        "res://art/textures/hospital_wall.png",
        Color(0.72, 0.75, 0.74),
        0.88
    )

    var metal_mat := _textured_material(
        "res://art/textures/aged_metal.png",
        Color(0.72, 0.72, 0.70),
        0.76
    )

    _add_box(
        "Floor",
        Vector3(0, -0.2, -9),
        Vector3(9, 0.4, 50),
        floor_mat,
        true
    )

    _add_box(
        "Ceiling",
        Vector3(0, 4.25, -9),
        Vector3(9, 0.3, 50),
        Color(0.045, 0.052, 0.056),
        true
    )

    _add_box(
        "Right wall",
        Vector3(4.6, 2, -9),
        Vector3(0.3, 4.4, 50),
        wall_mat,
        true
    )

    # Left wall segments with openings for room doors.
    var door_positions := [
        -2.0, -8.2, -14.4, -20.6, -26.8
    ]

    var wall_start := 16.0
    var wall_end := -34.0
    var previous := wall_start

    for z in door_positions:
        var segment_end := z + 1.15
        var segment_length := previous - segment_end

        if segment_length > 0.1:
            _add_box(
                "Left wall segment",
                Vector3(-4.6, 2, (previous + segment_end) / 2.0),
                Vector3(0.3, 4.4, segment_length),
                wall_mat,
                true
            )

        previous = z - 1.15

    if previous > wall_end:
        _add_box(
            "Left wall segment",
            Vector3(-4.6, 2, (previous + wall_end) / 2.0),
            Vector3(0.3, 4.4, previous - wall_end),
            wall_mat,
            true
        )

    _add_box(
        "Right lower trim",
        Vector3(4.42, 0.22, -9),
        Vector3(0.07, 0.35, 50),
        Color(0.12, 0.16, 0.17),
        false
    )

    for i in range(8):
        var z := 2.0 - float(i) * 5.5

        var lamp := OmniLight3D.new()
        lamp.position = Vector3(0, 3.55, z)
        lamp.light_color = Color(0.62, 0.76, 0.84)
        lamp.light_energy = 0.72 if i % 3 != 1 else 0.24
        lamp.omni_range = 8.5
        lamp.shadow_enabled = (i % 2 == 0)

        add_child(lamp)

        _add_box(
            "Fluorescent fixture",
            Vector3(0, 4.04, z),
            Vector3(1.55, 0.055, 0.58),
            Color(0.68, 0.78, 0.82),
            false,
            0.8
        )

    # Five interactive room doors.
    for i in range(door_positions.size()):
        _create_room_door(
            i + 1,
            door_positions[i],
            metal_mat
        )

    _add_box(
        "Emergency sign",
        Vector3(0, 3.45, -30),
        Vector3(1.65, 0.38, 0.08),
        Color(0.45, 0.025, 0.018),
        false,
        1.2
    )

    _add_box(
        "Trolley top",
        Vector3(2.7, 0.78, -10),
        Vector3(1.15, 0.12, 2.0),
        metal_mat,
        true
    )

    # Evidence: FILE 13.
    evidence_area = Area3D.new()
    evidence_area.position = Vector3(0, 0.55, -14)

    var evidence_mesh := MeshInstance3D.new()
    var evidence_box := BoxMesh.new()
    evidence_box.size = Vector3(0.78, 0.12, 0.55)
    evidence_mesh.mesh = evidence_box

    var paper := StandardMaterial3D.new()
    paper.albedo_color = Color(0.66, 0.47, 0.23)
    paper.emission_enabled = true
    paper.emission = Color(0.22, 0.07, 0.012)
    paper.emission_energy_multiplier = 0.5

    evidence_mesh.material_override = paper
    evidence_area.add_child(evidence_mesh)

    var evidence_col := CollisionShape3D.new()
    var trigger := SphereShape3D.new()
    trigger.radius = 1.3
    evidence_col.shape = trigger
    evidence_area.add_child(evidence_col)

    evidence_area.body_entered.connect(_on_evidence)
    add_child(evidence_area)

    exit_door = _make_body(
        "Exit door",
        Vector3(0, 1.5, -33.7),
        Vector3(2.2, 3, 0.25),
        metal_mat
    )

    exit_area = Area3D.new()
    exit_area.position = Vector3(0, 1.0, -32.1)

    var exit_col := CollisionShape3D.new()
    var exit_shape := SphereShape3D.new()
    exit_shape.radius = 1.5
    exit_col.shape = exit_shape

    exit_area.add_child(exit_col)
    exit_area.body_entered.connect(_on_exit_entered)
    add_child(exit_area)

    var sign_light := OmniLight3D.new()
    sign_light.position = Vector3(0, 2.8, -33)
    sign_light.light_color = Color(0.95, 0.035, 0.018)
    sign_light.light_energy = 1.3
    sign_light.omni_range = 4.5
    add_child(sign_light)


func _create_room_door(
    room_number: int,
    z: float,
    material: Material
) -> void:
    var door := StaticBody3D.new()
    door.name = "RoomDoor_%02d" % room_number
    door.position = Vector3(-4.42, 1.35, z)

    var mesh := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = Vector3(0.16, 2.7, 1.9)
    mesh.mesh = box
    mesh.material_override = material
    door.add_child(mesh)

    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(0.16, 2.7, 1.9)
    collision.shape = shape
    door.add_child(collision)

    add_child(door)

    # Interaction detection area.
    var area := Area3D.new()
    area.position = Vector3(-3.1, 1.0, z)

    var area_shape := SphereShape3D.new()
    area_shape.radius = 2.0

    var area_collision := CollisionShape3D.new()
    area_collision.shape = area_shape
    area.add_child(area_collision)

    add_child(area)

    room_doors.append({
        "number": room_number,
        "z": z,
        "door": door,
        "area": area,
        "opened": false
    })

    area.body_entered.connect(
        func(body: Node3D):
            if body == player:
                nearby_door = room_number - 1
                _update_interaction_prompt()
    )

    area.body_exited.connect(
        func(body: Node3D):
            if body == player and nearby_door == room_number - 1:
                nearby_door = -1
                _update_interaction_prompt()
    )


func _textured_material(
    path: String,
    tint: Color,
    roughness: float
) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    mat.albedo_texture = load(path)
    mat.albedo_color = tint
    mat.roughness = roughness
    mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    return mat


func _add_box(
    label: String,
    pos: Vector3,
    size: Vector3,
    material_or_color: Variant,
    solid: bool,
    glow: float = 0.0
) -> void:
    var root: Node3D = StaticBody3D.new() if solid else Node3D.new()

    root.name = label
    root.position = pos

    var mesh := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = size
    mesh.mesh = box

    if material_or_color is Material:
        mesh.material_override = material_or_color
    else:
        var mat := StandardMaterial3D.new()
        mat.albedo_color = material_or_color

        if glow > 0.0:
            mat.emission_enabled = true
            mat.emission = material_or_color
            mat.emission_energy_multiplier = glow

        mesh.material_override = mat

    root.add_child(mesh)

    if solid:
        var collision := CollisionShape3D.new()
        var shape := BoxShape3D.new()
        shape.size = size
        collision.shape = shape
        root.add_child(collision)

    add_child(root)


func _make_body(
    label: String,
    pos: Vector3,
    size: Vector3,
    material: Material
) -> StaticBody3D:
    var body := StaticBody3D.new()
    body.name = label
    body.position = pos

    var mesh := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = size
    mesh.mesh = box
    mesh.material_override = material
    body.add_child(mesh)

    var col := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    col.shape = shape
    body.add_child(col)

    add_child(body)
    return body


func _build_audio() -> void:
    ambience = _make_audio(
        "res://audio/hospital_ambience.wav",
        -11.0,
        true
    )

    pickup_sound = _make_audio(
        "res://audio/evidence_pickup.wav",
        -3.0
    )

    growl_sound = _make_audio(
        "res://audio/monster_growl.wav",
        -5.0
    )

    door_sound = _make_audio(
        "res://audio/door_open.wav",
        -4.0
    )

    victory_sound = _make_audio(
        "res://audio/victory.wav",
        -4.0
    )

    scare_sound = _make_audio(
        "res://audio/monster_growl.wav",
        -1.0
    )

    ambience.play()


func _make_audio(
    path: String,
    volume: float,
    loop: bool = false
) -> AudioStreamPlayer:
    var audio := AudioStreamPlayer.new()

    if ResourceLoader.exists(path):
        audio.stream = load(path)

    audio.volume_db = volume

    if loop:
        audio.finished.connect(func():
            if not game_over:
                audio.play()
        )

    add_child(audio)
    return audio


func _build_hud() -> void:
    var layer := CanvasLayer.new()
    layer.name = "GameHUD"
    add_child(layer)

    var panel := ColorRect.new()
    panel.color = Color(0.015, 0.025, 0.03, 0.76)
    panel.position = Vector2(16, 14)
    panel.size = Vector2(450, 92)
    layer.add_child(panel)

    var title := Label.new()
    title.text = "THE LAST WARD | FILE 13"
    title.position = Vector2(30, 20)
    title.add_theme_font_size_override("font_size", 20)
    layer.add_child(title)

    objective = Label.new()
    objective.position = Vector2(30, 53)
    objective.size = Vector2(430, 48)
    objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    objective.add_theme_font_size_override("font_size", 16)
    layer.add_child(objective)

    prompt = Label.new()
    prompt.set_anchors_and_offsets_preset(
        Control.PRESET_CENTER_BOTTOM
    )
    prompt.position = Vector2(-300, -90)
    prompt.size = Vector2(600, 42)
    prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    prompt.add_theme_font_size_override("font_size", 19)
    layer.add_child(prompt)

    # Directional pad.
    _make_control_button(
        layer, "▲", Vector2(112, -222),
        Vector2(72, 66),
        Vector2(0, -1)
    )

    _make_control_button(
        layer, "▼", Vector2(112, -76),
        Vector2(72, 66),
        Vector2(0, 1)
    )

    _make_control_button(
        layer, "◀", Vector2(36, -149),
        Vector2(72, 66),
        Vector2(-1, 0)
    )

    _make_control_button(
        layer, "▶", Vector2(188, -149),
        Vector2(72, 66),
        Vector2(1, 0)
    )

    # Bottom-left controls.
    var sprint_button := _make_button(
        layer,
        "جري",
        Vector2.ZERO,
        Vector2.ZERO
    )

    sprint_button.set_anchors_and_offsets_preset(
        Control.PRESET_BOTTOM_LEFT
    )
    sprint_button.offset_left = 25
    sprint_button.offset_right = 125
    sprint_button.offset_top = -70
    sprint_button.offset_bottom = -15

    sprint_button.button_down.connect(
        func(): player.set_sprinting(true)
    )

    sprint_button.button_up.connect(
        func(): player.set_sprinting(false)
    )

    # Flashlight.
    var flashlight_button := _make_button(
        layer,
        "الكشاف",
        Vector2.ZERO,
        Vector2.ZERO
    )

    flashlight_button.set_anchors_and_offsets_preset(
        Control.PRESET_BOTTOM_RIGHT
    )
    flashlight_button.offset_left = -155
    flashlight_button.offset_top = -145
    flashlight_button.offset_right = -18
    flashlight_button.offset_bottom = -85

    flashlight_button.pressed.connect(
        func(): player.toggle_flashlight()
    )

    # ENTER interaction button.
    var enter_button := _make_button(
        layer,
        "ENTER",
        Vector2.ZERO,
        Vector2.ZERO
    )

    enter_button.set_anchors_and_offsets_preset(
        Control.PRESET_BOTTOM_RIGHT
    )
    enter_button.offset_left = -155
    enter_button.offset_top = -75
    enter_button.offset_right = -18
    enter_button.offset_bottom = -15

    enter_button.pressed.connect(_interact)

    # Result overlay.
    overlay = ColorRect.new()
    overlay.color = Color(0, 0, 0, 0.88)
    overlay.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )
    overlay.visible = false
    layer.add_child(overlay)

    result_label = Label.new()
    result_label.set_anchors_and_offsets_preset(
        Control.PRESET_CENTER
    )
    result_label.position = Vector2(-300, -80)
    result_label.size = Vector2(600, 100)
    result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    result_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    result_label.add_theme_font_size_override("font_size", 28)
    overlay.add_child(result_label)

    var retry := Button.new()
    retry.text = "إعادة المحاولة"
    retry.set_anchors_and_offsets_preset(
        Control.PRESET_CENTER
    )
    retry.position = Vector2(-95, 45)
    retry.size = Vector2(190, 58)
    retry.pressed.connect(_restart)
    overlay.add_child(retry)


func _make_control_button(
    parent: Node,
    label_text: String,
    offset: Vector2,
    button_size: Vector2,
    direction: Vector2
) -> Button:
    var button := Button.new()
    button.text = label_text
    button.size = button_size

    button.set_anchors_and_offsets_preset(
        Control.PRESET_BOTTOM_LEFT
    )

    button.position = offset
    button.add_theme_font_size_override("font_size", 30)

    parent.add_child(button)

    button.button_down.connect(
        func():
            if is_instance_valid(player):
                player.set_move_direction(direction)
    )

    button.button_up.connect(
        func():
            if is_instance_valid(player):
                player.set_move_direction(Vector2.ZERO)
    )

    return button


func _make_button(
    parent: Node,
    label_text: String,
    pos: Vector2,
    button_size: Vector2
) -> Button:
    var button := Button.new()
    button.text = label_text
    button.position = pos
    button.size = button_size
    button.add_theme_font_size_override("font_size", 18)
    parent.add_child(button)
    return button


func _process(_delta: float) -> void:
    if game_over:
        return

    if Input.is_action_just_pressed("interact"):
        _interact()

    _check_nearest_door()


func _check_nearest_door() -> void:
    if not is_instance_valid(player):
        return

    var best_distance := 2.5
    var best_index := -1

    for i in range(room_doors.size()):
        if room_doors[i]["opened"]:
            continue

        var door_position: Vector3 = Vector3(
            -3.1,
            1.0,
            room_doors[i]["z"]
        )

        var distance := player.global_position.distance_to(
            door_position
        )

        if distance < best_distance:
            best_distance = distance
            best_index = i

    nearby_door = best_index
    _update_interaction_prompt()


func _update_interaction_prompt() -> void:
    if nearby_door >= 0:
        prompt.text = "اضغط ENTER لفتح الغرفة %d" % (
            nearby_door + 1
        )
    else:
        prompt.text = ""


func _interact() -> void:
    if game_over:
        return

    if nearby_door >= 0:
        _open_room(nearby_door)


func _open_room(index: int) -> void:
    if index < 0 or index >= room_doors.size():
        return

    if room_doors[index]["opened"]:
        return

    room_doors[index]["opened"] = true
    opened_rooms.append(index + 1)

    var door: StaticBody3D = room_doors[index]["door"]

    if is_instance_valid(door):
        door.queue_free()

    door_sound.play()

    _room_scare(index + 1)

    nearby_door = -1
    _update_interaction_prompt()

    _status(
        "فتحت الغرفة %d... هناك شيء يتحرك في الظلام!" % (
            index + 1
        )
    )


func _room_scare(room_number: int) -> void:
    if scare_sound:
        scare_sound.play()

    # Sudden red light.
    var flash := OmniLight3D.new()
    flash.light_color = Color(1.0, 0.015, 0.005)
    flash.light_energy = 5.0
    flash.omni_range = 7.0
    flash.position = player.global_position + Vector3(0, 2, -1)
    add_child(flash)

    var timer := get_tree().create_timer(0.45)
    timer.timeout.connect(func():
        if is_instance_valid(flash):
            flash.queue_free()
    )

    if room_number == 3:
        if is_instance_valid(monster):
            monster.global_position = (
                player.global_position +
                Vector3(0, 0, -7)
            )
            monster.chase_active = true

    elif room_number == 5:
        if is_instance_valid(monster):
            monster.chase_active = true


func _status(message: String) -> void:
    if prompt:
        prompt.text = message

    if objective:
        objective.text = (
            "المهمة: اهرب إلى باب الخروج!"
            if evidence_found
            else "المهمة: اعثر على ملف 13"
        )


func _on_evidence(body: Node3D) -> void:
    if body != player or evidence_found or game_over:
        return

    evidence_found = true

    evidence_area.queue_free()
    pickup_sound.play()
    growl_sound.play()

    monster.global_position = (
        player.global_position + Vector3(0, 0, 5.5)
    )

    monster.chase_active = true

    if is_instance_valid(exit_door):
        exit_door.queue_free()

    door_sound.play()

    _status(
        "وجدت ملف 13! الوحش خلفك — اهرب إلى المخرج!"
    )


func _on_exit_entered(body: Node3D) -> void:
    if body != player or not evidence_found or game_over:
        return

    game_over = true
    won = true

    monster.chase_active = false
    player.set_controls_enabled(false)

    victory_sound.play()

    overlay.visible = true

    result_label.text = (
        "نجوت من الجناح الأخير!\n"
        + "لكن ملف 13 لم ينتهِ..."
    )


func _on_caught() -> void:
    if game_over:
        return

    game_over = true

    monster.chase_active = false
    player.set_controls_enabled(false)

    overlay.visible = true

    result_label.text = (
        "تم الإمساك بك!\n"
        + "حاول الهروب مرة أخرى."
    )


func _restart() -> void:
    get_tree().reload_current_scene()
