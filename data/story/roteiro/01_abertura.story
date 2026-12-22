# ROTEIRO DE TRABALHO v0.2 — Abertura (rascunho; o Daniel reescreve depois do vertical slice)
# Antagonista: MAJOR SOUSA (E2, 2ª Seção do Comando Militar do Leste). Substitui "o Coronel" em todo texto.
# Formato: docs/STORY_FORMAT.md. Os beats com replaces: aposentam os antigos sem apagar nada.
# Referências: Akira (abertura: o mundo e as facções mostrados numa perseguição, cor de noite),
# Cidade de Deus (narrador que é o irmão "que sobrou", freeze-frames), O Agente Secreto (o regime
# como papelada, telefone e gente educada).

# ================================================================ cold open: o Rio numa perseguição

=== abertura_akira
on: prologue
replaces: abertura_aterro
title: Rio de Janeiro, 1974
note: Akira. A abertura apresenta a cidade e as facções enquanto o Chico corre. Uma linha por dono de território. Cor de noite: sódio laranja, neon, farol. Narra o Juca, em retrospecto (Cidade de Deus).
note: Montagem v3 (Daniel 2026-12-22: a abertura antiga com os planos novos do Chico, no espírito de Baby Driver, sem quadros). Primeiro quem ele é, no passo da música: o passeio, a placa, a metralhadora, a fita. A fita entra e a banda explode: a perseguição antiga começa. No fim, silêncio do Major, a cara do Chico, e a cabine vira o jogo.
note: Créditos de abertura de filme brasileiro dos anos 70: um por plano, no canto longe de rosto e do carro, e no passeio pintados na rua. Elenco inventado; o crédito de ator cai no plano do personagem quando ele aparece.
note: 120 bpm, 1 compasso = 2 s. Bullitt (câmera de lado, no para-choque), Vanishing Point (helicóptero), Drive e Baby Driver (passagem com chicote, cockpit, passo no compasso), Cidade de Deus (congela e apresenta). bars= é a duração de cada plano (0.5 = meio compasso, sempre aos pares); tools/make_music.py lê esta lista e escreve a trilha em cima dela.
[cine: bpm=120 now=2 prebuild=lapa:night,oficina:night,aterro:night:clear:hero_coupe,porto:night]
[letterbox: on]
[music: abertura]

# 1. Quem ele é (0:00)
[shot: stage district=lapa tod=night at=228 people=chico cam=walk walk=1.45 lat=-9 lens=35 faixa="ESTRELANDO/CELSO VARANDA@-3" bars=3 mus=fita]
[credit: Um filme de | Daniel Monastero | bars=2 pos=tl]
Juca: Esse aí é o meu irmão. Na rua ele era uma brasa. Em casa ele era o que comia primeiro.
[shot: stage district=lapa tod=night at=410 people=sonia cars=besouro cam=portrait dist=2.4 deg=25 eye=1.5 look=1.45 acts=sonia:wave bars=1 mus=passeio]
[credit: Com | Dalva Moreno | bars=1 pos=tr]
[shot: stage district=lapa tod=night at=238 people=chico cam=walk walk=1.45 lat=-9 lens=40 tail=viuva_negra tail_in=-4 tail_gap=10 muro="COM  RICARDO ALENCAR@4" bars=2 mus=passeio]
[shot: stage district=oficina tod=night cam=wide campos=0.4/1.5/-5.0 camlook=-0.5/1.2/-1.2 lens=35 face=cam cover=off cars=hero_coupe people=seu_dito,chico,lia poses=stand,stand,lean acts=seu_dito:point_at,chico:shrug@0.2 time=4 bars=1 mus=passeio]
[shot: stage district=oficina tod=night cam=insert on=plate cars=hero_coupe time=2.5 bars=0.5 mus=passeio]
[shot: stage district=oficina tod=night cam=insert on=gun cars=hero_coupe time=2.5 bars=0.5 mus=passeio]
[shot: stage district=oficina tod=night cam=insert on=tape in=0.7 time=2.5 bars=1 mus=apaga]
[sfx: tape_in db=-2]
[shot: stage district=aterro tod=night cam=passenger fov=34 aim=0.63 chase=hero_coupe,viuva_negra,police_sedan,police_sedan at=560 speed=130 driver=chico bars=1 mus=drop]
[freeze]
[card: Chico Ventania. | bars=1 pos=br]

