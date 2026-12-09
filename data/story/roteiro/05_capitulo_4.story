# ROTEIRO DE TRABALHO v0.2 — Capítulo 4, O Major (rascunho)
# Referências: O Agente Secreto (paranoia, grampo, o Fusca bege na esquina), Akira (a ponte à noite,
# cor e velocidade), Fury Road (o vilão em pessoa, o ritual antes da guerra, o carro preto como
# ícone), Bacurau (o subúrbio inteiro vem junto), Vanishing Point (o DJ guia o final pelo rádio).
# O final decidido (receita de bolo + morte do Chico + "Essa vai pros dois") segue o arco v0.1.

=== cap4_cartao_major
on: chapter 4
replaces: cap4_cartao
title: Capítulo 4 — O Major
[shot: stage district=copacabana tod=night at=700 cam=sky move=rise cars=hero_coupe,patrol,patrol]
[music: canto_ossanha]
Rádio PX: QTC, todas as unidades, ordem do Major: o fastback laranja não sai de Copacabana esta noite.
Juca: Ele tá ali dentro. Meu irmão tá ali dentro.

# ================================================================ Resgate no Posto Seis: a confusão salva

=== aterro_ultima_fuga_outro_major
on: job_won aterro_ultima_fuga
replaces: aterro_ultima_fuga_outro
Chico Ventania: Limpo. Nunca vi ninguém dirigir assim. Nem eu.
Dona Zezé: A gráfica do jornal fica em Niterói. Se o caderno atravessar a ponte, amanhã cedo o nome do Major sai na primeira página.
Rádio PX: Gavião do Major decolando do Santos Dumont. Alvo: fastback laranja, dois elementos. QSL.

=== aterro_ultima_fuga_perdeu
on: job_lost aterro_ultima_fuga
kind: scene
once: no
Rádio PX: Fastback contido em Copacabana. Os dois ocupantes detidos. Ordem do Major: não separar. Ele quer ver os dois juntos.

# ================================================================ a noite antes da ponte: paranoia (O Agente Secreto)

=== paranoia_oficina_major
on: hub
replaces: paranoia_oficina
if: done:aterro_ultima_fuga !done:ponte_gaviao
title: Madureira, de noite
note: O Agente Secreto: o medo não tem tiro. Tem clique no telefone, rádio que sai do ar, um Fusca bege que não sai da esquina. O Chico esconde a tosse.
[shot: heads left=juca right=chico]
[music: stop]
[sfx: radio_static]
> O telefone da oficina faz um clique antes de dar linha. Faz isso desde ontem.
Chico Ventania (fraco): Grampo. Sujou. E é coisa de amador. O Major nem esconde mais.
Lia: Tem um Fusca bege na esquina desde as seis. Dois tiras dentro, lendo o mesmo jornal.
Juca: O Zé Agulha saiu do ar no meio da vinheta. Ninguém sabe dele.
Seu Dito: E a vizinha da frente não tira o olho daqui. Trinta anos que ela não me dá bom dia.
Sônia Faísca: Ninguém dorme em casa hoje. Ninguém fala o nome do Major no telefone. Nem pra xingar.
Chico Ventania: Amanhã a gente atravessa a ponte com o caderno. Depois disso, que grampeiem a cidade inteira.
[if: major_desafiado -> liga]
[end]
[label: liga]
[ring]
> O telefone toca. A Lia atende. Ninguém fala. Do outro lado, uma máquina de escrever.

# ================================================================ O Gavião do Major

=== ponte_gaviao_perdeu
on: job_lost ponte_gaviao
kind: scene
once: no
Rádio PX: Gavião acompanhando o fastback até Niterói. A gráfica foi fechada. Ordem do Major.

# ================================================================ O Major: o ritual antes do pega

=== final_major_intro
on: job_accept final_coronel
replaces: final_coronel_intro
title: O Major
note: Fury Road (o vilão em pessoa, uniforme, o carro preto como altar) + O Agente Secreto (nunca levanta a voz). Primeira vez que o Major aparece de corpo inteiro.
[shot: stage district=aterro tod=dusk weather=rain at=120 cam=front move=pull cars=viuva_negra people=major_sousa]
[music: chefe]
> O Major Sousa chega de terno de tergal e óculos grossos, cigarro aceso, como quem vai a um casamento. A Viúva Negra atrás dele, pingando chuva.
Major Sousa: O senhor me custou um comboio, um caderno, um helicóptero e um preso. Eu não guardo rancor, senhor. Guardo recibo.
Major Sousa: Do Monumento ao túnel. Com arma. Se o senhor ganhar, a cidade esquece o meu nome. Se eu ganhar, esquece o de vocês dois.
[shot: heads left=juca right=chico]
Chico Ventania (fraco): A Viúva é blindada e solta óleo na traseira. Não cola atrás dela. Ataca do lado e pela frente.
Seu Dito: Eu te dei tudo que essa oficina tem, garoto. Agora é contigo.

