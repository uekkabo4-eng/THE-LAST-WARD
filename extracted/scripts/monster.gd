class_name MonsterController
extends CharacterBody3D

var target: Node3D
var chase_active := false
var speed: float = 4.15
var gravity: float = 18.0
var attack_distance: float = 1.25
var attack_cooldown: float = 0.0
var animation_time: float = 0.0
signal caught_player
var body_mesh: MeshInstance3D

func _ready() -> void:
    var collision := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.40
    capsule.height = 2.0
    collision.shape = capsule
    add_child(collision)

    body_mesh = MeshInstance3D.new()
    var mesh := CapsuleMesh.new()
    mesh.radius = 0.40
    mesh.height = 2.0
    body_mesh.mesh = mesh
    var skin := StandardMaterial3D.new()
    skin.albedo_color = Color(0.018, 0.012, 0.016)
    skin.roughness = 0.98
    body_mesh.material_override = skin
    add_child(body_mesh)

    for x in [-0.15, 0.15]:
        var eye := MeshInstance3D.new()
        var eye_mesh := SphereMesh.new()
        eye_mesh.radius = 0.068
        eye.mesh = eye_mesh
        var eye_mat := StandardMaterial3D.new()
        eye_mat.albedo_color = Color(1.0, 0.012, 0.004)
        eye_mat.emission_enabled = true
        eye_mat.emission = Color(1.0, 0.005, 0.001)
        eye_mat.emission_energy_multiplier = 3.0
        eye.material_override = eye_mat
        eye.position = Vector3(x, 0.48, -0.34)
        add_child(eye)

func _physics_process(delta: float) -> void:
    if not is_instance_valid(target):
        return
    attack_cooldown = maxf(0.0, attack_cooldown - delta)
    animation_time += delta
    if chase_active:
        var offset := target.global_position - global_position
        offset.y = 0.0
        if offset.length() > attack_distance:
            var dir := offset.normalized()
            velocity.x = dir.x * speed
            velocity.z = dir.z * speed
            look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z), Vector3.UP)
        else:
            velocity.x = 0.0
            velocity.z = 0.0
            if attack_cooldown <= 0.0:
                attack_cooldown = 1.4
                caught_player.emit()
        body_mesh.position.y = sin(animation_time * 8.0) * 0.045
    else:
        velocity.x = move_toward(velocity.x, 0.0, speed * delta)
        velocity.z = move_toward(velocity.z, 0.0, speed * delta)
    if not is_on_floor():
        velocity.y -= gravity * delta
    else:
        velocity.y = 0.0
    move_and_slide()
