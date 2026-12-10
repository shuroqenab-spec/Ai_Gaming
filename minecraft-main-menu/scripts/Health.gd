
extends Node

signal health_changed(current_health: int, max_health: int)
signal died

@export var max_health: int = 100

var current_health: int
var is_dead: bool = false


func _ready() -> void:
	current_health = max_health


func take_damage(amount: int) -> void:

	if is_dead or amount <= 0:
		return

	current_health = maxi(0, current_health - amount)

	health_changed.emit(current_health, max_health)

	print("Damage Taken: ", amount)
	print("Current Health: ", current_health)

	if current_health == 0:
		is_dead = true
		died.emit()
		print("Player Died")


func heal(amount: int) -> void:

	if is_dead or amount <= 0:
		return

	current_health = mini(max_health, current_health + amount)

	health_changed.emit(current_health, max_health)


func reset_health() -> void:

	is_dead = false
	current_health = max_health

	health_changed.emit(current_health, max_health)

func restore_health(saved_health: int) -> void:

	current_health = clampi(
		saved_health,
		0,
		max_health
	)

	is_dead = current_health == 0

	health_changed.emit(
		current_health,
		max_health
	)
