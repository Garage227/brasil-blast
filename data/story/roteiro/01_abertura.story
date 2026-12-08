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
note: Créditos de mentira (Daniel 2026-12-08, no espírito dos trailers "honestos"): placeholders, o Daniel reescreve. Um por plano, no canto longe de rosto e do carro.
note: Montagem v2 (2026-12-08): perseguição de verdade, cortada no compasso da trilha "abertura" (120 bpm, 1 compasso = 2 s). Bullitt (câmera de lado, no para-choque), Vanishing Point (helicóptero), Drive e Baby Driver (passagem com chicote, câmera de lado, cockpit), Cidade de Deus (congela e apresenta). bars= é a duração de cada plano; tools/make_music.py lê esta lista e escreve a trilha em cima dela.
[cine: bpm=120 prebuild=aterro:night:clear:hero_coupe,lapa:night,porto:night]
[letterbox: on]
[music: abertura]
[shot: stage district=aterro tod=night cam=heli chase=hero_coupe,viuva_negra,police_sedan,police_sedan at=200 speed=125 bars=4 mus=intro]
[credit: Estrelando | Um carro que juridicamente não é um Opala | bars=4 pos=tl]
> Rio de Janeiro, 1974. Asfalto novo, ponte nova, túnel novo. E cada pedaço de rua com dono.
[shot: stage district=aterro tod=night cam=ground chase=hero_coupe,viuva_negra,police_sedan,police_sedan at=420 speed=130 bars=1 mus=intro]
[credit: E | Asfalto novo. Ainda sem buraco. Por enquanto. | bars=1 pos=tr]
[shot: stage district=aterro tod=night cam=bumper chase=hero_coupe,viuva_negra,police_sedan,police_sedan at=560 speed=130 bars=1 mus=intro]
[credit: Com | A polícia, em hora extra que ninguém vai pagar | bars=1 pos=tl]
[shot: stage district=aterro tod=night cam=track chase=hero_coupe,viuva_negra,police_sedan,police_sedan at=700 speed=130 bars=2 mus=hit]
[logo: Brasil Blast | bars=2]
[shot: stage district=lapa tod=night cam=across chase=hero_coupe,viuva_negra,police_sedan at=250 speed=115 people=bigode park=sedan:#1e8a4a,wagon:#e0609a prop=banca pass=0.3 bars=3]
[credit: Participação especial | Um bigode, com um homem atrás | bars=2 pos=tr]
Juca: O bicho é do Bigode. Ele paga por cabeça e nunca esquece um rosto. O que é um problema pra quem tem um gêmeo.
[freeze]
[card: O Bigode. | bars=1]
[shot: stage district=lapa tod=night cam=passby chase=hero_coupe,viuva_negra,police_sedan at=520 speed=120 people=mestre_surdo park=truck:#1a1a1c prop=paredao pass=0.35 bars=3]
[credit: Trilha sonora | Um paredão que a prefeitura registra como trovoada | bars=2 pos=tr]
Juca: O sábado é do Trovão Black. Quando a equipe liga as caixas de som, a Lapa inteira treme e a polícia finge que é trovoada.
[freeze]
[card: Trovão Black. | bars=1]
[shot: stage district=porto tod=night cam=track chase=hero_coupe,viuva_negra,police_sedan,police_sedan,police_sedan at=300 speed=125 on=2 bars=2]
[credit: Elenco de apoio | Viaturas sem placa, sem nome e sem recibo | bars=2 pos=tl]
Juca: A madrugada é da Rádio PX. Cana de farda e cana sem placa. As sem placa são as que tu tem que temer.
[shot: stage district=porto tod=night cam=heli chase=hero_coupe,viuva_negra,police_sedan,police_sedan,police_sedan at=500 speed=125 bars=1]
[credit: Figurino | Tergal. Muito tergal. | bars=1 pos=tl]
[shot: stage district=porto tod=night cam=across chase=hero_coupe,viuva_negra,police_sedan,police_sedan at=800 speed=120 people=major_sousa park=blindado pass=0.3 bars=2 mus=break]
[credit: Cenas de nudez | Só a lataria, depois do tiroteio | bars=2 pos=tl]
Juca: E o resto é do Major. Ninguém nunca viu ele gritar. Ninguém nunca viu ele perder.
[shot: stage district=porto tod=night cam=single who=major_sousa lens=85 at=800 cars=blindado people=major_sousa bars=1]
[freeze]
[card: Este é o Major Sousa. | Segunda Seção do Comando Militar do Leste. Prende a muamba do porto de manhã e revende de noite. A Viúva Negra é o único carro preto que a polícia não para. | who=major_sousa | bars=3]
[shot: stage district=aterro tod=night cam=bumper chase=hero_coupe,viuva_negra,police_sedan at=900 speed=125 bars=3]
[credit: E | O gêmeo bonito (o outro é você) | bars=2 pos=tr]
Juca: E esse aí é o meu irmão. Chico Ventania. Na rua ele era uma brasa. Em casa ele era o que comia primeiro.
[freeze]
[card: Chico Ventania. | bars=1]
[shot: stage district=aterro tod=night cam=cockpit chase=hero_coupe,viuva_negra,police_sedan at=1100 speed=125 bars=3 mus=drop]
[credit: Consultoria de segurança | Ninguém. Dá pra ver. | bars=3 pos=tr]
Chico Ventania: Motor envenenado, blindagem, foguete e mina. Ganhei o pega do Major, e o homem não paga aposta: manda buscar.
[shot: stage district=aterro tod=night cam=chase chase=hero_coupe,viuva_negra,police_sedan at=1300 speed=135 bars=2 mus=drop]
[credit: Baseado em | Fatos que a Censura garante que não aconteceram | bars=2 pos=tl]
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
[sfx: tyre_squeal]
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
