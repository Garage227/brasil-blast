extends SceneTree
## Writes the ten-job story campaign into res://data/missions/*.tres (new jobs created,
## existing ones re-chaptered and given their scenes). Story text in PT-BR.
## Run: godot --headless -s res://tools/make_campaign.gd

const D := "res://data/missions/"


func _job(id: String) -> MissionDef:
	var path := D + id + ".tres"
	if ResourceLoader.exists(path):
		return load(path) as MissionDef
	var m := MissionDef.new()
	m.id = id
	return m


func _save(m: MissionDef) -> void:
	var err := ResourceSaver.save(m, D + m.id + ".tres")
	print("saved %s (%s) err=%d" % [m.id, m.title, err])


func _lines(arr: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a in arr:
		out.append({"who": a[0], "text": a[1]})
	return out


func _radio(arr: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a in arr:
		out.append({"event": a[0], "who": a[1], "text": a[2]})
	return out


func _enemies(arr: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a in arr:
		out.append({"kind": a[0], "offset": a[1], "lane": a[2], "role": a[3]})
	return out


func _init() -> void:
	# ------------------------------------------------ Cold open — a noite do Ventania
	var m := _job("prologo_chico")
	m.title = "A noite do Ventania"
	m.type = "ambush"
	m.tier = 3
	m.requires = PackedStringArray()
	m.district = "aterro"
	m.time_of_day = "night"
	m.chapter = ""
	m.pay = 0
	m.reputation = 0
	m.start_offset = 90.0
	m.weapons_allowed = true
	m.enemies = _enemies([
		["sedan", 40.0, 1.75, "chaser"], ["sedan", 25.0, -5.25, "chaser"], ["pickup", 10.0, 5.25, "chaser"],
		["sedan", 650.0, 5.25, "chaser"], ["pickup", 1150.0, -5.25, "chaser"], ["sedan", 1700.0, 1.75, "chaser"],
		["sedan", 1720.0, -1.75, "chaser"], ["pickup", 2350.0, 5.25, "chaser"], ["sedan", 2900.0, -5.25, "chaser"],
	])
	m.radio = _radio([
		["start", "Chico Ventania", "Bora, Ventania. Túnel ou nada."],
		["backup", "Rádio PX", "Mais carro do Major entrando no Aterro. Fecha esse fastback!"],
		["half", "Chico Ventania", "Metade do Aterro. Foguete neles, mina na traseira. Vem!"],
		["block", "Chico Ventania", "Viatura sem placa na boca do túnel... Isso não é polícia. Irmão, se tu ouvir isso..."],
		["lose", "Rádio PX", "Fastback contido. O carro vai pro ferro-velho. O motorista vai com a gente."],
	])
	_save(m)

	# ------------------------------------------------ Capítulo 1 — O Ventania
	m = _job("prologo_entrega")
	m.weather = "clear"          # story weather (2026-12-05)
	m.title = "A primeira entrega"
	m.type = "timed"
	m.tier = 1
	m.requires = PackedStringArray()
	m.district = "porto"
	m.time_of_day = "noon"
	m.chapter = "Capítulo 1 — O Ventania"
	m.phone_text = "Seu Dito: \"Caixote de peças pro Ademar, no Caju. Ele fecha o bar às cinco e não abre pra ninguém. Pela Avenida Brasil, e vê se não amassa o carro do teu irmão.\""
	m.brief = "Leve o caixote de peças pela Avenida Brasil até o bar do Ademar, no Caju, antes do tempo acabar. Trânsito pesado de caminhão e ônibus. Cada segundo de folga paga um extra."
	m.pay = 1500
	m.reputation = 5
	m.time_limit = 180.0
	m.weapons_allowed = true
	m.enemies = _enemies([])
	m.intro_scene = _lines([
		["Seu Dito", "Motor de seis cilindros, câmbio de quatro e uma metralhadora no capô que o Chico nunca me explicou. Cuidado com ela."],
		["Seu Dito", "Hoje é só entrega. Avenida Brasil até o Caju. Ônibus, caminhão, Kombi, todo mundo com pressa. Tu também."],
		["Seu Dito", "Segura o carro nas curvas, que ele é pesado. Pisa fundo saindo delas e a traseira vem junto. Isso é feature, não defeito."],
	])
	m.outro_scene = _lines([
		["Ademar", "Então tu é o irmão do Chico. Tem a mesma cara de quem dirige rápido demais."],
		["Ademar", "O Chico me fazia uns serviços. Peruas de contrabando, gente que não paga imposto nem respeito. Ele parava elas no Aterro."],
		["Ademar", "Tô com um trampo desses agora. Paga bem, e o que sobrar no asfalto é teu pra levar pro Seu Dito."],
	])
	m.radio = _radio([
		["start", "Seu Dito", "Vai, vai! O Ademar fecha às cinco em ponto."],
		["half", "Seu Dito", "Metade do caminho. Não larga o pé agora."],
		["hurry", "Seu Dito", "Tá em cima da hora, garoto! Corta esse trânsito!"],
		["win", "Ademar", "Chegou. Na marca. Gostei."],
		["lose", "Seu Dito", "Fechou a porta na tua cara, né? Amanhã tem mais."],
	])
	_save(m)

	m = _job("aterro_intercept")
	m.weather = "clear"          # story weather (2026-12-05)
	m.chapter = "Capítulo 1 — O Ventania"
	m.requires = PackedStringArray(["prologo_entrega"])
	m.brief = "Alcance a perua e o furgão blindado no Aterro e destrua os dois antes do túnel. Duas escoltas armadas: sedãs vermelhos que encostam do teu lado pra o passageiro atirar. Mira com o mouse, dispara com o botão esquerdo; o losango amarelo mostra onde mirar num carro em movimento."
	m.intro_scene = _lines([
		["Ademar", "Uma perua e um furgão blindado saem do porto agora, rumo ao túnel. Uísque, cigarro, vitrola. Coisa que não paga imposto."],
		["Ademar", "A escolta anda em sedã vermelho, com um atirador no banco do carona. Eles gostam de encostar do lado. Não deixa."],
		["Seu Dito", "A metralhadora do capô vira só um pouquinho. Mira um pouco à frente de quem corre: a bala demora a chegar."],
		["Seu Dito", "E quando um carro desses virar sucata, passa por cima da caixa amarela. Peça boa vem da rua, não da loja."],
	])
	m.outro_scene = _lines([
		["Seu Dito", "Olha o carimbo nesses caixotes, garoto. \"Delegacia do Porto\". Mercadoria apreendida que nunca chegou no depósito."],
		["Ademar", "Coisa do Major. Ele prende a muamba de manhã e revende de noite. O Chico sabia disso."],
		["Ademar", "Se tu quer saber do teu irmão, começa pelo Tião Cromado. Ele correu com o Chico na última noite."],
	])
	_save(m)

	m = _job("aterro_pega")
	m.chapter = "Capítulo 1 — O Ventania"
	m.requires = PackedStringArray(["aterro_intercept"])
	m.intro_scene = _lines([
		["Tião Cromado", "Então o irmão do Chico quer conversa? Aqui conversa se faz no asfalto, laranjinha."],
		["Tião Cromado", "Do Monumento até o túnel, sem tiro. Se tu ganhar, leva o Cometa e o que eu sei. Se perder, o Ventania é meu."],
		["Seu Dito", "Pega não é guerra: arma travada. É curva, freio e coragem. E o Cometa dele tem mais motor que o teu."],
	])
	m.outro_scene = _lines([
		["Tião Cromado", "Tá bom, tá bom. O carro é teu. Mas escuta: o Chico não fugiu."],
		["Tião Cromado", "Naquela noite ele correu com um carro preto do Major. Ganhou. E aí uma viatura sem placa fechou ele na saída do túnel."],
		["Tião Cromado", "Quem sabe o resto é a Dona Zezé, lá em Santa Teresa. O Chico carregava umas coisas pra ela."],
	])
	_save(m)

	# ------------------------------------------------ Capítulo 2 — Santa Teresa e Lapa
	m = _job("lapa_getaway")
	m.weather = "rain"          # story weather (2026-12-05)
	m.tier = 2
	m.chapter = "Capítulo 2 — Lapa e Santa Teresa"
	m.requires = PackedStringArray()
	m.pay = 4500
	m.reputation = 12
	m.start_heat = 1
	m.brief = "Atravesse a Lapa com o pacote e entre no galpão depois dos Arcos sem polícia atrás. A polícia começa só na cola: fique longe deles por alguns segundos para baixar o calor. Derrubar viatura sobe o calor, e com calor alto eles atiram e montam barreira. Minas (botão direito) resolvem quem cola na traseira."
	m.intro_scene = _lines([
		["Dona Zezé", "O irmão do Chico. Ele falava de ti. Dizia que tu dirigia melhor que ele, só não tinha coragem."],
		["Dona Zezé", "Antes de eu te contar qualquer coisa, tu vai me provar que é de confiança. Tem um pacote no teu banco de trás."],
		["Dona Zezé", "A polícia já sabe dele. Atravessa a Lapa e me entrega no galpão depois dos Arcos. Mas não me traz polícia na porta."],
		["Rádio PX", "Atenção, unidades da Lapa: fastback laranja, placa encoberta, suspeito de transporte ilícito."],
	])
	m.outro_scene = _lines([
		["Dona Zezé", "Bom. O pacote era jornal velho. O teste era tu."],
		["Dona Zezé", "Agora a verdade: o Chico levava pra mim um caderno. A contabilidade do Major, tudo que ele rouba do porto, com nome e data."],
		["Dona Zezé", "Desde que o Chico sumiu, os homens do Major rodam Santa Teresa atrás de mim. Amanhã eu desço o morro. E tu vai junto."],
	])
	_save(m)

	m = _job("santa_escolta")
	m.weather = "overcast"          # story weather (2026-12-05)
	m.title = "Escolta no bondinho"
	m.type = "escort"
	m.tier = 2
	m.requires = PackedStringArray(["lapa_getaway"])
	m.district = "santa_teresa"
	m.time_of_day = "dusk"
	m.chapter = "Capítulo 2 — Lapa e Santa Teresa"
	m.phone_text = "Dona Zezé: \"Eu desço Santa Teresa no meu Galaxie branco às seis. Os homens do Major vão estar na ladeira. Tu anda do meu lado e eu chego viva lá embaixo. Seis mil.\""
	m.brief = "Proteja o Galaxie branco da Dona Zezé (marca verde) descendo Santa Teresa. Os matadores do Major vêm atrás dela, não de você: intercepte, encoste, derrube. Se ela morrer, acabou. Quanto mais inteira ela chegar, maior o bônus."
	m.pay = 6000
	m.reputation = 14
	m.weapons_allowed = true
	m.start_offset = 40.0
	m.ally = {"kind": "sedan", "model": "sedan", "name": "o Galaxie da Dona Zezé", "colour": Color(0.92, 0.90, 0.84), "offset": 65.0, "lane": 1.75, "kmh": 78.0}
	m.enemies = _enemies([
		["sedan", 260.0, -1.75, "hunter"],
		["sedan", 520.0, 5.25, "hunter"],
		["pickup", 900.0, -5.25, "hunter"],
		["sedan", 1300.0, 1.75, "hunter"],
	])
	m.intro_scene = _lines([
		["Dona Zezé", "Eu dirijo devagar, que o Galaxie é velho e eu também. Tu fica perto e atira em quem chegar perto de mim."],
		["Ademar", "Os sedãs vermelhos encostam do lado dela pra o carona atirar. A caçamba preta tenta entrar na frente e frear. Já conhece o jogo."],
		["Seu Dito", "Ladeira, paralelepípedo e bonde. A traseira vai querer sair. Deixa ela sair um pouco e segura no volante."],
	])
	m.outro_scene = _lines([
		["Dona Zezé", "Viva. E com a maquiagem no lugar. O Chico tinha razão sobre ti."],
		["Dona Zezé", "O caderno não estava com ele quando o pegaram. Ele escondeu antes. A última pessoa que viu o Chico solto foi a Sônia Faísca."],
		["Dona Zezé", "Ela só fala com quem ganha dela. Boa sorte, menino."],
	])
	m.radio = _radio([
		["start", "Dona Zezé", "Tô saindo. Fica do meu lado, ouviu?"],
		["half", "Dona Zezé", "Metade da ladeira. Meu coração não aguenta isso."],
		["ally_hurt", "Dona Zezé", "Tão me acertando! Cadê tu?"],
		["ambush", "Ademar", "Carro parado na ladeira, farol apagado. É emboscada!"],
		["win", "Dona Zezé", "Cheguei! Inteira. Quase."],
		["lose", "Rádio PX", "Galaxie branco abatido na ladeira. Ninguém viu nada."],
	])
	_save(m)

	m = _job("lapa_pega")
	m.tier = 2
	m.chapter = "Capítulo 2 — Lapa e Santa Teresa"
	m.requires = PackedStringArray(["santa_escolta"])
	m.intro_scene = _lines([
		["Sônia Faísca", "O irmão do Chico. Ele me devia uma revanche. Tu paga por ele."],
		["Sônia Faísca", "Pela Lapa, sem tiro. Meu besouro é leve e cola no chão nas curvas. Nas retas tu me passa. Se conseguir chegar nelas."],
	])
	m.outro_scene = _lines([
		["Sônia Faísca", "Bem pilotado. O besouro é teu, cuida dele."],
		["Sônia Faísca", "O Chico tá vivo. Eu vi quando tiraram ele da viatura no cais. Ele tá preso num galpão do Porto, onde o Major guarda os blindados."],
		["Sônia Faísca", "E o caderno ele deixou comigo. Tá aqui. Agora o Major vai atrás de nós dois."],
	])
	_save(m)

	# ------------------------------------------------ Capítulo 3 — O Porto
	m = _job("aterro_noturno")
	m.title = "O cofre sobre rodas"
	m.tier = 3
	m.chapter = "Capítulo 3 — O Porto"
	m.requires = PackedStringArray()
	m.pay = 8000
	m.reputation = 16
	m.enemies = _enemies([
		["wagon", 200.0, -1.75, "target"],
		["van", 240.0, 1.75, "target"],
		["wagon", 280.0, -1.75, "target"],
		["sedan", 170.0, 5.25, "escort"],
		["pickup", 260.0, -5.25, "escort"],
		["blindado", 330.0, 1.75, "escort"],
	])
	m.phone_text = "Ademar: \"O Major tira o dinheiro do porto toda madrugada em peruas, pela Avenida Brasil, com o blindado dele na frente. Sem dinheiro ele não paga os homens. Oito mil se nada chegar no túnel.\""
	m.brief = "Destrua as duas peruas e o furgão blindado antes do túnel. O Blindado do Major abre fogo de canhão quando você emparelha: ataque por trás ou pela frente, nunca de lado. Os destroços dele carregam peças de blindagem e, com sorte, o próprio canhão."
	m.intro_scene = _lines([
		["Sônia Faísca", "Pelo caderno, o dinheiro do Major sai do porto de madrugada. Se o cofre sumir, os homens dele somem junto."],
		["Ademar", "Tem um blindado com canhão lateral na frente do comboio. Não fica do lado dele. Nunca."],
		["Seu Dito", "Coloquei suporte pro canhão e pros foguetes no teu carro, se tu tiver. Cada um pesa: carro pesado é carro lento."],
	])
	m.outro_scene = _lines([
		["Rádio PX", "...repito, comboio perdido. O Major quer o preso do galpão sete transferido pra Copacabana. Agora."],
		["Sônia Faísca", "O preso é o Chico. Vão levar ele pra casa do Major, na Atlântica."],
		["Ademar", "Quem dirige pro Major em Copacabana é o Marcão Turbo. E o Marcão nunca recusou um pega."],
	])
	_save(m)

	m = _job("aterro_pega_marcao")
	m.tier = 3
	m.chapter = "Capítulo 3 — O Porto"
	m.requires = PackedStringArray(["aterro_noturno"])
	m.intro_scene = _lines([
		["Marcão Turbo", "O Tião e a Sônia já eram, né? Que bonitinho. O Furacão V8 é outra conversa."],
		["Marcão Turbo", "Avenida Atlântica de ponta a ponta, sem tiro. Se tu ganhar, eu te conto onde o Major guarda o teu irmãozinho."],
		["Seu Dito", "Retas longas, motor grande. Ele vai sumir na tua frente. Ganha dele nas curvas e na saída delas."],
	])
	m.outro_scene = _lines([
		["Marcão Turbo", "Tá, tá. Palavra é palavra. O Chico tá na garagem do prédio do Major, no Posto Seis."],
		["Marcão Turbo", "Mas presta atenção: o Major mandou a cidade inteira atrás de ti. Viatura, rádio-patrulha, barreira. Tudo."],
	])
	_save(m)

	# ------------------------------------------------ Capítulo 4 — O Major
	m = _job("aterro_ultima_fuga")
	m.weather = "storm"          # story weather (2026-12-05)
	m.title = "Resgate no Posto Seis"
	m.tier = 4
	m.chapter = "Capítulo 4 — O Major"
	m.requires = PackedStringArray()
	m.pay = 12000
	m.reputation = 20
	m.phone_text = "Sônia Faísca: \"Eu abro a garagem do Posto Seis, tu pega o Chico e o caderno e some pela Atlântica até o túnel. A cidade inteira vai estar atrás de vocês.\""
	m.brief = "Com o Chico e o caderno no carro, atravesse Copacabana até o túnel sem polícia atrás. Rádio-patrulha armada e barreiras com espinhos. Fumaça e óleo são teus amigos."
	m.intro_scene = _lines([
		["Chico Ventania", "Tu demorou, irmão. E pegou meu carro sem pedir."],
		["Chico Ventania", "Pisa. Eles vão fechar a Atlântica inteira. Eu seguro o caderno, tu segura o volante."],
		["Rádio PX", "Todas as unidades: fuga do Posto Seis, fastback, dois ocupantes. Autorizado o uso de força."],
	])
	m.outro_scene = _lines([
		["Chico Ventania", "Limpo. Nunca vi ninguém dirigir assim. Nem eu."],
		["Dona Zezé", "A gráfica do jornal fica em Niterói. Se o caderno atravessar a ponte, amanhã cedo o nome do Major sai na primeira página."],
		["Rádio PX", "Gavião Um decolando do Santos Dumont. Alvo: fastback laranja, dois ocupantes."],
	])
	m.radio = _radio([
		["start", "Chico Ventania", "Vai, vai, vai!"],
		["backup", "Rádio PX", "Mais duas unidades a caminho da Atlântica!"],
		["heat_down", "Chico Ventania", "Despistamos esses. Continua."],
		["half", "Chico Ventania", "Metade de Copacabana. O túnel tá logo ali."],
		["win", "Chico Ventania", "Túnel! Tá todo mundo pra trás!"],
		["lose", "Rádio PX", "Fastback contido. Os dois ocupantes detidos."],
	])
	_save(m)

	m = _job("ponte_gaviao")
	m.title = "O Gavião do Major"
	m.type = "helicoptero"
	m.tier = 4
	m.district = "ponte"
	m.time_of_day = "dusk"
	m.weather = "overcast"
	m.chapter = "Capítulo 4 — O Major"
	m.requires = PackedStringArray(["aterro_ultima_fuga"])
	m.pay = 14000
	m.reputation = 22
	m.start_offset = 40.0
	m.phone_text = "Dona Zezé: \"A gráfica do jornal roda às cinco da manhã, em Niterói. O caderno tem que atravessar a ponte. E o Major mandou o helicóptero dele.\""
	m.brief = "Leve o caderno pela ponte até Niterói e derrube o helicóptero do Major antes do fim da pista. Ele para na tua frente pra atirar: é a hora de responder com a metralhadora e os foguetes. Quando ele subir, sai da linha de tiro."
	m.intro_scene = _lines([
		["Chico Ventania", "Escuta isso. Pá, pá, pá, pá. É o Gavião dele. Um helicóptero do tempo da guerra, com metralhadora na porta."],
		["Juca", "E eu vou fazer o quê, jogar pedra?"],
		["Chico Ventania", "Ele precisa parar no ar pra mirar. Quando ele parar na tua frente, tu levanta o cano e esvazia. E se ele subir longe e mergulhar, sai da pista: é foguete."],
		["Dona Zezé", "Na ponte não tem prédio, nem túnel, nem esconderijo. Só vocês e ele."],
	])
	m.outro_scene = _lines([
		["Narrador", "O Gavião do Major caiu no meio da ponte e queimou até o fim da tarde. A gráfica rodou o caderno inteiro."],
		["Rádio PX", "Aqui é o Major, em canal aberto. Ventania: Aterro, pôr do sol. Só nós dois. Sem regra."],
		["Chico Ventania", "Ele perdeu o helicóptero e o jornal. Só sobrou o carro preto e o orgulho."],
	])
	m.enemies = _enemies([
		["sedan", 520.0, 5.25, "escort"], ["pickup", 1400.0, -5.25, "escort"],
	])
	m.radio = _radio([
		["start", "Chico Ventania", "Lá vem ele, por trás! Segura a pista."],
		["heli_hover", "Chico Ventania", "Parou na frente! Agora, agora!"],
		["heli_rockets", "Chico Ventania", "Subiu longe... vai mergulhar! Muda de faixa!"],
		["heli_phase2", "Rádio PX", "Gavião Um, autorizado o uso de foguetes."],
		["heli_phase3", "Chico Ventania", "Tá soltando fumaça! Mais um pouco!"],
		["heli_down", "Chico Ventania", "CAIU! O Gavião caiu!"],
		["half", "Dona Zezé", "Vão central. Niterói já aparece."],
		["win", "Chico Ventania", "A ponte é nossa, irmão."],
		["lose", "Rádio PX", "Gavião Um acompanhando o fastback até Niterói. Unidades em terra, aguardem."],
	])
	_save(m)

	m = _job("final_coronel")
	m.weather = "rain"           # story weather (2026-12-05)
	m.tier = 4
	m.chapter = "Capítulo 4 — O Major"
	m.requires = PackedStringArray(["ponte_gaviao"])
	m.intro_scene = _lines([
		["O Major", "Tu me custou o comboio, o caderno e o preso. Agora vai me custar o resto da tua vida curta."],
		["O Major", "Aterro, do Monumento ao túnel. Com arma. Quem chegar inteiro fica com a cidade."],
		["Chico Ventania", "O carro preto dele é blindado e tem óleo na traseira. Não cola atrás dele. Ataca do lado e pela frente."],
		["Seu Dito", "Eu te dei tudo que essa oficina tem, garoto. Agora é contigo."],
	])
	m.outro_scene = _lines([
		["Narrador", "O fastback preto do Major queimou na entrada do túnel. O jornal da manhã trouxe o caderno inteiro, nome por nome."],
		["Chico Ventania", "A oficina é tua agora, irmão. Eu volto a correr. Tu ficou bom demais nisso."],
		["Seu Dito", "E o telefone não para de tocar. Vai atender ou não vai?"],
	])
	_save(m)

	# ------------------------------------------------ Landmark jobs: optional calls, one set piece each
	m = _job("porto_maua")
	m.title = "O navio da Praça Mauá"
	m.type = "intercept"
	m.tier = 1
	m.landmark = "maua"
	m.district = "porto"
	m.time_of_day = "noon"
	m.requires = PackedStringArray(["prologo_entrega"])
	m.chapter = ""
	m.pay = 2600
	m.reputation = 6
	m.start_offset = 40.0
	m.phone_text = "Ademar: \"O transatlântico da Praça Mauá descarregou uísque que não passou na alfândega. Duas peruas saem do cais agora, Avenida Brasil acima. Não deixa chegar no galpão.\""
	m.brief = "Alcance as duas peruas que saem do cais da Praça Mauá e destrua as duas antes do galpão, na Avenida Brasil. Um sedã vermelho escolta. O prédio branco do jornal fica pra trás logo na largada."
	m.enemies = _enemies([
		["wagon", 190.0, -1.75, "target"], ["wagon", 230.0, 1.75, "target"], ["sedan", 210.0, 5.25, "escort"],
	])
	m.radio = _radio([
		["start", "Ademar", "Saíram do cais. Passa pelo prédio do jornal e cola nelas."],
		["target_down", "Ademar", "Uma já era. A outra tá subindo a avenida!"],
		["half", "Ademar", "Metade da Avenida Brasil. Aperta."],
		["win", "Ademar", "Nenhum uísque chegou. O pessoal do cais vai brindar com água."],
		["lose", "Ademar", "Chegou no galpão. Amanhã esse uísque tá na mesa do Major."],
	])
	_save(m)

	m = _job("lapa_arcos")
	m.title = "Samba debaixo dos Arcos"
	m.type = "escort"
	m.tier = 1
	m.landmark = "arcos"
	m.district = "lapa"
	m.time_of_day = "night"
	m.requires = PackedStringArray(["prologo_entrega"])
	m.chapter = ""
	m.pay = 2400
	m.reputation = 6
	m.start_offset = 40.0
	m.phone_text = "Ademar: \"A Kombi da escola de samba leva a fantasia do mestre-sala pro ensaio, passando debaixo dos Arcos. Tem gente que não quer esse desfile na rua. Tu vai do lado dela.\""
	m.brief = "Proteja a Kombi da escola de samba (marca verde) pela Lapa à noite, debaixo dos Arcos, enquanto o bonde passa lá em cima. Dois sedãs vêm atrás dela. Se a Kombi cair, acabou."
	m.weapons_allowed = true
	m.ally = {"kind": "van", "model": "van", "name": "a Kombi da escola de samba", "colour": Color(0.95, 0.92, 0.85), "offset": 60.0, "lane": 1.75, "kmh": 70.0}
	m.enemies = _enemies([
		["sedan", 300.0, -1.75, "hunter"], ["sedan", 900.0, 5.25, "hunter"], ["sedan", 1600.0, -5.25, "hunter"],
	])
	m.radio = _radio([
		["start", "Ademar", "A Kombi saiu. Fica perto, que esse povo não respeita nem fantasia."],
		["half", "Ademar", "Olha o bonde lá em cima dos Arcos. Metade do caminho."],
		["ally_hurt", "Ademar", "Tão furando a Kombi! Tira eles de lá!"],
		["win", "Ademar", "Chegou! O mestre-sala vai brilhar."],
		["lose", "Rádio PX", "Kombi atingida na Lapa. Fantasias espalhadas pela rua."],
	])
	_save(m)

	m = _job("santa_corcovado")
	m.title = "Subida do Corcovado"
	m.type = "timed"
	m.tier = 2
	m.landmark = "corcovado"
	m.district = "santa_teresa"
	m.time_of_day = "dusk"
	m.requires = PackedStringArray(["lapa_getaway"])
	m.chapter = ""
	m.pay = 3800
	m.reputation = 10
	m.start_offset = 40.0
	m.time_limit = 150.0
	m.weapons_allowed = true
	m.enemies = _enemies([])
	m.phone_text = "Dona Zezé: \"Um fotógrafo do jornal precisa dos filmes dele lá em cima, no mirante, antes do sol ir embora. Santa Teresa acima, debaixo do trem do Corcovado. Sem perder um minuto.\""
	m.brief = "Leve os filmes do fotógrafo Santa Teresa acima até o mirante antes do pôr do sol. Ladeira, paralelepípedo e curvas cegas; o trem do Corcovado cruza a estrada numa ponte de ferro. Cada segundo de folga paga um extra."
	m.radio = _radio([
		["start", "Dona Zezé", "Vai, menino! O sol não espera ninguém."],
		["half", "Dona Zezé", "Passou o trem? Então é metade. O Cristo tá te olhando."],
		["hurry", "Dona Zezé", "O céu já tá ficando roxo! Pisa!"],
		["win", "Dona Zezé", "Chegou com sol! O fotógrafo quase chorou."],
		["lose", "Dona Zezé", "Escureceu. Vai sair tudo foto da lua."],
	])
	_save(m)

	m = _job("aterro_bondinho")
	m.title = "Debaixo do bondinho"
	m.type = "intercept"
	m.tier = 3
	m.landmark = "bondinho"
	m.district = "aterro"
	m.time_of_day = "dusk"
	m.requires = PackedStringArray()
	m.chapter = ""
	m.pay = 6500
	m.reputation = 12
	m.start_offset = 40.0
	m.phone_text = "Sônia Faísca: \"Os homens do Major tiraram um cofre do hotel da Urca. Uma perua e um furgão blindado pelo Aterro, passando debaixo do bondinho. Se chegarem no túnel, o dinheiro some.\""
	m.brief = "Destrua a perua e o furgão blindado antes do túnel. O bondinho cruza o Aterro lá no alto, do prédio da estação até o morro. Escolta de sedãs e uma caçamba com atirador."
	m.enemies = _enemies([
		["wagon", 200.0, -1.75, "target"], ["van", 240.0, 1.75, "target"],
		["sedan", 170.0, 5.25, "escort"], ["pickup", 260.0, -5.25, "escort"],
	])
	m.radio = _radio([
		["start", "Sônia Faísca", "Tão na tua frente. Olha pra cima depois: o bondinho é a melhor vista da cidade."],
		["target_down", "Sônia Faísca", "Uma a menos! Continua."],
		["half", "Sônia Faísca", "Metade do Aterro. O túnel tá chegando."],
		["win", "Sônia Faísca", "Nada passou. Esse cofre agora é sucata e fumaça."],
		["lose", "Sônia Faísca", "Passou no túnel. Lá se foi o dinheiro."],
	])
	_save(m)

	m = _job("porto_maracana")
	m.title = "Noite de clássico"
	m.type = "getaway"
	m.tier = 3
	m.landmark = "maracana"
	m.district = "porto"
	m.time_of_day = "night"
	m.requires = PackedStringArray()
	m.chapter = ""
	m.pay = 7000
	m.reputation = 14
	m.start_offset = 70.0
	m.start_heat = 2
	m.phone_text = "Ademar: \"Final de campeonato hoje, estádio lotado. Tem um envelope da bilheteria que o Major quer de volta. Tu leva pelo lado do estádio enquanto a polícia tá olhando o jogo. Ou devia estar.\""
	m.brief = "Atravesse a avenida ao lado do estádio lotado, com o envelope, até o galpão sem polícia atrás. A rádio-patrulha já sabe de você. Os refletores e a torcida ficam do lado esquerdo."
	m.enemies = _enemies([
		["police", 18.0, -5.25, "police"], ["police", 18.0, 5.25, "police"],
	])
	m.radio = _radio([
		["start", "Ademar", "A torcida tá cantando. Ninguém vai ouvir teu motor. Vai!"],
		["backup", "Rádio PX", "Viaturas do estádio, fastback suspeito na avenida!"],
		["heat_down", "Ademar", "Sumiu do rádio. Segue."],
		["half", "Ademar", "Gol! Ouviu? É o estádio. Metade do caminho."],
		["win", "Ademar", "Galpão fechado. Envelope seguro. E o jogo acabou empatado."],
		["lose", "Rádio PX", "Fastback contido perto do estádio."],
	])
	_save(m)

	m = _job("ponte_comboio")
	m.title = "Comboio na ponte"
	m.type = "intercept"
	m.tier = 4
	m.landmark = ""
	m.district = "ponte"
	m.time_of_day = "noon"
	m.requires = PackedStringArray()
	m.chapter = ""
	m.pay = 11000
	m.reputation = 18
	m.start_offset = 40.0
	m.phone_text = "Sônia Faísca: \"O Major manda o arsenal dele pra Niterói pela ponte nova. Dois blindados e uma perua, escolta pesada. Lá em cima não tem saída nem pra eles nem pra ti.\""
	m.brief = "Destrua os dois furgões blindados e a perua antes do pedágio de Niterói. A ponte sobe sessenta metros acima da baía, sem acostamento e com vento. O blindado do Major abre fogo de canhão quando você emparelha."
	m.enemies = _enemies([
		["van", 220.0, -1.75, "target"], ["wagon", 260.0, 1.75, "target"], ["van", 300.0, -5.25, "target"],
		["sedan", 190.0, 5.25, "escort"], ["blindado", 340.0, 1.75, "escort"], ["pickup", 280.0, 5.25, "escort"],
	])
	m.radio = _radio([
		["start", "Sônia Faísca", "Passaram o pedágio. Na ponte não tem pra onde correr."],
		["target_down", "Sônia Faísca", "Um a menos! Cuidado com o canhão."],
		["half", "Sônia Faísca", "Tá no vão central. Lá embaixo é só água."],
		["win", "Sônia Faísca", "Nenhum chegou em Niterói. O arsenal dele tá no fundo da baía."],
		["lose", "Sônia Faísca", "Chegaram em Niterói. O Major agora tem arma pra uma guerra."],
	])
	_save(m)

	m = _job("copa_reveillon")
	m.title = "Réveillon no Posto Seis"
	m.type = "getaway"
	m.tier = 4
	m.landmark = "reveillon"
	m.district = "copacabana"
	m.time_of_day = "night"
	m.requires = PackedStringArray(["aterro_ultima_fuga"])
	m.chapter = ""
	m.pay = 13000
	m.reputation = 20
	m.start_offset = 70.0
	m.start_heat = 2
	m.phone_text = "Chico Ventania: \"Virada do ano, irmão. Meio milhão de gente de branco na praia e a polícia inteira na Atlântica. A última remessa do Major tá no teu banco de trás. Atravessa Copacabana até o túnel enquanto os fogos sobem.\""
	m.brief = "Na noite de Réveillon, atravesse a Avenida Atlântica com a última carga do Major até o túnel, sem polícia atrás. A praia está lotada de gente de branco, fogos sobem das balsas no mar. Rádio-patrulha armada e barreiras."
	m.enemies = _enemies([
		["police", 18.0, -5.25, "police"], ["police", 18.0, 5.25, "police"],
	])
	m.radio = _radio([
		["start", "Chico Ventania", "Feliz ano novo, irmão. Agora pisa!"],
		["backup", "Rádio PX", "Todas as unidades da Atlântica, fastback laranja no meio da festa!"],
		["heat_down", "Chico Ventania", "Perderam a gente no meio dos fogos. Segue."],
		["half", "Chico Ventania", "Olha o céu! Metade da praia."],
		["win", "Chico Ventania", "Túnel! Ano novo, vida nova."],
		["lose", "Rádio PX", "Fastback contido na Atlântica. Bom ano pra nós."],
	])
	_save(m)

	# Side jobs keep working outside the story.
	for id in ["lapa_comboio", "aterro_fuga", "lapa_cerco", "lapa_blindados"]:
		var x := _job(id)
		x.requires = PackedStringArray()
		x.chapter = ""
		_save(x)
	quit()
