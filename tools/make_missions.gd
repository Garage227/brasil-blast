extends SceneTree
## Writes the slice's jobs (tier 1 and tier 2) to res://data/missions/*.tres.
## Run: godot --headless -s res://tools/make_missions.gd

func _init() -> void:
	var jobs := []
	var a := MissionDef.new()
	a.id = "aterro_intercept"
	a.title = "Peruas do contrabando"
	a.type = "intercept"
	a.tier = 1
	a.district = "aterro"
	a.phone_text = "Alô, é o Ademar. Duas peruas saem do porto agora com uísque que não é deles nem meu. Vão pelo Aterro até o túnel. Não quero carga, quero sucata. Três mil e quinhentos, e o que sobrar no asfalto é teu."
	a.brief = "Alcance as duas peruas no Aterro e destrua as duas antes do túnel. Duas escoltas armadas andam junto."
	a.pay = 3500
	a.reputation = 10
	a.start_offset = 40.0
	a.enemies = [
		{"kind": "wagon", "offset": 200.0, "lane": -1.75, "role": "target"},
		{"kind": "wagon", "offset": 225.0, "lane": 1.75, "role": "target"},
		{"kind": "sedan", "offset": 180.0, "lane": 5.25, "role": "escort"},
		{"kind": "sedan", "offset": 245.0, "lane": -5.25, "role": "escort"},
	]
	a.radio = [
		{"event": "start", "who": "Ademar", "text": "Elas estão na tua frente. Pisa."},
		{"event": "target_down", "who": "Ademar", "text": "Uma já era. Falta a outra!"},
		{"event": "half", "who": "Ademar", "text": "Metade do Aterro. O túnel não espera."},
		{"event": "win", "who": "Ademar", "text": "Beleza. Passa no ferro-velho que eu acerto contigo."},
		{"event": "lose", "who": "Ademar", "text": "Que vergonha, rapaz."},
	]
	jobs.append(a)

	var b := MissionDef.new()
	b.id = "lapa_getaway"
	b.title = "Fuga pela Lapa"
	b.type = "getaway"
	b.tier = 1
	b.district = "lapa"
	b.phone_text = "Aqui é a Dona Zezé. Tem um pacote no teu banco de trás e a polícia já sabe. Atravessa a Lapa e me entrega no galpão depois dos Arcos. Mas não me traz polícia na porta, ouviu?"
	b.brief = "Cruze a Lapa à noite e chegue ao galpão. A polícia começa na sua cola: despiste (fique 120 m longe por 6 s) até zerar o calor antes de entrar."
	b.pay = 3000
	b.reputation = 10
	b.start_offset = 70.0
	b.goal_offset = -1.0
	b.start_heat = 2
	b.enemies = [
		{"kind": "police", "offset": 18.0, "lane": -5.25, "role": "police"},
		{"kind": "police", "offset": 18.0, "lane": 5.25, "role": "police"},
	]
	b.radio = [
		{"event": "start", "who": "Rádio PX", "text": "Atenção viaturas, Ventania laranja saindo da Mem de Sá!"},
		{"event": "backup", "who": "Rádio PX", "text": "Mais uma viatura entrando na perseguição."},
		{"event": "heat_down", "who": "Rádio PX", "text": "Perdemos o contato visual..."},
		{"event": "half", "who": "Dona Zezé", "text": "Tô vendo os Arcos daqui. Vem limpo."},
		{"event": "win", "who": "Dona Zezé", "text": "Chegou inteiro e sozinho. Assim que eu gosto."},
		{"event": "lose", "who": "Dona Zezé", "text": "Esquece meu número."},
	]
	jobs.append(b)

	var c := MissionDef.new()
	c.id = "aterro_pega"
	c.title = "Pega com o Tião Cromado"
	c.type = "pega"
	c.tier = 1
	c.requires = PackedStringArray(["aterro_intercept", "lapa_getaway"])
	c.district = "aterro"
	c.phone_text = "Fala, laranjinha. Aqui é o Tião Cromado. Ouvi dizer que teu Ventania anda. Pega no Aterro, do Monumento até o túnel, sem tiro. Quem perder entrega o documento do carro."
	c.brief = "Corrida sem armas contra o Tião até o túnel. Quem chegar primeiro leva o carro do outro. Vencer abre a próxima faixa."
	c.pay = 2500
	c.reputation = 20
	c.start_offset = 40.0
	c.weapons_allowed = false
	c.rival_name = "Tião"
	c.pink_slip = "cometa_gt"
	c.enemies = [{"kind": "rival", "offset": 40.0, "lane": 1.75, "role": "rival"}]
	c.radio = [
		{"event": "start", "who": "Tião", "text": "Três, dois, um... e não chora depois."},
		{"event": "go", "who": "Tião", "text": "Vai!"},
		{"event": "half", "who": "Tião", "text": "Tá me vendo pelo retrovisor?"},
		{"event": "win", "who": "Tião", "text": "Tá bom, tá bom. A chave é tua."},
		{"event": "lose", "who": "Tião", "text": "Volta quando tiver motor."},
	]
	jobs.append(c)

	# ---------------------------------------------------------------- tier 2
	var d := MissionDef.new()
	d.id = "lapa_comboio"
	d.title = "Comboio da madrugada"
	d.type = "intercept"
	d.tier = 2
	d.district = "lapa"
	d.phone_text = "Ademar de novo. Gostei do serviço no Aterro. Agora são três peruas cruzando a Lapa de madrugada, com escolta de gente séria. Seis mil, e nenhuma chega no fim da Lapa."
	d.brief = "Três peruas e três escoltas armadas atravessam a Lapa à noite. Destrua as três peruas antes do fim da Lapa."
	d.pay = 6000
	d.reputation = 15
	d.start_offset = 40.0
	d.enemies = [
		{"kind": "wagon", "offset": 200.0, "lane": -1.75, "role": "target"},
		{"kind": "wagon", "offset": 225.0, "lane": 1.75, "role": "target"},
		{"kind": "wagon", "offset": 250.0, "lane": -1.75, "role": "target"},
		{"kind": "sedan", "offset": 180.0, "lane": 5.25, "role": "escort"},
		{"kind": "sedan", "offset": 240.0, "lane": -5.25, "role": "escort"},
		{"kind": "sedan", "offset": 270.0, "lane": 5.25, "role": "escort"},
	]
	d.radio = [
		{"event": "start", "who": "Ademar", "text": "Três dessa vez. A escolta atira primeiro e pergunta depois."},
		{"event": "target_down", "who": "Ademar", "text": "Menos uma!"},
		{"event": "half", "who": "Ademar", "text": "Já passaram dos Arcos. Aperta!"},
		{"event": "win", "who": "Ademar", "text": "Serviço de gente grande. O dinheiro tá na oficina."},
		{"event": "lose", "who": "Ademar", "text": "Achei que tu era melhor que isso."},
	]
	jobs.append(d)

	var e := MissionDef.new()
	e.id = "aterro_fuga"
	e.title = "Fuga pelo Aterro"
	e.type = "getaway"
	e.tier = 2
	e.district = "aterro"
	e.phone_text = "Dona Zezé. A coisa esquentou: três viaturas já sabem da encomenda. Atravessa o Aterro no fim da tarde e entra no túnel limpo. Pago cinco e meio."
	e.brief = "Atravesse o Aterro ao entardecer com três viaturas na cola. Zere o calor (120 m longe por 6 s, a cada nível) antes do túnel."
	e.pay = 5500
	e.reputation = 15
	e.start_offset = 70.0
	e.goal_offset = -1.0
	e.start_heat = 3
	e.enemies = [
		{"kind": "police", "offset": 18.0, "lane": -5.25, "role": "police"},
		{"kind": "police", "offset": 18.0, "lane": 5.25, "role": "police"},
		{"kind": "police", "offset": 4.0, "lane": -1.75, "role": "police"},
	]
	e.radio = [
		{"event": "start", "who": "Rádio PX", "text": "Todas as viaturas: Ventania laranja no Aterro, sentido túnel!"},
		{"event": "backup", "who": "Rádio PX", "text": "Reforço chegando pelo Flamengo."},
		{"event": "heat_down", "who": "Rádio PX", "text": "Perdemos ele de vista na curva..."},
		{"event": "half", "who": "Dona Zezé", "text": "Já tô vendo o túnel. Não me traz rabo."},
		{"event": "win", "who": "Dona Zezé", "text": "Limpinho. Tu tá ficando famoso, menino."},
		{"event": "lose", "who": "Dona Zezé", "text": "Perdi a encomenda e a paciência."},
	]
	jobs.append(e)

	var f := MissionDef.new()
	f.id = "lapa_pega"
	f.title = "Pega com a Sônia Faísca"
	f.type = "pega"
	f.tier = 2
	f.requires = PackedStringArray(["lapa_comboio", "aterro_fuga"])
	f.district = "lapa"
	f.phone_text = "Aqui é a Sônia Faísca. O Tião chorou no bar a noite inteira por tua causa. Meu besouro envenenado contra o que tu tiver, pela Lapa, sem tiro. Quem perder entrega o documento."
	f.brief = "Corrida sem armas contra a Sônia pela Lapa. O besouro dela é leve e cola nas curvas. Vencer leva o carro dela e abre a faixa 3."
	f.pay = 4500
	f.reputation = 30
	f.start_offset = 40.0
	f.weapons_allowed = false
	f.rival_name = "Sônia"
	f.pink_slip = "besouro_turbo"
	f.enemies = [{"kind": "rival", "offset": 40.0, "lane": 1.75, "role": "rival", "model": "besouro", "colour": Color(0.35, 0.72, 0.20)}]
	f.radio = [
		{"event": "start", "who": "Sônia", "text": "Olha o tamanho do meu carro e o tamanho do teu ego."},
		{"event": "go", "who": "Sônia", "text": "Agora!"},
		{"event": "half", "who": "Sônia", "text": "Nas curvas da Lapa ninguém me pega."},
		{"event": "win", "who": "Sônia", "text": "Tá, tá. Cuida bem dele, que ele é bravo."},
		{"event": "lose", "who": "Sônia", "text": "Volta pro Aterro, que lá é reta."},
	]
	jobs.append(f)
	for j in jobs:
		var err := ResourceSaver.save(j, "res://data/missions/%s.tres" % j.id)
		print(j.id, " -> ", err)
	quit()
