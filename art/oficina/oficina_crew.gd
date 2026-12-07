class_name OficinaCrew
extends RefCounted
## Who hangs around the oficina, by how far the career has got (chapter 1 slice, 2026-12-06), and a
## ready-made live backdrop of the shed with the current car and that crew, for the hub screen.
## The hub layout belongs to the UI pass: drop backdrop() behind the panels when the direction is picked.
## Order matters: the cast takes StoryStage.OFICINA_SPOTS in order (point, cross, lean, talk, cross).

## [cast id, job that brings them in ("" = from the start)]
const CREW := [["seu_dito", ""], ["juca", ""], ["lia", ""], ["ademar", "aterro_intercept"],
	["tiao", "aterro_pega"], ["sonia", "lapa_pega"]]


static func crew(done: Array = Game.completed_jobs) -> PackedStringArray:
	var out := PackedStringArray()
	for c in CREW:
		if str(c[1]) == "" or str(c[1]) in done:
			out.append(str(c[0]))
	# Five spots in the shed. Ademar only drops by (he buys, he is not crew), so he goes first.
	if out.size() > StoryStage.OFICINA_SPOTS.size():
		out.remove_at(out.find("ademar"))
	while out.size() > StoryStage.OFICINA_SPOTS.size():
		out.remove_at(out.size() - 1)
	return out


## The shed, the car you drive now and the crew, as a StoryStage the caller adds to its tree.
static func backdrop(tod := "dusk", cam := "wide") -> StoryStage:
	var st := StoryStage.new()
	st.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	st.ready.connect(func(): st.setup({"district": "oficina", "tod": tod, "cam": cam, "move": "none",
		"cars": Game.current_car, "wear": 0.15, "people": ",".join(crew())}))
	return st
