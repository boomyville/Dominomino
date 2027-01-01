extends SceneTree
## Scores a model on eval_prompts.json, one try each (no retries, so models are compared fairly).
##   godot --headless --path . -s tools/domino_ai/eval.gd -- <ollama model name>

const DominoAI = preload("res://scripts/ai/domino_ai.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const Ollama = preload("res://scripts/ai/ollama_client.gd")

var answer := ""
var failure := ""


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var model: String = args[0] if not args.is_empty() else "hf.co/qvac/BotPsy-0.8B-GGUFs:Q8_0"
	var client = Ollama.new()
	root.add_child(client)
	client.line.connect(func(d): answer += str(d.get("message", {}).get("content", "")))
	client.done.connect(func(e): failure = e)
	var tests: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tools/domino_ai/eval_prompts.json"))
	var passed := 0
	for t in tests:
		answer = ""
		var target := DominoAI.mentioned(t.request, Dominoes.CATALOGUE)
		client.send("/api/chat", {"model": model, "messages": DominoAI.messages(t.request, target), "stream": false,
				"format": DominoAI.reply_schema(), "think": false, "options": {"temperature": 0.2, "num_ctx": 4096, "num_predict": 600}})
		while client.busy():
			await process_frame
		if failure != "":
			print("Stopped: ", failure)
			quit(1)
			return
		var why := grade(t, DominoAI.corrected(JSON.parse_string(answer), DominoAI.stated(t.request), target), target)
		if why == "":
			passed += 1
		print("PASS  " if why == "" else "FAIL  ", t.request, "" if why == "" else "\n      %s\n      %s" % [why, answer])
	print("%s: %d / %d" % [model, passed, tests.size()])
	quit()


## "" when the answer is what was asked for.
func grade(t: Dictionary, reply, target: Dictionary) -> String:
	if not (reply is Dictionary):
		return "not JSON"
	if reply.get("action") != t.action:
		return "action should be " + t.action
	if t.action == "unsupported":
		return ""
	var got := DominoAI.apply(reply, target)
	if got.has("error"):
		return got.error
	var one := DominoAI.short_view(got.row)
	if t.has("rarity") and one.get("rarity") != t.rarity:
		return "rarity should be " + t.rarity
	if t.has("condition") and one.get("condition", "always") != t.condition:
		return "condition should be " + t.condition
	if t.has("effects"):
		var have := {}
		for e in one.effects:
			have[e.type] = e.get("amount")
		for type in t.effects:
			if not have.has(type):
				return "missing effect " + type
			if t.effects[type] != null and int(have[type] if have[type] != null else -1) != int(t.effects[type]):
				return "%s should be %d" % [type, t.effects[type]]
		if have.size() != t.effects.size():
			return "extra effects"
	return ""
