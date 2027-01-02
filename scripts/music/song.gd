extends RefCounted
## Song data. Notes are stored as SCALE STEPS, not pitches, so changing key or scale moves the whole song.
## note = {t: track, s: start step, l: length, d: scale step (drums: 0 kick, 1 snare, 2 hat)}

const STEPS := 16
const TRACKS := ["Lead", "Chords", "Bass", "Drums"]
const BASE := [60, 60, 36, 0]
const SCALES := {"Major": [0, 2, 4, 5, 7, 9, 11], "Minor": [0, 2, 3, 5, 7, 8, 10],
	"Harmonic minor": [0, 2, 3, 5, 7, 8, 11], "Dorian": [0, 2, 3, 5, 7, 9, 10],
	"Phrygian": [0, 1, 3, 5, 7, 8, 10], "Pentatonic": [0, 2, 4, 7, 9]}
const KEYS := ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]

## Sound name: General MIDI program (for the export)
const SOUNDS := {"Flute": 73, "Soft": 89, "Pluck": 24, "Bell": 14, "Organ": 16, "Bass": 33, "Beep": 80,
	"Pulse 25": 80, "Pulse 12": 80, "Chip tri": 80, "Saw": 81, "Strings": 48, "Marimba": 12, "Brass": 61}

## Premade bars per track: [start, length, scale step]
const BARS := [
	{"Climb": [[0,4,0],[4,4,2],[8,4,4],[12,4,7]], "Hop": [[0,2,4],[2,2,4],[6,2,2],[8,4,4],[12,4,0]],
	"Wave": [[0,3,2],[3,3,3],[6,2,4],[8,3,3],[11,3,2],[14,2,1]], "Run": [[0,2,7],[2,2,6],[4,2,5],[6,2,4],[8,2,3],[10,2,2],[12,4,0]],
	"Call": [[0,6,4],[8,2,5],[10,6,4]],
	"Fall": [[0,4,7],[4,4,4],[8,4,2],[12,4,0]],
	"Zigzag": [[0,2,0],[2,2,4],[4,2,1],[6,2,5],[8,2,2],[10,2,6],[12,2,3],[14,2,7]],
	"Skip": [[0,3,0],[3,1,2],[4,3,4],[7,1,2],[8,3,5],[11,1,4],[12,4,2]],
	"Echo": [[0,2,4],[2,2,5],[4,4,4],[8,2,2],[10,2,3],[12,4,2]],
	"Fanfare": [[0,2,0],[2,1,0],[3,1,0],[4,4,4],[8,2,2],[10,2,4],[12,4,7]],
	"Lazy": [[0,10,2],[10,6,1]],
	"Sneak": [[0,2,0],[4,2,1],[8,2,2],[10,2,1],[14,2,0]],
	"Rush": [[0,1,0],[1,1,1],[2,1,2],[3,1,3],[4,1,4],[5,1,5],[6,1,6],[7,1,7],[8,1,6],[9,1,5],[10,1,4],[11,1,3],[12,1,2],[13,1,1],[14,1,2],[15,1,4]],
	"Blips": [[0, 1, 7],[2, 1, 7],[3, 1, 4],[6, 1, 7],[8, 1, 6],[10, 1, 6],[11, 1, 4],[14, 1, 2]],
	"Cascade": [[0, 1, 7],[1, 1, 4],[2, 1, 2],[3, 1, 0],[4, 1, 6],[5, 1, 4],[6, 1, 2],[7, 1, 0],[8, 1, 5],[9, 1, 3],[10, 1, 2],[11, 1, 0],[12, 1, 4],[13, 1, 2],[14, 1, 1],[15, 1, 0]],
	"Hero": [[0, 3, 0],[3, 3, 4],[6, 2, 7],[8, 3, 6],[11, 3, 4],[14, 2, 5]],
	"Clash": [[0,1,7],[1,1,7],[3,2,6],[6,2,7],[8,1,4],[9,1,4],[11,2,3],[14,2,4]],
	"Charge": [[0,2,0],[2,1,0],[3,1,2],[4,2,4],[6,2,2],[8,4,5],[12,2,4],[14,2,6]],
	"Looming": [[0,6,0],[6,2,1],[8,6,0],[14,2,-1]],
	"Mountain King (Grieg)": [[0,2,0],[2,2,1],[4,2,2],[6,2,3],[8,2,4],[10,2,2],[12,4,4]],
	"Fate (Beethoven)": [[2,2,4],[4,2,4],[6,2,4],[8,8,2]]},
	{"Hold": [[0,16,0],[0,16,2],[0,16,4]], "Stabs": [[0,2,0],[0,2,2],[0,2,4],[8,2,0],[8,2,2],[8,2,4]],
	"Arp": [[0,4,0],[4,4,2],[8,4,4],[12,4,2]],
	"Pulse": [[0,2,0],[0,2,2],[0,2,4],[4,2,0],[4,2,2],[4,2,4],[8,2,0],[8,2,2],[8,2,4],[12,2,0],[12,2,2],[12,2,4]],
	"Offbeat": [[2,2,0],[2,2,2],[2,2,4],[6,2,0],[6,2,2],[6,2,4],[10,2,0],[10,2,2],[10,2,4],[14,2,0],[14,2,2],[14,2,4]],
	"Roll": [[0,2,0],[2,2,2],[4,2,4],[6,2,7],[8,2,4],[10,2,2],[12,2,4],[14,2,2]],
	"Bubble": [[0, 1, 0],[1, 1, 2],[2, 1, 4],[3, 1, 0],[4, 1, 2],[5, 1, 4],[6, 1, 0],[7, 1, 2],[8, 1, 4],[9, 1, 0],[10, 1, 2],[11, 1, 4],[12, 1, 0],[13, 1, 2],[14, 1, 4],[15, 1, 0]],
	"Sparkle": [[0, 1, 4],[1, 1, 2],[2, 1, 0],[3, 1, 2],[8, 1, 4],[9, 1, 2],[10, 1, 0],[11, 1, 2]]},
	{"Root": [[0,8,0],[8,8,0]], "Bounce": [[0,2,0],[4,2,7],[8,2,0],[12,2,7]], "Walk": [[0,4,0],[4,4,2],[8,4,4],[12,4,5]],
	"Drive": [[0,2,0],[2,2,0],[4,2,0],[6,2,0],[8,2,0],[10,2,0],[12,2,0],[14,2,0]],
	"Gallop": [[0,2,0],[2,1,0],[3,1,0],[4,2,0],[6,1,0],[7,1,0],[8,2,0],[10,1,0],[11,1,0],[12,2,0],[14,1,0],[15,1,0]],
	"Slide": [[0,4,4],[4,4,2],[8,4,1],[12,4,0]],
	"Siege": [[0,1,0],[2,1,0],[3,1,0],[4,1,0],[6,1,7],[8,1,0],[10,1,0],[11,1,0],[12,1,6],[14,1,4]],
	"Pump": [[0, 1, 0],[2, 1, 7],[4, 1, 0],[6, 1, 7],[8, 1, 0],[10, 1, 7],[12, 1, 0],[14, 1, 7]]},
	{"Rock": [[0,1,0],[4,1,1],[8,1,0],[12,1,1],[0,1,2],[2,1,2],[4,1,2],[6,1,2],[8,1,2],[10,1,2],[12,1,2],[14,1,2]],
	"Four": [[0,1,0],[4,1,0],[8,1,0],[12,1,0],[2,1,2],[6,1,2],[10,1,2],[14,1,2]], "March": [[0,1,0],[4,1,1],[8,1,0],[10,1,1],[12,1,1],[14,1,1]],
	"Half": [[0,1,0],[8,1,1],[0,1,2],[4,1,2],[8,1,2],[12,1,2]],
	"Break": [[0,1,0],[3,1,0],[10,1,0],[4,1,1],[12,1,1],[0,1,2],[2,1,2],[4,1,2],[6,1,2],[8,1,2],[10,1,2],[12,1,2],[14,1,2]],
	"Fill": [[0,1,0],[8,1,0],[4,1,1],[10,1,1],[12,1,1],[13,1,1],[14,1,1],[15,1,1],[2,1,2],[6,1,2]],
	"Chip": [[0, 1, 0],[6, 1, 0],[8, 1, 0],[4, 1, 1],[12, 1, 1],[1, 1, 2],[2, 1, 2],[3, 1, 2],[5, 1, 2],[7, 1, 2],[9, 1, 2],[10, 1, 2],[11, 1, 2],[13, 1, 2],[14, 1, 2],[15, 1, 2]]}]

