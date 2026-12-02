extends Node2D

@export_group("Enemy pool")
@export var enemy_pool: Array[EnemyData]

@export_group("Wave Setting")
@export var base_wave_budget: float = 10
@export var budget_per_wave: float = 5
@export var spawn_interval: float = 1
@export var spawn_distance: float = 450
@export var exponential_value: float = 1.3

@export_group("Boss Settings")
@export var boss_wave_interval: int = 5
@export var boss_base_enemy: EnemyData = null
@export var boss_stat_multiplier: float = 3.0
@export var boss_speed_multiplier: float = 1.15
@export var boss_visual_scale: float = 1.75

@onready var spawn_timer: Timer = $Spawn_timer
@onready var intermission_timer: Timer = $Intermission_Timer
@export var time_between_wave: float

@onready var spawn_points := $Spawn_point.get_children()

var player: Node2D
var wave_number: int = 0
var remaining_budget: float = 0
var alive_power: float = 0
var wave_finished: bool = false
var _boss_spawned_this_wave: bool = false


func _ready() -> void:
	intermission_timer.wait_time = time_between_wave
	player = get_tree().get_first_node_in_group("Player")
	spawn_timer.wait_time = spawn_interval

	start_next_wave()


func get_random_spawn_pos() -> Vector2:
	if spawn_points.is_empty():
		push_warning("No spawn points found")
		return player.global_position
	var chosen_point = spawn_points.pick_random()
	return chosen_point.global_position


func start_next_wave() -> void:
	wave_number += 1
	_boss_spawned_this_wave = false

	remaining_budget = base_wave_budget * pow(wave_number, exponential_value)
	remaining_budget = roundf(remaining_budget)
	alive_power = 0
	wave_finished = false

	print("================================================")
	print("Wave: ", wave_number)
	print("Wave budget: ", remaining_budget)

	if boss_wave_interval > 0 and wave_number % boss_wave_interval == 0:
		spawn_boss()

	spawn_timer.start()


func spawn_boss() -> void:
	if _boss_spawned_this_wave or player == null:
		return

	var base_data := _pick_boss_base_data()
	if base_data == null or base_data.enemy_scene == null:
		push_warning("SpawnManager: no valid base EnemyData found for boss.")
		return

	var scaled_data := _create_scaled_boss_data(base_data)
	var boss_enemy = scaled_data.enemy_scene.instantiate()
	boss_enemy.enemy_data = scaled_data
	boss_enemy.add_to_group("boss")
	boss_enemy.died.connect(_on_enemy_died)
	boss_enemy.global_position = get_random_spawn_pos()

	get_tree().current_scene.add_child(boss_enemy)
	boss_enemy.scale = Vector2.ONE * boss_visual_scale

	_boss_spawned_this_wave = true
	alive_power += scaled_data.spawn_cost

	print("BOSS SPAWNED: ", scaled_data.enemy_name, " (x", boss_stat_multiplier, " stats)")


func _pick_boss_base_data() -> EnemyData:
	if boss_base_enemy != null and boss_base_enemy.enemy_scene != null:
		return boss_base_enemy

	var valid: Array[EnemyData] = []
	for data in enemy_pool:
		if data != null and data.enemy_scene != null:
			valid.append(data)

	return valid.pick_random() if not valid.is_empty() else null


func _create_scaled_boss_data(source: EnemyData) -> EnemyData:
	var data := source.duplicate(true) as EnemyData
	var mult := maxf(1.0, boss_stat_multiplier)

	data.enemy_name = "BOSS " + source.enemy_name
	data.enemy_max_health = maxi(1, roundi(float(source.enemy_max_health) * mult))
	data.attack_dmg = maxi(1, roundi(float(source.attack_dmg) * mult))
	data.speed = source.speed * boss_speed_multiplier
	data.xp_reward = source.xp_reward * mult
	data.spawn_cost = maxf(1.0, source.spawn_cost * mult)
	data.enemy_level = source.enemy_level + max(1, int(wave_number / max(1, boss_wave_interval)))
	return data


func _on_spawn_timer_timeout() -> void:
	if remaining_budget <= 0:
		spawn_timer.stop()
		if alive_power <= 0:
			finish_wave()
		return

	var available_enemy: Array[EnemyData] = []
	for data in enemy_pool:
		if data == null:
			continue
		if data.enemy_scene == null or data.spawn_cost <= 0 or data.spawn_weight <= 0:
			continue
		if data.spawn_cost <= remaining_budget:
			available_enemy.append(data)

	if available_enemy.is_empty():
		if alive_power <= 0:
			remaining_budget = 0
			finish_wave()
		return

	var chosen := pick_weighted(available_enemy)
	if chosen:
		spawn_enemy(chosen)


func spawn_enemy(data: EnemyData) -> void:
	if player == null:
		return

	var new_enemy = data.enemy_scene.instantiate()
	new_enemy.enemy_data = data
	new_enemy.died.connect(_on_enemy_died)
	new_enemy.global_position = get_random_spawn_pos()

	get_tree().current_scene.add_child(new_enemy)

	remaining_budget -= data.spawn_cost
	alive_power += data.spawn_cost

	if remaining_budget <= 0:
		spawn_timer.stop()


func finish_wave() -> void:
	if wave_finished:
		return

	wave_finished = true
	spawn_timer.stop()
	print("================ WAVE CLEARED ================")
	intermission_timer.start()


func _on_enemy_died(power_cost: float) -> void:
	alive_power -= power_cost
	alive_power = max(0.0, alive_power)

	if remaining_budget <= 0 and alive_power <= 0:
		finish_wave()


func _on_intermission_timer_timeout() -> void:
	start_next_wave()


func pick_weighted(list: Array[EnemyData]) -> EnemyData:
	var total := 0.0
	for data in list:
		total += data.spawn_weight

	if total <= 0.0:
		return null

	var roll := randf() * total
	for data in list:
		roll -= data.spawn_weight
		if roll <= 0.0:
			return data

	return list.back()