# ================================================================ o pega final no rádio

=== final_major_r_start
on: job_start final_coronel
kind: radio
replaces: final_coronel_r_start
Major Sousa: Pode rezar, rapaz. Eu espero.

=== final_major_r_go
on: job_event final_coronel go
kind: radio
replaces: final_coronel_r_go
Major Sousa: Agora.

=== final_major_r_half
on: job_event final_coronel half
kind: radio
replaces: final_coronel_r_half
Major Sousa: Ainda tem muito Aterro, senhor Juca. Ou é o senhor Chico? Tanto faz. Eu levo os dois.

=== final_major_r_win
on: job_event final_coronel win
kind: radio
replaces: final_coronel_r_win
Major Sousa: ...Anotado.

=== final_major_r_lose
on: job_event final_coronel lose
kind: radio
replaces: final_coronel_r_lose
Major Sousa: Negativo. Ninguém ganha do Major. Arquivem.

=== final_dj_no_ar
on: job_event final_coronel half
kind: dj
station: suingue
note: Vanishing Point: o DJ volta do sumiço e narra o final ao vivo. O Zé Agulha tinha saído do ar no capítulo 4 (paranoia).
Zé Agulha: Voltei, Rio. Me tiraram do ar, mas esqueceram que eu tenho um transmissor no banheiro.
Zé Agulha: O Ventania tá no Aterro com o carro preto do Major colado. Quem tiver janela pro Aterro, acende a luz.
[music: mandamentos_black]

=== final_coronel_perdeu
on: job_lost final_coronel
kind: scene
once: no
Seu Dito: A Viúva passou. Levanta, lava o rosto, e volta lá. O Major não vai embora sozinho.

# ================================================================ o final: receita de bolo + a morte do Chico

=== epilogo_telefone
on: career_end
kind: scene
title: Madureira, uma semana depois
note: A lenda vale pros dois (Daniel, 2026-12-05). Quem liga não sabe qual gêmeo atende; o Juca deixa a dúvida viver. Abre o jogo livre depois da campanha.
[shot: heads left=juca right=seu_dito]
[music: oficina]
[ring]
Seu Dito: Oficina. ...É. Ele mesmo. Um minuto.
Seu Dito: Tão perguntando se é o Chico ou o Juca.
Juca: Fala que é o Ventania.
Seu Dito: É o Ventania. ...Sim senhor. Amanhã cedo. Avenida Brasil.
Lia: Tem serviço?
Seu Dito: Sempre tem serviço. Esse telefone não para.
[hangup]

# ================================================================ trampos extras do capítulo (desfechos curtos)

=== lapa_blindados_outro
on: job_won lapa_blindados
Ademar: Os dois blindados foram pro ferro-velho na Avenida Brasil. Agora o Major vai ter que aparecer pessoalmente. Era isso que tu queria, né?

=== ponte_comboio_outro
on: job_won ponte_comboio
Sônia Faísca: O arsenal do Major não chegou em Niterói. Chegou no fundo da baía. Os peixes agora têm metralhadora.

=== copa_reveillon_outro
on: job_won copa_reveillon
if: done:aterro_ultima_fuga
note: Akira: luz, multidão e velocidade. Os fogos de Copacabana aqui são um show particular (o espetáculo grande só começou em 1987; a linha do tempo é ficção).
Chico Ventania: Feliz ano novo, irmão. Meio milhão de gente de branco e ninguém viu a gente passar.
Juca: Viram. Só não sabiam qual dos dois.

=== copa_reveillon_outro_sem_chico
on: job_won copa_reveillon
if: !done:aterro_ultima_fuga
Sônia Faísca: Feliz ano novo, Juca. A última remessa do Major virou fogos de artifício. Ano que vem, o Chico vê os de verdade.