## What Shuffle writes with, so the parts suit each other.
const MOODS := {
	"Adventure": {"bpm": 118, "scale": "Major", "lead": ["Climb", "Call", "Fanfare", "Skip", "Echo"], "chords": ["Stabs", "Arp", "Pulse"],
		"bass": ["Bounce", "Walk"], "drums": ["Rock", "March"], "progressions": [[0, 3, 4, 4, 0, 3, 4, 0], [0, 5, 3, 4, 0, 5, 4, 0]]},
	"Battle": {"bpm": 150, "scale": "Harmonic minor", "lead": ["Clash", "Charge", "Rush", "Zigzag", "Run"], "chords": ["Stabs", "Offbeat", "Pulse"],
		"bass": ["Siege", "Drive", "Gallop"], "drums": ["Break", "Four"], "progressions": [[0, 0, 5, 4, 0, 3, 4, 0], [0, 5, 6, 4, 0, 5, 4, 0]]},
	"Calm": {"bpm": 84, "scale": "Major", "lead": ["Lazy", "Wave", "Fall", "Call"], "chords": ["Hold", "Arp", "Roll"],
		"bass": ["Root", "Slide"], "drums": ["Half"], "progressions": [[0, 5, 3, 4, 0, 5, 3, 0], [0, 2, 3, 4, 5, 3, 4, 0]]},
	"Chiptune": {"bpm": 140, "scale": "Major", "lead": ["Blips", "Cascade", "Hero", "Zigzag", "Rush"], "chords": ["Bubble", "Sparkle"],
		"bass": ["Pump", "Drive"], "drums": ["Chip"], "progressions": [[0, 4, 5, 3, 0, 4, 3, 0], [5, 3, 0, 4, 5, 3, 4, 0]],
		"sounds": ["Pulse 25", "Pulse 12", "Chip tri"]}}