# 2. O Rio numa perseguição (0:22)
[shot: stage district=aterro tod=night cam=track chase=hero_coupe,viuva_negra,police_sedan,police_sedan at=622 speed=130 bars=2 mus=hit]
[logo: Brasil Blast | bars=2]
[shot: stage district=aterro tod=night cam=heli chase=hero_coupe,viuva_negra,police_sedan,police_sedan at=268 speed=125 bars=3 mus=drop]
> Rio de Janeiro, 1974. Asfalto novo, ponte nova, túnel novo. E cada pedaço de rua com dono.
[shot: stage district=aterro tod=night cam=ground chase=hero_coupe,viuva_negra,police_sedan,police_sedan at=478 speed=130 bars=1 mus=drop]
[shot: stage district=lapa tod=night cam=across chase=hero_coupe,viuva_negra,police_sedan at=250 speed=115 people=bigode park=sedan:#1e8a4a,wagon:#e0609a prop=banca pass=0.4 bars=2]
[credit: Participação especial | Wilson Grilo | bars=2 pos=tr]
Juca: O bicho é do Bigode. Ele paga por cabeça e nunca esquece um rosto. O que é um problema pra quem tem um gêmeo.
[shot: stage district=lapa tod=night at=254 people=bigode cars=sedan:#1e8a4a cam=portrait dist=2.4 deg=25 eye=1.5 look=1.42 acts=bigode:smoke bars=1]
[freeze]
[card: O Bigode. | bars=1]
[shot: stage district=lapa tod=night cam=passby chase=hero_coupe,viuva_negra,police_sedan at=520 speed=120 people=mestre_surdo park=truck:#1a1a1c prop=paredao pass=0.65 acts=mestre_surdo:dance bars=2]
[credit: Com | Edson Batuque | bars=2 pos=tr]
Juca: O sábado é do Trovão Black. Quando a equipe liga as caixas de som, a Lapa inteira treme e a polícia finge que é trovoada.
[shot: stage district=lapa tod=night at=524 people=mestre_surdo cam=portrait dist=2.3 deg=-15 eye=1.2 look=1.5 lens=60 acts=mestre_surdo:dance bars=1]
[freeze]
[card: Trovão Black. | bars=1]
[shot: stage district=porto tod=night cam=track chase=hero_coupe,viuva_negra,police_sedan,police_sedan,police_sedan at=300 speed=125 on=2 bars=2]
[credit: Com | Otávio Trindade | bars=2 pos=tl]
Juca: A madrugada é da Rádio PX. Cana de farda e cana sem placa. As sem placa são as que tu tem que temer.
[shot: stage district=porto tod=night cam=heli chase=hero_coupe,viuva_negra,police_sedan,police_sedan,police_sedan at=439 speed=125 bars=1]
[credit: Com | Teresa Amaral | bars=1 pos=tl]

# 3. O dono do resto (0:56)
[shot: stage district=porto tod=night cam=across chase=hero_coupe,viuva_negra,police_sedan,police_sedan at=508 speed=120 people=major_sousa park=blindado pass=0.3 bars=2 mus=break]
[credit: e, como o Major Sousa | Hugo Monteverde | bars=2 pos=tl]
Juca: E o resto é do Major. Ninguém nunca viu ele gritar. Ninguém nunca viu ele perder.
[shot: stage district=porto tod=night at=640 cars=blindado people=major_sousa cam=portrait dist=2.4 deg=15 eye=1.35 look=1.5 lens=85 bars=1 mus=break]
[freeze]
[card: Este é o Major Sousa. | Segunda Seção do Comando Militar do Leste. Prende a muamba do porto de manhã e revende de noite. A Viúva Negra é o único carro preto que a polícia não para. | who=major_sousa | bars=3]

# 4. Pé na tábua (1:08): a cabine vira o jogo
[shot: stage district=aterro tod=night cam=passenger fov=40 aim=0.63 chase=hero_coupe,viuva_negra,police_sedan at=900 speed=125 driver=chico bars=2 mus=break]
[credit: Com | Iolanda Prates e Nelson Bastos | bars=2 pos=tr]
[shot: stage district=aterro tod=night cam=chase chase=hero_coupe,viuva_negra,police_sedan at=970 speed=135 bars=2 mus=drop]
[credit: Escrito e dirigido por | Daniel Monastero | bars=2 pos=tl]
Chico Ventania: Motor envenenado, blindagem, foguete e mina. Ganhei o pega do Major, e o homem não paga aposta: manda buscar.
[shot: stage district=aterro tod=night cam=cockpit chase=hero_coupe,viuva_negra,police_sedan at=1108 speed=125 bars=3 mus=drop]
Chico Ventania: Até o túnel ninguém me pega. Pé na tábua, Ventania.
[letterbox: off]

# ================================================================ a abertura em tela dividida (2026-12-22)

=== abertura_montagem
on: manual
note: DESLIGADA (Daniel 2026-12-22: os quadros não funcionam). Fica no arquivo; os planos novos do Chico foram para abertura_akira.
title: Rio de Janeiro, 1974
note: Tela dividida no estilo de The Invite, sentimento e apresentação de personagem de Baby Driver (Daniel 2026-12-21, aprovado 2026-12-22). Plano: "Brasil Blast: split-screen opening plan". Regra: painel é ação paralela, quadro inteiro é o Chico. Cinco movimentos: a fita, o passeio, o cerco, a corrida, a entrega.
note: PROVISÓRIO: falas, nomes e créditos. O Daniel escreve o texto final. 
note: t= conta em tempos do trecho (120 bpm: 4 tempos = 1 compasso = 2 s); r= é esquerda,topo,largura,altura em % do quadro. A trilha sai desta lista: python3 tools/make_music.py SF2 montagem.
[cine: bpm=120 now=2 prebuild=lapa:night,oficina:night,porto:night,aterro:night:clear:hero_coupe]
[letterbox: on]
[music: abertura_montagem]

# 1. A fita (0:00)
[panels: bars=4 mus=fita]
[sfx: tape_in t=0.8 db=-2]
[panel: fita t=0 r=33.3,25,33.4,50 open=none district=oficina tod=night cam=insert on=tape]
[move: fita t=2 r=25,50,33.3,50 d=1]
[panel: placa t=2 r=25,0,33.3,50 with=conta cam=insert on=plate]
[panel: retrato t=4 r=0,0,25,100 open=v with=conta cam=portrait who=chico dist=1.7 deg=-20 eye=1.58 look=1.45 key=1]
[close: fita t=6]
[panel: neusa t=6 r=25,50,33.3,50 open=v with=conta cam=insert on=gun]
[panel: conta t=8 r=58.3,0,41.7,50 district=oficina tod=night cam=wide campos=0.4/1.5/-5.0 camlook=-0.5/1.2/-1.2 lens=35 face=cam cover=off cars=hero_coupe people=seu_dito,chico,lia poses=stand,stand,lean acts=seu_dito:point_at,chico:shrug@1]
[panel: mascara t=10 r=58.3,50,41.7,50 with=conta cam=insert on=mask who=lia key=1]
[credit: Um filme de | Daniel Monastero | t=0.5 bars=0.5 x=60 y=12]
[credit: Estrelando | Celso Varanda | t=4 bars=0.9 x=60 y=12]
> Rio de Janeiro, 1974. Asfalto novo, ponte nova, túnel novo. E cada pedaço de rua com dono.

# 2. O passeio (0:08)
[panels: bars=4 mus=passeio]
[close: placa t=0]
[close: neusa t=0]
[close: conta t=0]
[close: mascara t=0]
[close: retrato t=0]
[panel: passeio t=0 r=0,0,100,100 open=none main=1 district=lapa tod=night at=228 people=chico cam=walk walk=1.45 lat=-9 lens=35 tail=viuva_negra tail_in=13 tail_gap=10 faixa="COM  DALVA MORENO@3;PARTICIPAÇÃO ESPECIAL/WILSON GRILO@12" muro="COM  EDSON BATUQUE@16"]
Juca: E esse aí é o meu irmão. Chico Ventania. Na rua ele era uma brasa. Em casa ele era o que comia primeiro.

[panels: bars=6 mus=groove]
[move: passeio t=0 r=25,0,50,100 d=1]
[panel: bigode t=0 r=0,0,25,100 open=v district=lapa tod=night at=300 people=bigode cars=sedan:#1e8a4a cam=portrait dist=2.4 deg=25 eye=1.5 look=1.4 acts=bigode:smoke]
[name: BIGODE | in=bigode t=2 d=20 style=tag]
[panel: surdo t=4 r=75,0,25,50 district=lapa tod=night at=350 people=mestre_surdo cam=portrait dist=2.6 deg=-20 eye=1.2 look=1.35 acts=mestre_surdo:dance]
[name: MESTRE SURDO | in=surdo t=6 d=17 style=tag]
[panel: sonia t=8 r=75,50,25,50 open=v district=lapa tod=night at=410 people=sonia cars=besouro cam=portrait dist=2.0 deg=25 eye=1.5 look=1.45 acts=sonia:wave,sonia:idle@4.2,sonia:turn-40@4.6]
[name: SÔNIA | in=sonia t=10 d=13 style=tag]
[move: bigode t=12 r=0,0,25,50 d=1]
[panel: zeze t=12 r=0,50,25,50 open=v district=lapa tod=night at=460 people=zeze cam=portrait dist=2.2 deg=-25 eye=1.5 look=1.4 acts=zeze:smoke,zeze:turn+45@3]
[name: DONA ZEZÉ | in=zeze t=14 d=9 style=tag]
[sfx: car_door t=0.5 db=-10]
[sfx: clank t=12.5 db=-12]

# 3. O cerco (0:28)
[panels: bars=6 mus=cerco]
[sfx: phone_ring t=0 db=-9]
[close: bigode t=0]
[close: surdo t=0]
[close: sonia t=0]
[close: zeze t=0]
[move: passeio t=0 r=0,0,75,100 d=1]
[panel: major t=0 r=75,0,25,100 open=v district=porto tod=night at=400 people=major_sousa cam=portrait dist=2.0 deg=205 eye=1.6 look=1.55 cars=blindado acts=major_sousa:phone]
[move: passeio t=4 r=0,0,37.5,50 d=1]
[panel: patrulha t=4 r=37.5,0,37.5,50 district=porto tod=night at=470 cars=police_sedan,police_sedan cam=low campos=3.4/0.6/14 camlook=0/0.8/5 lens=35 lamps=0.5]
[panel: viuva t=6 r=0,50,37.5,50 district=aterro tod=night at=1500 cars=viuva_negra cam=low lamps=0.5]
[panel: blindado t=8 r=37.5,50,37.5,50 district=porto tod=night at=540 cars=blindado cam=front lamps=0.5]
[sfx: shift t=5 db=-8]
[sfx: shift t=7 db=-8]
[sfx: shift t=9 db=-8]
[close: passeio t=14]
[panel: parabrisa t=14 r=0,0,37.5,50 open=none district=aterro tod=night at=700 cars=hero_coupe cam=cockpit move=none lamps=0]
[move: major t=16 r=75,0,25,50 d=1]
[panel: mao t=16 r=75,50,25,50 open=v with=major cam=portrait dist=1.5 deg=80 eye=1.45 look=1.53 lens=150]
Juca: E o resto é do Major. Ninguém nunca viu ele gritar. Ninguém nunca viu ele perder.

[panels: bars=1 mus=apaga]
[close: mao t=0.5]
[close: blindado t=1]
[close: viuva t=1.5]
[close: patrulha t=2]
[close: major t=2.5]
[move: parabrisa t=2 r=25,25,50,50 d=1]

# 4. A corrida (0:42)
[panels: bars=1 mus=drop]
[close: parabrisa t=0]
[panel: vem t=0 r=0,0,100,100 open=none district=aterro tod=night cam=ground chase=hero_coupe,viuva_negra,police_sedan,police_sedan at=478 speed=130]
[panels: bars=2 mus=hit]
[close: vem t=0]
[panel: lado t=0 r=0,0,100,100 open=none district=aterro tod=night cam=track chase=hero_coupe,viuva_negra,police_sedan,police_sedan at=622 speed=130]
[logo: Brasil Blast | bars=2]
[panels: bars=3 mus=drop]
[close: lado t=0]
[panel: heli t=0 r=0,0,100,50 main=1 district=aterro tod=night cam=heli chase=hero_coupe,viuva_negra,police_sedan,police_sedan at=700 speed=125 cabin=1 driver=chico]
[panel: capo t=1 r=0,50,50,50 with=heli cam=bumper fov=42]
[panel: volante t=2 r=50,50,50,50 with=heli cam=passenger fov=34 aim=0.63]
[credit: Escrito e dirigido por | Daniel Monastero | t=3 bars=2 pos=tl]
[move: volante t=11 r=0,0,100,100 d=1]
[panels: bars=1 mus=drop]
[hold: volante t=0]
[close: heli t=0]
[close: capo t=0]
[name: Chico Ventania. | in=volante t=0 d=4 pos=br]
[panels: bars=2 mus=groove]
[close: all t=0]
[panel: baile t=0 r=0,0,100,100 open=none district=lapa tod=night cam=passby chase=hero_coupe,viuva_negra,police_sedan,police_sedan at=520 speed=120 people=mestre_surdo park=truck:#1a1a1c prop=paredao pass=0.4 acts=mestre_surdo:dance]
[panel: surdo2 t=7 r=0,0,100,100 open=none with=baile cam=portrait who=mestre_surdo dist=2.3 deg=-15 eye=1.2 look=1.5 lens=60 key=1]
[panels: bars=1 mus=card]
[hold: surdo2 t=0]
[close: baile t=0]
[name: Trovão Black. | in=surdo2 t=0 d=4]
[panels: bars=1 mus=cerco]
[close: surdo2 t=0]
[panel: px t=0 r=0,25,100,50 district=porto tod=night cam=track chase=hero_coupe,viuva_negra,police_sedan,police_sedan,police_sedan at=900 speed=125 on=2 fov=24]
[panels: bars=2 mus=card]
[close: px t=0]
[panel: sousa t=0 r=0,0,100,100 open=none district=porto tod=night at=640 cars=blindado people=major_sousa cam=portrait dist=2.4 deg=15 eye=1.35 look=1.5 lens=85]
[hold: sousa t=1.5]
[name: Este é o Major Sousa. | Segunda Seção do Comando Militar do Leste. | in=sousa t=2 d=6]
[panels: bars=3 mus=drop]
[close: sousa t=0]
[panel: negra t=0 r=0,0,100,33.3 with=tras cam=track on=1 fov=20]
[panel: tras t=1 r=0,33.3,100,33.4 main=1 district=aterro tod=night cam=bumper chase=hero_coupe,viuva_negra,police_sedan,police_sedan at=1000 speed=125 fov=26 cabin=1 driver=chico]
[panel: chico2 t=2 r=0,66.7,100,33.3 with=tras cam=passenger fov=30 aim=0.60]
[credit: Com | Iolanda Prates e Nelson Bastos | t=4 bars=1.5 pos=tr]
[close: tras t=10]
[panel: cabine t=10 r=0,33.3,100,33.4 main=1 with=tras cam=cockpit]

# 5. A entrega (1:14): a cabine vira o jogo
[panels: bars=3 mus=drop]
[close: negra t=0.5]
[close: chico2 t=0.5]
[move: cabine t=0 r=0,0,100,100 d=1.5]
Chico Ventania: Até o túnel ninguém me pega. Pé na tábua, Ventania.
[letterbox: off]

# ================================================================ três semanas depois: a oficina, a Lia, a conta

=== abertura_oficina
on: new_career
replaces: abertura_tres_semanas
title: Madureira, três semanas depois
note: Cidade de Deus (o narrador se apresenta pelo que não é). Gone in 60 Seconds (a crew aparece pela oficina: Seu Dito, a Lia na solda). Comédia de gêmeos: quem conhece nunca confunde.
note: Encenação (revisão de 2026-12-08): o túnel é a ferida (Akira), só motor, sem trilha; corte seco pra Madureira ao meio-dia ("Juca, quebrado, de dia"); a máscara da Lia levanta em close; o resto em cobertura (master e planos de quem fala).
[shot: stage district=aterro tod=night at=-84 cam=behind move=zoom lens=35 zoom=90 time=5 focus=1 cars=hero_coupe,sedan:#0e0e10 block=1]
[sfx: tyre_chirp]
> Na boca do túnel, uma viatura sem placa fechou a pista. Ninguém viu o Chico sair do carro. Ninguém viu ele de novo.
[shot: stage district=oficina tod=noon cam=insert on=holes cars=hero_coupe wear=0.9 people=seu_dito,juca,lia]
[music: preciso_me_encontrar]
> Três semanas depois, o fastback laranja voltou pro ferro-velho do Seu Dito todo furado de bala. Quem foi buscar foi o irmão gêmeo.
[shot: stage district=oficina tod=noon cam=wide move=push cars=hero_coupe wear=0.9 people=seu_dito,juca,lia]
Seu Dito: Tu tá mais gordo que ele, Juca. E penteia o cabelo pro lado errado. Ninguém que conhece o Chico ia te confundir.
Juca: A polícia diz que ele fugiu.
Seu Dito: A polícia diz muita coisa. Essa rua não acredita em nenhuma.
Seu Dito: Voltou pelado: sem foguete, sem mina, lataria uma peneira. O que prestava, os homens do Major arrancaram.
[sfx: scrape]
[camera: cam=insert on=mask who=lia]
> Debaixo do carro, uma máscara de solda levanta.
Lia: A metralhadora do capô ficou. Ninguém achou o parafuso escondido. Eu achei.
Juca: E tu é...?
Lia: A que conserta o que o teu irmão quebrava. Lia. Chave-de-Boca, se tu me irritar.
Seu Dito: E o teu irmão me deixou três meses de oficina na pendura. Agora a conta é tua. Parcela a cada três dias.
Seu Dito: O telefone dessa oficina não para. Faz uns biscates, paga a conta e, quem sabe, descobre onde o Chico se meteu.
Lia: E não me traz o carro desse jeito de novo.

# ================================================================ o cold open no rádio, com o Major

=== prologo_chico_r_backup_major
on: job_event prologo_chico backup
kind: radio
replaces: prologo_chico_r_backup
Rádio PX: QAP, todas as viaturas. Ordem do Major: fechem o fastback laranja antes do túnel. QSL?

=== prologo_chico_r_block_major
on: job_event prologo_chico block
kind: radio
replaces: prologo_chico_r_block
Chico Ventania: Viatura sem placa na boca do túnel... isso não é polícia, é gente do Major. Irmão, se tu ouvir isso...

=== prologo_chico_r_lose_major
on: job_event prologo_chico lose
kind: radio
replaces: prologo_chico_r_lose
Rádio PX: Elemento contido. A lata vai pro ferro-velho, o motorista vai pro Major. QTA, central.

# ================================================================ a conta do Seu Dito

=== conta_zerada_major
on: debt_paid
kind: phone
replaces: conta_zerada
note: Seu Dito fecha a conta e devolve a pergunta que importa.
Seu Dito: Conta zerada, papo firme. Quem diria, o gêmeo gordinho do Ventania honra o nome.
Seu Dito: Agora vai ver o que o Major fez com teu irmão. E não me traz o carro desse jeito, que a Lia já reclamou.
