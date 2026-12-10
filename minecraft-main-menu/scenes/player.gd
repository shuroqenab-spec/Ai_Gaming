
extends CharacterBody2D

@export var speed: float = 100.0
@export var jump_velocity: float = -250.0
@export var gravity: float = 800.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

@onready var health = $Health

const SAFE_FALL_SPEED: float = 350.0
const FALL_DAMAGE_MULTIPLIER: float = 0.2
# Sound effects
@onready var footstep_sound: AudioStreamPlayer2D = $FootstepSound
@onready var jump_sound: AudioStreamPlayer2D = $JumpSound
@onready var land_sound: AudioStreamPlayer2D = $LandSound

var footstep_timer: float = 0.0
var footstep_interval: float = 0.32


func _physics_process(delta: float) -> void:
	if health.is_dead:
		velocity = Vector2.ZERO
		sprite.stop()
		return
	var was_on_floor := is_on_floor()

	# Gravity
	if not is_on_floor():
		velocity.y += gravity * delta

	# Jump
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity
		jump_sound.play()

	# Horizontal movement
	var direction = Input.get_axis("move_left", "move_right")

	velocity.x = direction * speed

	# Character direction
	if direction != 0:
		sprite.flip_h = direction < 0

	var fall_speed: float = velocity.y
	var was_grounded: bool = is_on_floor()

	move_and_slide()

	if not was_grounded and is_on_floor():
		if fall_speed > SAFE_FALL_SPEED:

			var damage: int = int(
				(fall_speed - SAFE_FALL_SPEED)
				* FALL_DAMAGE_MULTIPLIER
			)

			health.take_damage(damage)
	# Landing sound
	if not was_on_floor and is_on_floor():
		land_sound.play()

	# Footstep sound
	if is_on_floor() and absf(get_real_velocity().x) > 1.0:
		footstep_timer += delta

		if footstep_timer >= footstep_interval:
			footstep_sound.play()
			footstep_timer = 0.0
	else:
		footstep_timer = 0.0

	# Update animation
	if not is_on_floor():
		if velocity.y < 0:
			sprite.play("jump")
		else:
			sprite.play("fall")
	elif direction != 0:
		sprite.play("walk")
	else:
		sprite.play("idle")
