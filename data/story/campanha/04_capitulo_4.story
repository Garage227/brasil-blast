# Capítulo 4 — O Major
# Convertido de data/missions/*.tres: intro (job_accept), outro (job_won) e rádio de cada trampo.
# Formato: docs/STORY_FORMAT.md. Valide com: godot --headless res://tools/story_check.tscn

# ---------------------------------------------------------------- Resgate no Posto Seis (aterro_ultima_fuga)

=== aterro_ultima_fuga_intro
on: job_accept aterro_ultima_fuga
kind: scene
title: Resgate no Posto Seis
Chico Ventania: Tu demorou, irmão. E pegou meu carro sem pedir.
Chico Ventania: Pisa. Eles vão fechar a Atlântica inteira. Eu seguro o caderno, tu segura o volante.
Rádio PX: Todas as unidades: fuga do Posto Seis, fastback, dois ocupantes. Autorizado o uso de força.

=== aterro_ultima_fuga_outro
on: job_won aterro_ultima_fuga
kind: scene
Chico Ventania: Limpo. Nunca vi ninguém dirigir assim. Nem eu.
Dona Zezé: A gráfica do jornal fica em Niterói. Se o caderno atravessar a ponte, amanhã cedo o nome do Major sai na primeira página.
Rádio PX: Gavião Um decolando do Santos Dumont. Alvo: fastback laranja, dois ocupantes.

=== aterro_ultima_fuga_r_start
on: job_start aterro_ultima_fuga
kind: radio
note: início
Chico Ventania: Vai, vai, vai!

=== aterro_ultima_fuga_r_backup
on: job_event aterro_ultima_fuga backup
kind: radio
note: reforço chegou
Rádio PX: QRV, mais duas unidades a caminho da Atlântica!

=== aterro_ultima_fuga_r_heat_down
on: job_event aterro_ultima_fuga heat_down
kind: radio
note: calor baixou
Chico Ventania: Esses comeram poeira. Continua.

=== aterro_ultima_fuga_r_half
on: job_event aterro_ultima_fuga half
kind: radio
note: metade do caminho
Chico Ventania: Metade de Copacabana. O túnel tá logo ali.

=== aterro_ultima_fuga_r_win
on: job_event aterro_ultima_fuga win
kind: radio
note: venceu
Chico Ventania: Túnel! Tá todo mundo pra trás!

=== aterro_ultima_fuga_r_lose
on: job_event aterro_ultima_fuga lose
kind: radio
note: perdeu
Rádio PX: Fastback contido. Os dois ocupantes detidos.

# ---------------------------------------------------------------- O Gavião do Major (ponte_gaviao)

=== ponte_gaviao_intro
on: job_accept ponte_gaviao
kind: scene
title: O Gavião do Major
Chico Ventania: Escuta isso. Pá, pá, pá, pá. É o Gavião dele. Um helicóptero do tempo da guerra, com metralhadora na porta.
Juca: E eu vou fazer o quê, jogar pedra?
Chico Ventania: Ele precisa parar no ar pra mirar. Quando ele parar na tua frente, tu levanta o cano e esvazia. E se ele subir longe e mergulhar, sai da pista: é foguete.
Dona Zezé: Na ponte não tem prédio, nem túnel, nem esconderijo. Só vocês e ele.

=== ponte_gaviao_outro
on: job_won ponte_gaviao
kind: scene
> O Gavião do Major caiu no meio da ponte e queimou até o fim da tarde. A gráfica rodou o caderno inteiro.
Rádio PX: Aqui é o Major, em canal aberto. Ventania: Aterro, pôr do sol. Só nós dois. Sem regra.
Chico Ventania: Ele perdeu o helicóptero e o jornal. Só sobrou o carro preto e o orgulho.

=== ponte_gaviao_r_start
on: job_start ponte_gaviao
kind: radio
note: início
Chico Ventania: Lá vem ele, por trás! Segura a pista.

=== ponte_gaviao_r_heli_hover
on: job_event ponte_gaviao heli_hover
kind: radio
note: helicóptero parou
Chico Ventania: Parou na frente! Agora, agora!

=== ponte_gaviao_r_heli_rockets
on: job_event ponte_gaviao heli_rockets
kind: radio
note: helicóptero vai mergulhar
Chico Ventania: Subiu longe... vai mergulhar! Muda de faixa!

=== ponte_gaviao_r_heli_phase2
on: job_event ponte_gaviao heli_phase2
kind: radio
note: helicóptero fase 2
Rádio PX: Gavião Um, autorizado o uso de foguetes.

=== ponte_gaviao_r_heli_phase3
on: job_event ponte_gaviao heli_phase3
kind: radio
note: helicóptero fase 3
Chico Ventania: Tá soltando fumaça! Mais um pouco!

=== ponte_gaviao_r_heli_down
on: job_event ponte_gaviao heli_down
kind: radio
note: helicóptero caiu
Chico Ventania: CAIU! O Gavião caiu!

=== ponte_gaviao_r_half
on: job_event ponte_gaviao half
kind: radio
note: metade do caminho
Dona Zezé: Vão central. Niterói já aparece.

=== ponte_gaviao_r_win
on: job_event ponte_gaviao win
kind: radio
note: venceu
Chico Ventania: A ponte é nossa, irmão.

=== ponte_gaviao_r_lose
on: job_event ponte_gaviao lose
kind: radio
note: perdeu
Rádio PX: Gavião Um acompanhando o fastback até Niterói. Unidades em terra, aguardem.

# ---------------------------------------------------------------- O Major (final_coronel)

=== final_coronel_intro
on: job_accept final_coronel
kind: scene
title: O Major
O Major: Tu me custou o comboio, o caderno e o preso. Agora vai me custar o resto da tua vida curta.
O Major: Aterro, do Monumento ao túnel. Com arma. Quem chegar inteiro fica com a cidade.
Chico Ventania: O carro preto dele é blindado e tem óleo na traseira. Não cola atrás dele. Ataca do lado e pela frente.
Seu Dito: Eu te dei tudo que essa oficina tem, garoto. Agora é contigo.

=== final_coronel_outro
on: job_won final_coronel
kind: scene
> O fastback preto do Major queimou na entrada do túnel. O jornal da manhã trouxe o caderno inteiro, nome por nome.
Chico Ventania: A oficina é tua agora, irmão. Eu volto a correr. Tu ficou bom demais nisso.
Seu Dito: E o telefone não para de tocar. Vai atender ou não vai?

=== final_coronel_r_start
on: job_start final_coronel
kind: radio
note: início
Major: Reza, moleque.

=== final_coronel_r_go
on: job_event final_coronel go
kind: radio
note: largada
Major: Agora!

=== final_coronel_r_half
on: job_event final_coronel half
kind: radio
note: metade do caminho
Major: Ainda tem muito Aterro pra tu morrer.

=== final_coronel_r_win
on: job_event final_coronel win
kind: radio
note: venceu
Major: ...O Rio é teu.

=== final_coronel_r_lose
on: job_event final_coronel lose
kind: radio
note: perdeu
Major: Ninguém ganha do Major.

