extends SceneTree

const Synth = preload("res://scripts/sfx/sfx_synth.gd")


func _initialize() -> void:
	var failures := 0
	for preset in Synth.PRESETS:
		if Synth.render(Synth.roll(preset)).data.size() < 100:
			failures += 1
			print("FAIL ", preset)
	var studio = load("res://scripts/sfx/sound_studio.gd").open_over(self)
	await process_frame
	studio.mutate()
	print("CHECKS: %d  FAILURES: %d" % [Synth.PRESETS.size(), failures])
	quit(1 if failures else 0)