var bpm := 110
var key := 0
var scale := "Major"
var bars := 4
var sounds: Array = ["Flute", "Soft", "Bass"]     # lead, chords, bass
var volumes: Array = [80, 60, 80, 80]            # percent, per track
var notes: Array = []


func midi_note(n: Dictionary) -> int:
	if n.t == 3:
		return [36, 38, 42][n.d]
	var steps: Array = SCALES[scale]
	return BASE[n.t] + key + 12 * floori(float(n.d) / steps.size()) + steps[posmod(n.d, steps.size())]


## Swap one bar of one track for a premade bar, moved up by `shift` scale steps.
func put_bar(track: int, bar: int, bar_name: String, shift := 0) -> void:
	var from := bar * STEPS
	notes = notes.filter(func(n): return n.t != track or n.s < from or n.s >= from + STEPS)
	for p in BARS[track][bar_name]:
		var d: int = p[2] + (0 if track == 3 else shift)
		if track == 1:
			d = posmod(d, SCALES[scale].size())     # chords stay close together instead of leaping about
		notes.append({"t": track, "s": from + p[0], "l": p[1], "d": d})


## A whole new 8 bar tune: one idea, an answer, the idea again, then an ending.
func shuffle(mood := "Adventure") -> void:
	var m: Dictionary = MOODS[mood]
	bpm = m.bpm
	scale = m.scale
	bars = 8
	notes = []
	if m.has("sounds"):
		sounds = m.sounds.duplicate()
	var progression: Array = m.progressions.pick_random()
	var ideas: Array = m.lead.duplicate()
	ideas.shuffle()
	var chords: String = m.chords.pick_random()
	var bass: String = m.bass.pick_random()
	var drums: String = m.drums.pick_random()
	for bar in bars:
		var chord: int = progression[bar]
		put_bar(0, bar, ideas[[0, 1, 0, 2][bar % 4]])
		put_bar(1, bar, chords, chord)
		put_bar(2, bar, bass, chord)
		put_bar(3, bar, "Fill" if bar == 3 else drums)
		_fit_lead(bar, chord)
	notes = notes.filter(func(n): return n.t != 0 or n.s < 7 * STEPS)
	for p in [[0, 4, 2], [4, 4, 1], [8, 8, 0]]:
		notes.append({"t": 0, "s": 7 * STEPS + p[0], "l": p[1], "d": p[2]})


