
extends Node

signal coins_changed(total_coins: int)

const SAVE_PATH := "user://save_data.cfg"

var total_coins: int = 0


func _ready() -> void:
	load_data()


func add_coins(amount: int) -> void:
	if amount <= 0:
		return

	total_coins += amount
	save_data()
	coins_changed.emit(total_coins)

	print("Coins collected: +", amount, " | Total: ", total_coins)


func spend_coins(amount: int) -> bool:
	if amount <= 0 or total_coins < amount:
		return false

	total_coins -= amount
	save_data()
	coins_changed.emit(total_coins)

	return true


func save_data() -> void:
	var config := ConfigFile.new()

	config.set_value("progression", "coins", total_coins)

	var error := config.save(SAVE_PATH)

	if error != OK:
		push_error("Failed to save game data: " + str(error))


func load_data() -> void:
	var config := ConfigFile.new()
	var error := config.load(SAVE_PATH)

	if error == OK:
		total_coins = maxi(
			0,
			int(config.get_value("progression", "coins", 0))
		)
	elif error != ERR_FILE_NOT_FOUND:
		push_error("Failed to load game data: " + str(error))

	coins_changed.emit(total_coins)
