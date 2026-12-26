class_name Evidence
extends Node3D
## A glowing case the player grips to scan.

var mission: Mission
var clue := ""
var found := false

func _ready() -> void:
	add_to_group("grabbable")
	Build.mesh(self, Vector3(0.22, 0.1, 0.16), Vector3.ZERO, Build.mat(Color(0.1, 0.1, 0.12), 0.4, 0.6))
	Build.mesh(self, Vector3(0.23, 0.015, 0.17), Vector3.ZERO, Build.mat(Color(0.2, 1.0, 0.8), 1, 0, 2.5))
	Build.text(self, "EVIDENCE", Vector3(0, 0.2, 0), 0.0014, Color(0.4, 1.0, 0.85)).billboard = BaseMaterial3D.BILLBOARD_ENABLED

func reset() -> void:
	found = false
	visible = true

func grab_distance(hand: Hand) -> float:
	var d := hand.global_position.distance_to(global_position)
	return d if not found and d < 0.35 else INF

func grab(_hand: Hand) -> Object:
	found = true
	visible = false
	mission.evidence_found(self)
	return self

func release(_hand: Hand) -> void:
	pass
