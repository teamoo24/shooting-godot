extends Node2D

var EnemyScene = preload("res://scenes/Enemy.tscn")
var BulletScene = preload("res://scenes/Bullet.tscn")
export var fire_interval = 0.15
var fire_cooldown = 0.0
export var scroll_speed = 60.0
var score = 0
var lives = 3

# Declare member variables here. Examples:
# var a = 2
# var b = "text"

# Called when the node enters the scene tree for the first time.
func _ready():
	randomize()
	$SpawnTimer.connect("timeout", self, "spawn_enemy")
	$SpawnTimer.start()
	$Player.connect("area_entered", self, "_on_player_area_entered")
	Bgm.play_bgm()

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta):
	try_fire(delta)
	scroll_background(delta)

func fire_bullet():
	var bullet = BulletScene.instance()
	bullet.position = $Player.position + Vector2(0, -16)
	$Bullets.add_child(bullet)

func try_fire(delta):
	fire_cooldown -= delta
	if Input.is_action_pressed("shoot") and fire_cooldown <= 0.0:
		fire_bullet()
		fire_cooldown = fire_interval

func scroll_background(delta):
	$Background.scroll_offset.y += scroll_speed * delta

func spawn_enemy():
	var enemy = EnemyScene.instance()
	enemy.position = Vector2(rand_range(16, 464), -32)
	enemy.connect("area_entered", self, "_on_enemy_area_entered", [enemy])
	$Enemies.add_child(enemy)

func update_ui():
	$UI/ScoreLabel.text = "Score: " + str(score)
	$UI/LivesLabel.text = "Lives: " + str(lives)

func _on_enemy_area_entered(area, enemy):
	if area.get_parent() == $Bullets:
		area.queue_free()
		enemy.queue_free()
		score += 100
		update_ui()

func _on_player_area_entered(area):
	if area.get_parent() == $Enemies and not $Player.is_invincible():
		area.queue_free()
		lives -= 1
		update_ui()
		if lives > 0:
			$Player.start_invincible()
		else:
			Bgm.stop_bgm()
			GameState.score = score
			get_tree().change_scene("res://scenes/GameOver.tscn")
