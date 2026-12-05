extends Node2D
## PlayerController / PlayerPawn (RFC-GAME-0048 ENG-048-001): Mia's
## overworld pawn. Movement + collision live in OverworldRoot; this
## node is the pawn's body and facing indicator. Mia is the premium
## visual lane: distinct silhouette + hair color against the rough
## world, drawn from primitives (placeholder-grade on purpose).

var facing: Vector2 = Vector2.DOWN

func _draw() -> void:
	# Body 10x12 at local origin (position = top-left).
	draw_rect(Rect2(1, 4, 8, 8), Color(0.10, 0.16, 0.20))          # coat
	draw_rect(Rect2(2, 0, 6, 5), Color(0.92, 0.76, 0.62))           # face
	draw_rect(Rect2(1, 0, 8, 3), Color(0.15, 0.75, 0.45))           # green pak hair
	draw_rect(Rect2(3, 10, 2, 2), Color(0.05, 0.05, 0.08))          # boots
	draw_rect(Rect2(6, 10, 2, 2), Color(0.05, 0.05, 0.08))
	# Facing tick.
	var c := Vector2(5, 6) + facing * 7.0
	draw_circle(c, 1.4, Color(1.0, 0.9, 0.4))

func set_facing(d: Vector2) -> void:
	if d != Vector2.ZERO:
		facing = d
		queue_redraw()
