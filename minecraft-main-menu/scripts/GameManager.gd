
extends Node

signal state_changed(previous_state: int, new_state: int)

enum GameState {
	MAIN_MENU,
	LOADING,
	PLAYING,
	PAUSED,
	NPC_CHAT,
	GAME_OVER,
	MULTIPLAYER_LOBBY,
	MENU
}

var current_state: GameState = GameState.MAIN_MENU

var is_multiplayer: bool = false

var world_name: String = "Greenhill"

var session_active: bool = false


func change_state(new_state: GameState) -> void:

	if current_state == new_state:
		return

	var previous_state = current_state

	current_state = new_state

	state_changed.emit(previous_state, current_state)

	print("Game State: ", GameState.keys()[current_state])


func start_session(multiplayer_mode: bool = false) -> void:

	is_multiplayer = multiplayer_mode

	session_active = true

	change_state(GameState.PLAYING)


func end_session() -> void:

	session_active = false

	is_multiplayer = false

	change_state(GameState.MAIN_MENU)


func is_playing() -> bool:

	return current_state == GameState.PLAYING


func is_paused() -> bool:

	return current_state == GameState.PAUSED


func is_game_over() -> bool:

	return current_state == GameState.GAME_OVER
