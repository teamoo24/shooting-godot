extends Area2D

export var speed = 300.0
var invincible = false


# Declare member variables here. Examples:
# var a = 2
# var b = "text"


# Called when the node enters the scene tree for the first time.
func _ready():
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta):
	var dir = Vector2.ZERO
	if Input.is_action_pressed("ui_left"):
		dir.x -= 1
	if Input.is_action_pressed("ui_right"):
		dir.x += 1
	if Input.is_action_pressed("ui_up"):
		dir.y -= 1
	if Input.is_action_pressed("ui_down"):
		dir.y += 1
	position += dir * speed * delta
	position.x = clamp(position.x, 12.8, 467.2)
	position.y = clamp(position.y, 12.8, 707.2)

func is_invincible():
    return invincible

func start_invincible():
	invincible = true
	for i in range(10):
		$Sprite.modulate.a = 0.3
		yield(get_tree().create_timer(0.1), "timeout")
		$Sprite.modulate.a = 1.0
		yield(get_tree().create_timer(0.1), "timeout")
	invincible = false
