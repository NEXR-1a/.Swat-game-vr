class_name Progress
extends RefCounted
## Unlocks and best results, saved on the device.

static var file := "user://progress.cfg"

var unlocked := 1
var current := 0
var best := {}  # mission index -> [score, rank]

func load_data() -> void:
	var c := ConfigFile.new()
	if c.load(file) != OK:
		return
	unlocked = c.get_value("p", "unlocked", 1)
	current = c.get_value("p", "current", 0)
	best = c.get_value("p", "best", {})

func save() -> void:
	var c := ConfigFile.new()
	c.set_value("p", "unlocked", unlocked)
	c.set_value("p", "current", current)
	c.set_value("p", "best", best)
	c.save(file)

func record(index: int, score: int, rank: String, count: int) -> void:
	if not best.has(index) or score > best[index][0]:
		best[index] = [score, rank]
	unlocked = maxi(unlocked, mini(index + 2, count))
	save()
