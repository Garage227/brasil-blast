# Brasil Blast: mapa do roteiro

Gerado por tools/story_check.tscn. Um beat por linha: gatilho, tipo, condições, primeira fala.

| gatilho | beat | tipo | se | arquivo | começa com |
|---|---|---|---|---|---|
| chapter:1 | cap1_cartao | scene |  | arco/01_amostras_do_arco.story:9 | Juca: Meu nome é Juca. Na rua ninguém sabe. Pra rua eu sou o irmão do Chico. |
| chapter:2 | cap2_cartao | scene |  | arco/01_amostras_do_arco.story:18 | Juca: O Tião falou demais. O rastro do Chico sobe a ladeira de Santa Teresa. |
| chapter:3 | cap3_cartao | scene |  | arco/01_amostras_do_arco.story:26 | Sônia Faísca: O caderno diz que o dinheiro do Major sai do porto de madrugada. |
| chapter:3 | dj_nome_no_ar | dj |  | arco/01_amostras_do_arco.story:79 | Zé Agulha: Suingue noventa e quatro e um, a rádio que não dorme. Recado pro scann |
| chapter:4 | cap4_cartao | scene |  | arco/01_amostras_do_arco.story:35 | Rádio PX: Todas as unidades. O fastback laranja não sai de Copacabana esta noite |
| debt_missed:1 | conta_atrasada_1 | phone |  | campanha/00_abertura.story:24 | Seu Dito: Juca, a parcela venceu e eu não vi a cor do dinheiro. Juros de dez por |
| debt_missed:2 | conta_atrasada_2 | phone |  | campanha/00_abertura.story:31 | Seu Dito: Outra parcela, garoto? O teu irmão pelo menos pagava atrasado. Mais ju |
| debt_missed:3 | conta_atrasada_3 | phone |  | campanha/00_abertura.story:38 | Seu Dito: Eu não tomo carro de ninguém, Juca. Mas não respondo pelo Tonhão. Paga |
| debt_paid | conta_zerada | phone |  | campanha/00_abertura.story:44 | Seu Dito: Conta zerada. Quem diria, o caçula do Ventania honra o nome. |
| hub | bigode_engano | phone | tier>=2 !done:aterro_noturno | arco/01_amostras_do_arco.story:100 | Bigode: Chico! Até que enfim, rapaz. Achei que os homens tinham te sumido. |
| hub | paranoia_oficina | scene | done:aterro_ultima_fuga !done:ponte_gaviao | arco/01_amostras_do_arco.story:132 | Narrador: O telefone da oficina faz um clique antes de dar linha. Faz isso desde |
| job_accept:aterro_intercept | aterro_intercept_intro | scene |  | campanha/01_capitulo_1.story:54 | Ademar do Caju: Uma perua e um furgão blindado saem do porto agora, rumo ao túnel. Uís |
| job_accept:aterro_noturno | aterro_noturno_intro | scene |  | campanha/03_capitulo_3.story:7 | Sônia Faísca: Pelo caderno, o dinheiro do Major sai do porto de madrugada. Se o co |
| job_accept:aterro_pega | rival_tiao | scene |  | arco/01_amostras_do_arco.story:45 | Juca: E aí tem o Tião. |
| job_accept:aterro_pega | aterro_pega_intro | scene |  | campanha/01_capitulo_1.story:102 | Tião Cromado: Então o irmão do Chico quer conversa? Aqui conversa se faz no asfalto, |
| job_accept:aterro_pega_marcao | rival_marcao | scene |  | arco/01_amostras_do_arco.story:67 |  |
| job_accept:aterro_pega_marcao | aterro_pega_marcao_intro | scene |  | campanha/03_capitulo_3.story:48 | Marcão Turbo: O Tião e a Sônia já eram, né? Que bonitinho. O Furacão V8 é outra conv |
| job_accept:aterro_ultima_fuga | aterro_ultima_fuga_intro | scene |  | campanha/04_capitulo_4.story:7 | Chico Ventania: Tu demorou, irmão. E pegou meu carro sem pedir. |
| job_accept:final_coronel | final_coronel_intro | scene |  | campanha/04_capitulo_4.story:132 | O Major: Tu me custou o comboio, o caderno e o preso. Agora vai me custar o res |
| job_accept:final_coronel | final_suburbio | scene |  | arco/01_amostras_do_arco.story:171 | Narrador: De Madureira veio o caminhão de som do Trovão Black, e atrás dele a of |
| job_accept:lapa_getaway | lapa_getaway_intro | scene |  | campanha/02_capitulo_2.story:7 | Dona Zezé: O irmão do Chico. Ele falava de ti. Dizia que tu dirigia melhor que el |
| job_accept:lapa_pega | rival_sonia_baile | scene |  | arco/01_amostras_do_arco.story:54 | Narrador: Sábado, baile do Trovão Black. A paredão de caixas faz tremer o asfalt |
| job_accept:lapa_pega | lapa_pega_intro | scene |  | campanha/02_capitulo_2.story:114 | Sônia Faísca: O irmão do Chico. Ele me devia uma revanche. Tu paga por ele. |
| job_accept:ponte_gaviao | ponte_gaviao_intro | scene |  | campanha/04_capitulo_4.story:60 | Chico Ventania: Escuta isso. Pá, pá, pá, pá. É o Gavião dele. Um helicóptero do tempo  |
| job_accept:prologo_entrega | prologo_entrega_intro | scene |  | campanha/01_capitulo_1.story:7 | Seu Dito: Motor de seis cilindros, câmbio de quatro e uma metralhadora no capô q |
| job_accept:santa_escolta | santa_escolta_intro | scene |  | campanha/02_capitulo_2.story:61 | Dona Zezé: Eu dirijo devagar, que o Galaxie é velho e eu também. Tu fica perto e  |
| job_event:aterro_bondinho:half | aterro_bondinho_r_half | radio |  | campanha/05_extras.story:115 | Sônia Faísca: Metade do Aterro. O túnel tá chegando. |
| job_event:aterro_bondinho:lose | aterro_bondinho_r_lose | radio |  | campanha/05_extras.story:127 | Sônia Faísca: Passou no túnel. Lá se foi o dinheiro. |
| job_event:aterro_bondinho:target_down | aterro_bondinho_r_target_down | radio |  | campanha/05_extras.story:109 | Sônia Faísca: Uma a menos! Continua. |
| job_event:aterro_bondinho:win | aterro_bondinho_r_win | radio |  | campanha/05_extras.story:121 | Sônia Faísca: Nada passou. Esse cofre agora é sucata e fumaça. |
| job_event:aterro_fuga:backup | aterro_fuga_r_backup | radio |  | campanha/05_extras.story:281 | Rádio PX: Reforço chegando pelo Flamengo. |
| job_event:aterro_fuga:half | aterro_fuga_r_half | radio |  | campanha/05_extras.story:293 | Dona Zezé: Já tô vendo o túnel. Não me traz rabo. |
| job_event:aterro_fuga:heat_down | aterro_fuga_r_heat_down | radio |  | campanha/05_extras.story:287 | Rádio PX: Perdemos ele de vista na curva... |
| job_event:aterro_fuga:lose | aterro_fuga_r_lose | radio |  | campanha/05_extras.story:305 | Dona Zezé: Perdi a encomenda e a paciência. |
| job_event:aterro_fuga:win | aterro_fuga_r_win | radio |  | campanha/05_extras.story:299 | Dona Zezé: Limpinho. Tu tá ficando famoso, menino. |
| job_event:aterro_intercept:half | aterro_intercept_r_half | radio |  | campanha/01_capitulo_1.story:82 | Ademar do Caju: Metade do Aterro. O túnel não espera. |
| job_event:aterro_intercept:lose | aterro_intercept_r_lose | radio |  | campanha/01_capitulo_1.story:94 | Ademar do Caju: Que vergonha, rapaz. |
| job_event:aterro_intercept:target_down | aterro_intercept_r_target_down | radio |  | campanha/01_capitulo_1.story:76 | Ademar do Caju: Uma já era. Falta a outra! |
| job_event:aterro_intercept:win | aterro_intercept_r_win | radio |  | campanha/01_capitulo_1.story:88 | Ademar do Caju: Beleza. Passa no ferro-velho que eu acerto contigo. |
| job_event:aterro_noturno:half | radio_noturno_nome | radio | juca_ventania | arco/01_amostras_do_arco.story:90 | Rádio PX: Fastback laranja no comboio. Confirmado: é o tal Juca Ventania. |
| job_event:aterro_noturno:lose | aterro_noturno_r_lose | radio |  | campanha/03_capitulo_3.story:40 | Ademar do Caju: Passaram. Amanhã a gente conversa. |
| job_event:aterro_noturno:target_down | aterro_noturno_r_target_down | radio |  | campanha/03_capitulo_3.story:28 | Ademar do Caju: Uma a menos. Continua! |
| job_event:aterro_noturno:win | aterro_noturno_r_win | radio |  | campanha/03_capitulo_3.story:34 | Ademar do Caju: Nenhuma vitrola chegou. Tá pago. |
| job_event:aterro_pancadaria:half | aterro_pancadaria_r_half | radio |  | campanha/05_extras.story:365 | Bigode: Metade do Aterro. Tem mais vindo. |
| job_event:aterro_pancadaria:hurry | aterro_pancadaria_r_hurry | radio |  | campanha/05_extras.story:371 | Bigode: Vinte segundos, garoto! |
| job_event:aterro_pancadaria:lose | aterro_pancadaria_r_lose | radio |  | campanha/05_extras.story:383 | Bigode: Fraquinho hoje, hein. |
| job_event:aterro_pancadaria:win | aterro_pancadaria_r_win | radio |  | campanha/05_extras.story:377 | Bigode: Que festa! Passa aqui pra pegar o teu. |
| job_event:aterro_pega:go | aterro_pega_r_go | radio |  | campanha/01_capitulo_1.story:123 | Tião Cromado: Vai! |
| job_event:aterro_pega:half | aterro_pega_r_half | radio |  | campanha/01_capitulo_1.story:129 | Tião Cromado: Tá me vendo pelo retrovisor? |
| job_event:aterro_pega:lose | aterro_pega_r_lose | radio |  | campanha/01_capitulo_1.story:141 | Tião Cromado: Volta quando tiver motor. |
| job_event:aterro_pega:win | aterro_pega_r_win | radio |  | campanha/01_capitulo_1.story:135 | Tião Cromado: Tá bom, tá bom. A chave é tua. |
| job_event:aterro_pega_marcao:go | aterro_pega_marcao_r_go | radio |  | campanha/03_capitulo_3.story:68 | Marcão Turbo: Fogo! |
| job_event:aterro_pega_marcao:half | aterro_pega_marcao_r_half | radio |  | campanha/03_capitulo_3.story:74 | Marcão Turbo: Isso é motor, moleque! |
| job_event:aterro_pega_marcao:lose | aterro_pega_marcao_r_lose | radio |  | campanha/03_capitulo_3.story:86 | Marcão Turbo: Vai treinar no estacionamento. |
| job_event:aterro_pega_marcao:win | aterro_pega_marcao_r_win | radio |  | campanha/03_capitulo_3.story:80 | Marcão Turbo: Leva. Mas eu volto com outro. |
| job_event:aterro_ultima_fuga:backup | aterro_ultima_fuga_r_backup | radio |  | campanha/04_capitulo_4.story:28 | Rádio PX: Mais duas unidades a caminho da Atlântica! |
| job_event:aterro_ultima_fuga:half | aterro_ultima_fuga_r_half | radio |  | campanha/04_capitulo_4.story:40 | Chico Ventania: Metade de Copacabana. O túnel tá logo ali. |
| job_event:aterro_ultima_fuga:heat_down | aterro_ultima_fuga_r_heat_down | radio |  | campanha/04_capitulo_4.story:34 | Chico Ventania: Despistamos esses. Continua. |
| job_event:aterro_ultima_fuga:lose | aterro_ultima_fuga_r_lose | radio |  | campanha/04_capitulo_4.story:52 | Rádio PX: Fastback contido. Os dois ocupantes detidos. |
| job_event:aterro_ultima_fuga:win | aterro_ultima_fuga_r_win | radio |  | campanha/04_capitulo_4.story:46 | Chico Ventania: Túnel! Tá todo mundo pra trás! |
| job_event:copa_reveillon:backup | copa_reveillon_r_backup | radio |  | campanha/05_extras.story:211 | Rádio PX: Todas as unidades da Atlântica, fastback laranja no meio da festa! |
| job_event:copa_reveillon:half | copa_reveillon_r_half | radio |  | campanha/05_extras.story:223 | Chico Ventania: Olha o céu! Metade da praia. |
| job_event:copa_reveillon:heat_down | copa_reveillon_r_heat_down | radio |  | campanha/05_extras.story:217 | Chico Ventania: Perderam a gente no meio dos fogos. Segue. |
| job_event:copa_reveillon:lose | copa_reveillon_r_lose | radio |  | campanha/05_extras.story:235 | Rádio PX: Fastback contido na Atlântica. Bom ano pra nós. |
| job_event:copa_reveillon:win | copa_reveillon_r_win | radio |  | campanha/05_extras.story:229 | Chico Ventania: Túnel! Ano novo, vida nova. |
| job_event:final_coronel:go | final_coronel_r_go | radio |  | campanha/04_capitulo_4.story:154 | O Major: Agora! |
| job_event:final_coronel:half | final_coronel_r_half | radio |  | campanha/04_capitulo_4.story:160 | O Major: Ainda tem muito Aterro pra tu morrer. |
| job_event:final_coronel:lose | final_coronel_r_lose | radio |  | campanha/04_capitulo_4.story:172 | O Major: Ninguém ganha do Major. |
| job_event:final_coronel:win | final_coronel_r_win | radio |  | campanha/04_capitulo_4.story:166 | O Major: ...O Rio é teu. |
| job_event:lapa_arcos:ally_hurt | lapa_arcos_r_ally_hurt | radio |  | campanha/05_extras.story:51 | Ademar do Caju: Tão furando a Kombi! Tira eles de lá! |
| job_event:lapa_arcos:half | lapa_arcos_r_half | radio |  | campanha/05_extras.story:45 | Ademar do Caju: Olha o bonde lá em cima dos Arcos. Metade do caminho. |
| job_event:lapa_arcos:lose | lapa_arcos_r_lose | radio |  | campanha/05_extras.story:63 | Rádio PX: Kombi atingida na Lapa. Fantasias espalhadas pela rua. |
| job_event:lapa_arcos:win | lapa_arcos_r_win | radio |  | campanha/05_extras.story:57 | Ademar do Caju: Chegou! O mestre-sala vai brilhar. |
| job_event:lapa_blindados:lose | lapa_blindados_r_lose | radio |  | campanha/05_extras.story:351 | Ademar do Caju: Os blindados passaram. O Major ri de nós. |
| job_event:lapa_blindados:target_down | lapa_blindados_r_target_down | radio |  | campanha/05_extras.story:339 | Ademar do Caju: Um blindado a menos! O Major vai espumar. |
| job_event:lapa_blindados:win | lapa_blindados_r_win | radio |  | campanha/05_extras.story:345 | Ademar do Caju: Agora ele vai ter que vir pessoalmente. |
| job_event:lapa_cerco:lose | lapa_cerco_r_lose | radio |  | campanha/05_extras.story:325 | Dona Zezé: Perdi a mala e o motorista. Que noite. |
| job_event:lapa_cerco:win | lapa_cerco_r_win | radio |  | campanha/05_extras.story:319 | Dona Zezé: Chegou limpo. Toma, que tu mereceu. |
| job_event:lapa_comboio:half | lapa_comboio_r_half | radio |  | campanha/05_extras.story:255 | Ademar do Caju: Já passaram dos Arcos. Aperta! |
| job_event:lapa_comboio:lose | lapa_comboio_r_lose | radio |  | campanha/05_extras.story:267 | Ademar do Caju: Achei que tu era melhor que isso. |
| job_event:lapa_comboio:target_down | lapa_comboio_r_target_down | radio |  | campanha/05_extras.story:249 | Ademar do Caju: Menos uma! |
| job_event:lapa_comboio:win | lapa_comboio_r_win | radio |  | campanha/05_extras.story:261 | Ademar do Caju: Serviço de gente grande. O dinheiro tá na oficina. |
| job_event:lapa_getaway:backup | lapa_getaway_r_backup | radio |  | campanha/02_capitulo_2.story:29 | Rádio PX: Mais uma viatura entrando na perseguição. |
| job_event:lapa_getaway:half | lapa_getaway_r_half | radio |  | campanha/02_capitulo_2.story:41 | Dona Zezé: Tô vendo os Arcos daqui. Vem limpo. |
| job_event:lapa_getaway:heat_down | lapa_getaway_r_heat_down | radio |  | campanha/02_capitulo_2.story:35 | Rádio PX: Perdemos o contato visual... |
| job_event:lapa_getaway:lose | lapa_getaway_r_lose | radio |  | campanha/02_capitulo_2.story:53 | Dona Zezé: Esquece meu número. |
| job_event:lapa_getaway:win | lapa_getaway_r_win | radio |  | campanha/02_capitulo_2.story:47 | Dona Zezé: Chegou inteiro e sozinho. Assim que eu gosto. |
| job_event:lapa_pancadaria:half | lapa_pancadaria_r_half | radio |  | campanha/05_extras.story:397 | Bigode: Passou dos Arcos? Continua! |
| job_event:lapa_pancadaria:hurry | lapa_pancadaria_r_hurry | radio |  | campanha/05_extras.story:403 | Bigode: Tá acabando o tempo! |
| job_event:lapa_pancadaria:lose | lapa_pancadaria_r_lose | radio |  | campanha/05_extras.story:415 | Bigode: Na próxima, mais pé. |
| job_event:lapa_pancadaria:win | lapa_pancadaria_r_win | radio |  | campanha/05_extras.story:409 | Bigode: A Lapa vai falar disso uma semana. |
| job_event:lapa_pega:go | lapa_pega_r_go | radio |  | campanha/02_capitulo_2.story:134 | Sônia Faísca: Agora! |
| job_event:lapa_pega:half | lapa_pega_r_half | radio |  | campanha/02_capitulo_2.story:140 | Sônia Faísca: Nas curvas da Lapa ninguém me pega. |
| job_event:lapa_pega:lose | lapa_pega_r_lose | radio |  | campanha/02_capitulo_2.story:152 | Sônia Faísca: Volta pro Aterro, que lá é reta. |
| job_event:lapa_pega:win | lapa_pega_r_win | radio |  | campanha/02_capitulo_2.story:146 | Sônia Faísca: Tá, tá. Cuida bem dele, que ele é bravo. |
| job_event:ponte_comboio:half | ponte_comboio_r_half | radio |  | campanha/05_extras.story:185 | Sônia Faísca: Tá no vão central. Lá embaixo é só água. |
| job_event:ponte_comboio:lose | ponte_comboio_r_lose | radio |  | campanha/05_extras.story:197 | Sônia Faísca: Chegaram em Niterói. O Major agora tem arma pra uma guerra. |
| job_event:ponte_comboio:target_down | ponte_comboio_r_target_down | radio |  | campanha/05_extras.story:179 | Sônia Faísca: Um a menos! Cuidado com o canhão. |
| job_event:ponte_comboio:win | ponte_comboio_r_win | radio |  | campanha/05_extras.story:191 | Sônia Faísca: Nenhum chegou em Niterói. O arsenal dele tá no fundo da baía. |
| job_event:ponte_gaviao:half | ponte_gaviao_r_half | radio |  | campanha/04_capitulo_4.story:112 | Dona Zezé: Vão central. Niterói já aparece. |
| job_event:ponte_gaviao:heli_down | dj_gaviao_caiu | dj |  | arco/01_amostras_do_arco.story:161 | Zé Agulha: Gente, eu tô vendo daqui da janela: tem um helicóptero pegando fogo na |
| job_event:ponte_gaviao:heli_down | ponte_gaviao_r_heli_down | radio |  | campanha/04_capitulo_4.story:106 | Chico Ventania: CAIU! O Gavião caiu! |
| job_event:ponte_gaviao:heli_hover | ponte_gaviao_r_heli_hover | radio |  | campanha/04_capitulo_4.story:82 | Chico Ventania: Parou na frente! Agora, agora! |
| job_event:ponte_gaviao:heli_phase2 | ponte_gaviao_r_heli_phase2 | radio |  | campanha/04_capitulo_4.story:94 | Rádio PX: Gavião Um, autorizado o uso de foguetes. |
| job_event:ponte_gaviao:heli_phase3 | ponte_gaviao_r_heli_phase3 | radio |  | campanha/04_capitulo_4.story:100 | Chico Ventania: Tá soltando fumaça! Mais um pouco! |
| job_event:ponte_gaviao:heli_rockets | ponte_gaviao_r_heli_rockets | radio |  | campanha/04_capitulo_4.story:88 | Chico Ventania: Subiu longe... vai mergulhar! Muda de faixa! |
| job_event:ponte_gaviao:lose | ponte_gaviao_r_lose | radio |  | campanha/04_capitulo_4.story:124 | Rádio PX: Gavião Um acompanhando o fastback até Niterói. Unidades em terra, agua |
| job_event:ponte_gaviao:win | ponte_gaviao_r_win | radio |  | campanha/04_capitulo_4.story:118 | Chico Ventania: A ponte é nossa, irmão. |
| job_event:porto_maracana:backup | porto_maracana_r_backup | radio |  | campanha/05_extras.story:141 | Rádio PX: Viaturas do estádio, fastback suspeito na avenida! |
| job_event:porto_maracana:half | porto_maracana_r_half | radio |  | campanha/05_extras.story:153 | Ademar do Caju: Gol! Ouviu? É o estádio. Metade do caminho. |
| job_event:porto_maracana:heat_down | porto_maracana_r_heat_down | radio |  | campanha/05_extras.story:147 | Ademar do Caju: Sumiu do rádio. Segue. |
| job_event:porto_maracana:lose | porto_maracana_r_lose | radio |  | campanha/05_extras.story:165 | Rádio PX: Fastback contido perto do estádio. |
| job_event:porto_maracana:win | porto_maracana_r_win | radio |  | campanha/05_extras.story:159 | Ademar do Caju: Galpão fechado. Envelope seguro. E o jogo acabou empatado. |
| job_event:porto_maua:half | porto_maua_r_half | radio |  | campanha/05_extras.story:19 | Ademar do Caju: Metade da Avenida Brasil. Aperta. |
| job_event:porto_maua:lose | porto_maua_r_lose | radio |  | campanha/05_extras.story:31 | Ademar do Caju: Chegou no galpão. Amanhã esse uísque tá na mesa do Major. |
| job_event:porto_maua:target_down | porto_maua_r_target_down | radio |  | campanha/05_extras.story:13 | Ademar do Caju: Uma já era. A outra tá subindo a avenida! |
| job_event:porto_maua:win | porto_maua_r_win | radio |  | campanha/05_extras.story:25 | Ademar do Caju: Nenhum uísque chegou. O pessoal do cais vai brindar com água. |
| job_event:prologo_chico:backup | prologo_chico_r_backup | radio |  | campanha/00b_noite_do_ventania.story:13 | Rádio PX: Mais carro do Major entrando no Aterro. Fecha esse fastback! |
| job_event:prologo_chico:block | prologo_chico_r_block | radio |  | campanha/00b_noite_do_ventania.story:25 | Chico Ventania: Viatura sem placa na boca do túnel... Isso não é polícia. Irmão, se tu |
| job_event:prologo_chico:half | prologo_chico_r_half | radio |  | campanha/00b_noite_do_ventania.story:19 | Chico Ventania: Metade do Aterro. Foguete neles, mina na traseira. Vem! |
| job_event:prologo_chico:lose | prologo_chico_r_lose | radio |  | campanha/00b_noite_do_ventania.story:31 | Rádio PX: Fastback contido. O carro vai pro ferro-velho. O motorista vai com a g |
| job_event:prologo_entrega:half | prologo_entrega_r_half | radio |  | campanha/01_capitulo_1.story:28 | Seu Dito: Metade do caminho. Não larga o pé agora. |
| job_event:prologo_entrega:hurry | prologo_entrega_r_hurry | radio |  | campanha/01_capitulo_1.story:34 | Seu Dito: Tá em cima da hora, garoto! Corta esse trânsito! |
| job_event:prologo_entrega:lose | prologo_entrega_r_lose | radio |  | campanha/01_capitulo_1.story:46 | Seu Dito: Fechou a porta na tua cara, né? Amanhã tem mais. |
| job_event:prologo_entrega:win | prologo_entrega_r_win | radio |  | campanha/01_capitulo_1.story:40 | Ademar do Caju: Chegou. Na marca. Gostei. |
| job_event:santa_corcovado:half | santa_corcovado_r_half | radio |  | campanha/05_extras.story:77 | Dona Zezé: Passou o trem? Então é metade. O Cristo tá te olhando. |
| job_event:santa_corcovado:hurry | santa_corcovado_r_hurry | radio |  | campanha/05_extras.story:83 | Dona Zezé: O céu já tá ficando roxo! Pisa! |
| job_event:santa_corcovado:lose | santa_corcovado_r_lose | radio |  | campanha/05_extras.story:95 | Dona Zezé: Escureceu. Vai sair tudo foto da lua. |
| job_event:santa_corcovado:win | santa_corcovado_r_win | radio |  | campanha/05_extras.story:89 | Dona Zezé: Chegou com sol! O fotógrafo quase chorou. |
| job_event:santa_escolta:ally_hurt | santa_escolta_r_ally_hurt | radio |  | campanha/02_capitulo_2.story:88 | Dona Zezé: Tão me acertando! Cadê tu? |
| job_event:santa_escolta:ambush | santa_escolta_r_ambush | radio |  | campanha/02_capitulo_2.story:94 | Ademar do Caju: Carro parado na ladeira, farol apagado. É emboscada! |
| job_event:santa_escolta:half | santa_escolta_r_half | radio |  | campanha/02_capitulo_2.story:82 | Dona Zezé: Metade da ladeira. Meu coração não aguenta isso. |
| job_event:santa_escolta:lose | santa_escolta_r_lose | radio |  | campanha/02_capitulo_2.story:106 | Rádio PX: Galaxie branco abatido na ladeira. Ninguém viu nada. |
| job_event:santa_escolta:win | santa_escolta_r_win | radio |  | campanha/02_capitulo_2.story:100 | Dona Zezé: Cheguei! Inteira. Quase. |
| job_start:* | radio_bigode_confusao | radio | bigode_acha_chico tier>=2 | arco/01_amostras_do_arco.story:122 | Rádio PX: Atenção: o fastback laranja voltou à rua. Fonte do jogo do bicho diz q |
| job_start:aterro_bondinho | aterro_bondinho_r_start | radio |  | campanha/05_extras.story:103 | Sônia Faísca: Tão na tua frente. Olha pra cima depois: o bondinho é a melhor vista d |
| job_start:aterro_fuga | aterro_fuga_r_start | radio |  | campanha/05_extras.story:275 | Rádio PX: Todas as viaturas: Ventania laranja no Aterro, sentido túnel! |
| job_start:aterro_intercept | aterro_intercept_r_start | radio |  | campanha/01_capitulo_1.story:70 | Ademar do Caju: Elas estão na tua frente. Pisa. |
| job_start:aterro_noturno | aterro_noturno_r_start | radio |  | campanha/03_capitulo_3.story:22 | Ademar do Caju: Tão de farol apagado. Procura o brilho da caçamba. |
| job_start:aterro_pancadaria | aterro_pancadaria_r_start | radio |  | campanha/05_extras.story:359 | Bigode: Tão aí na frente. No muque, hein! |
| job_start:aterro_pega | aterro_pega_r_start | radio |  | campanha/01_capitulo_1.story:117 | Tião Cromado: Três, dois, um... e não chora depois. |
| job_start:aterro_pega_marcao | aterro_pega_marcao_r_start | radio |  | campanha/03_capitulo_3.story:62 | Marcão Turbo: Escuta esse ronco e já pode chorar. |
| job_start:aterro_ultima_fuga | aterro_ultima_fuga_r_start | radio |  | campanha/04_capitulo_4.story:22 | Chico Ventania: Vai, vai, vai! |
| job_start:copa_reveillon | copa_reveillon_r_start | radio |  | campanha/05_extras.story:205 | Chico Ventania: Feliz ano novo, irmão. Agora pisa! |
| job_start:final_coronel | final_coronel_r_start | radio |  | campanha/04_capitulo_4.story:148 | O Major: Reza, moleque. |
| job_start:lapa_arcos | lapa_arcos_r_start | radio |  | campanha/05_extras.story:39 | Ademar do Caju: A Kombi saiu. Fica perto, que esse povo não respeita nem fantasia. |
| job_start:lapa_blindados | lapa_blindados_r_start | radio |  | campanha/05_extras.story:333 | Ademar do Caju: Os dois tão na tua frente. Não emparelha com canhão apontado. |
| job_start:lapa_cerco | lapa_cerco_r_start | radio |  | campanha/05_extras.story:313 | Rádio PX: Atenção todas as viaturas: Ventania laranja em Santa Teresa, atirem no |
| job_start:lapa_comboio | lapa_comboio_r_start | radio |  | campanha/05_extras.story:243 | Ademar do Caju: Três dessa vez. A escolta atira primeiro e pergunta depois. |
| job_start:lapa_getaway | lapa_getaway_r_start | radio |  | campanha/02_capitulo_2.story:23 | Rádio PX: Atenção viaturas, Ventania laranja saindo da Mem de Sá! |
| job_start:lapa_pancadaria | lapa_pancadaria_r_start | radio |  | campanha/05_extras.story:391 | Bigode: Lapa é parede pra todo lado. Aproveita. |
| job_start:lapa_pega | lapa_pega_r_start | radio |  | campanha/02_capitulo_2.story:128 | Sônia Faísca: Olha o tamanho do meu carro e o tamanho do teu ego. |
| job_start:ponte_comboio | ponte_comboio_r_start | radio |  | campanha/05_extras.story:173 | Sônia Faísca: Passaram o pedágio. Na ponte não tem pra onde correr. |
| job_start:ponte_gaviao | ponte_gaviao_r_start | radio |  | campanha/04_capitulo_4.story:76 | Chico Ventania: Lá vem ele, por trás! Segura a pista. |
| job_start:porto_maracana | porto_maracana_r_start | radio |  | campanha/05_extras.story:135 | Ademar do Caju: A torcida tá cantando. Ninguém vai ouvir teu motor. Vai! |
| job_start:porto_maua | porto_maua_r_start | radio |  | campanha/05_extras.story:7 | Ademar do Caju: Saíram do cais. Passa pelo prédio do jornal e cola nelas. |
| job_start:prologo_chico | prologo_chico_r_start | radio |  | campanha/00b_noite_do_ventania.story:7 | Chico Ventania: Bora, Ventania. Túnel ou nada. |
| job_start:prologo_entrega | prologo_entrega_r_start | radio |  | campanha/01_capitulo_1.story:22 | Seu Dito: Vai, vai! O Ademar fecha às cinco em ponto. |
| job_start:santa_corcovado | santa_corcovado_r_start | radio |  | campanha/05_extras.story:71 | Dona Zezé: Vai, menino! O sol não espera ninguém. |
| job_start:santa_escolta | santa_escolta_r_start | radio |  | campanha/02_capitulo_2.story:76 | Dona Zezé: Tô saindo. Fica do meu lado, ouviu? |
| job_won:aterro_intercept | aterro_intercept_outro | scene |  | campanha/01_capitulo_1.story:63 | Seu Dito: Olha o carimbo nesses caixotes, garoto. "Delegacia do Porto". Mercador |
| job_won:aterro_noturno | aterro_noturno_outro | scene |  | campanha/03_capitulo_3.story:15 | Rádio PX: ...repito, comboio perdido. O Major quer o preso do galpão sete tran |
| job_won:aterro_pega | aterro_pega_outro | scene |  | campanha/01_capitulo_1.story:110 | Tião Cromado: Tá bom, tá bom. O carro é teu. Mas escuta: o Chico não fugiu. |
| job_won:aterro_pega_marcao | aterro_pega_marcao_outro | scene |  | campanha/03_capitulo_3.story:56 | Marcão Turbo: Tá, tá. Palavra é palavra. O Chico tá na garagem do prédio do Major, |
| job_won:aterro_ultima_fuga | aterro_ultima_fuga_outro | scene |  | campanha/04_capitulo_4.story:15 | Chico Ventania: Limpo. Nunca vi ninguém dirigir assim. Nem eu. |
| job_won:final_coronel | final_coronel_outro_receita | scene |  | arco/01_amostras_do_arco.story:185 | Narrador: A Viúva Negra queimou na boca do túnel. O Major saiu dela vivo e alg |
| job_won:lapa_getaway | lapa_getaway_outro | scene |  | campanha/02_capitulo_2.story:16 | Dona Zezé: Bom. O pacote era jornal velho. O teste era tu. |
| job_won:lapa_pega | lapa_pega_outro | scene |  | campanha/02_capitulo_2.story:121 | Sônia Faísca: Bem pilotado. O besouro é teu, cuida dele. |
| job_won:ponte_gaviao | ponte_gaviao_outro_ferida | scene |  | arco/01_amostras_do_arco.story:147 | Narrador: O Gavião do Major caiu no meio da ponte e queimou até o fim da tarde |
| job_won:prologo_entrega | prologo_entrega_outro | scene |  | campanha/01_capitulo_1.story:15 | Ademar do Caju: Então tu é o irmão do Chico. Tem a mesma cara de quem dirige rápido de |
| job_won:santa_escolta | santa_escolta_outro | scene |  | campanha/02_capitulo_2.story:69 | Dona Zezé: Viva. E com a maquiagem no lugar. O Chico tinha razão sobre ti. |
| new_career | abertura_tres_semanas | scene |  | campanha/00_abertura.story:13 | Narrador: Na boca do túnel, uma viatura sem placa fechou a pista. Ninguém viu o  |
| prologue | abertura_aterro | scene |  | campanha/00_abertura.story:5 | Narrador: Meia-noite no Aterro do Flamengo. Chico Ventania acabou de ganhar o pe |
