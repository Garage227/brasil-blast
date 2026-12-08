extends SceneTree
## Writes the Pancadaria side jobs (takedown attack against the clock) to res://data/missions/.
## Run: godot --headless -s res://tools/make_pancadaria.gd

func _init() -> void:
	var a := MissionDef.new()
	a.id = "aterro_pancadaria"
	a.title = "Pancadaria no Aterro"
	a.type = "pancadaria"
	a.tier = 1
	a.district = "aterro"
	a.time_of_day = "dusk"
	a.phone_text = "Aqui é o Bigode, do bicho. A turma do Major resolveu fazer racha no Aterro hoje, tudo de carro roubado. Tira eles da pista no muque, sem tiro, que é pra não chamar a polícia. Pago por cabeça."
	a.brief = "Dois minutos no Aterro: jogue os carros da turma no muro e no trânsito. Sem armas. Cada carro que dança paga na hora; bata a meta pelo pagamento do bico (prata e ouro pagam mais)."
	a.pay = 1200
	a.reputation = 2
	a.start_offset = 40.0
	a.time_limit = 120.0
	a.weapons_allowed = false
	a.takedown_goal = 3          # 2026-12-06: 5 was out of reach (AI 0-2 in 120 s on the old and new ram model)
	a.radio = [
		{"event": "start", "who": "Bigode", "text": "Tão aí na frente. No muque, hein!"},
		{"event": "half", "who": "Bigode", "text": "Metade do Aterro. Tem mais vindo."},
		{"event": "hurry", "who": "Bigode", "text": "Vinte segundos, garoto!"},
		{"event": "win", "who": "Bigode", "text": "Que festa! Passa aqui pra pegar o teu."},
		{"event": "lose", "who": "Bigode", "text": "Fraquinho hoje, hein."},
	]
	ResourceSaver.save(a, MissionDef.DIR + a.id + ".tres")

	var b := MissionDef.new()
	b.id = "lapa_pancadaria"
	b.title = "Pancadaria na Lapa"
	b.type = "pancadaria"
	b.tier = 2
	b.district = "lapa"
	b.time_of_day = "night"
	b.phone_text = "Bigode de novo. Agora é na Lapa, de madrugada, e os moleques vieram de carro forte. Rua estreita, curva fechada: é parede pra todo lado. Mesma regra: no muque."
	b.brief = "Cem segundos na Lapa à noite, ruas estreitas e mais gente na pista. Sem armas. Cada um que dança paga na hora; bata a meta pelo bico."
	b.pay = 2000
	b.reputation = 2
	b.start_offset = 70.0
	b.time_limit = 100.0
	b.weapons_allowed = false
	b.takedown_goal = 4
	b.radio = [
		{"event": "start", "who": "Bigode", "text": "Lapa é parede pra todo lado. Aproveita."},
		{"event": "half", "who": "Bigode", "text": "Passou dos Arcos? Continua!"},
		{"event": "hurry", "who": "Bigode", "text": "Tá acabando o tempo!"},
		{"event": "win", "who": "Bigode", "text": "A Lapa vai falar disso uma semana."},
		{"event": "lose", "who": "Bigode", "text": "Na próxima, mais pé."},
	]
	ResourceSaver.save(b, MissionDef.DIR + b.id + ".tres")
	print("wrote pancadaria jobs")
	quit()