## Move the lead's on-beat notes to the nearest note of the chord under them, so they don't clash.
func _fit_lead(bar: int, chord: int) -> void:
	var size: int = SCALES[scale].size()
	var tones := [posmod(chord, size), posmod(chord + 2, size), posmod(chord + 4, size)]
	for n in notes:
		if n.t != 0 or n.s < bar * STEPS or n.s >= (bar + 1) * STEPS or n.s % 4 != 0:
			continue
		for off in [0, 1, -1, 2, -2]:
			if n.d + off >= 0 and posmod(n.d + off, size) in tones:
				n.d += off
				break


func to_dict() -> Dictionary:
	return {"bpm": bpm, "key": key, "scale": scale, "bars": bars, "notes": notes,
		"sounds": sounds, "volumes": volumes}


func from_dict(d: Dictionary) -> void:
	bpm = int(d.get("bpm", 110))
	key = int(d.get("key", 0))
	scale = d.get("scale", "Major") if SCALES.has(d.get("scale", "")) else "Major"
	bars = int(d.get("bars", 4))
	sounds = ["Flute", "Soft", "Bass"]
	var wanted: Array = d.get("sounds", sounds)
	for i in mini(wanted.size(), 3):
		if SOUNDS.has(wanted[i]):
			sounds[i] = wanted[i]
	volumes = [80, 60, 80, 80]
	var loud: Array = d.get("volumes", volumes)
	for i in mini(loud.size(), 4):
		volumes[i] = clampi(int(loud[i]), 0, 100)
	notes = []
	for n in d.get("notes", []):
		notes.append({"t": int(n.t), "s": int(n.s), "l": int(n.l), "d": int(n.d)})


## Standard MIDI file, one channel per track, drums on channel 10.
func to_midi() -> PackedByteArray:
	var events := []       # [tick, order, status, a, b]
	for n in notes:
		if n.s >= bars * STEPS:
			continue
		var ch: int = 9 if n.t == 3 else n.t
		events.append([n.s * 120, 1, 0x90 | ch, midi_note(n), roundi(volumes[n.t] * 1.2)])
		events.append([(n.s + n.l) * 120, 0, 0x80 | ch, midi_note(n), 0])
	events.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var us := 60000000 / bpm
	var data := PackedByteArray([0, 0xFF, 0x51, 3, (us >> 16) & 255, (us >> 8) & 255, us & 255])
	for t in 3:
		data.append_array(PackedByteArray([0, 0xC0 | t, SOUNDS[sounds[t]]]))
	var last := 0
	for e in events:
		var delta: int = e[0] - last
		last = e[0]
		var v := [delta & 127]
		while delta >= 128:
			delta >>= 7
			v.push_front((delta & 127) | 128)
		data.append_array(PackedByteArray(v + [e[2], e[3], e[4]]))
	data.append_array(PackedByteArray([0, 0xFF, 0x2F, 0]))
	var head := "MThd".to_ascii_buffer()
	head.append_array(PackedByteArray([0, 0, 0, 6, 0, 0, 0, 1, 1, 0xE0]))     # 480 ticks a beat
	head.append_array("MTrk".to_ascii_buffer())
	var size := data.size()
	head.append_array(PackedByteArray([(size >> 24) & 255, (size >> 16) & 255, (size >> 8) & 255, size & 255]))
	head.append_array(data)
	return head
