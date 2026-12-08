# Capítulo 3 — O Porto
# Convertido de data/missions/*.tres: intro (job_accept), outro (job_won) e rádio de cada trampo.
# Formato: docs/STORY_FORMAT.md. Valide com: godot --headless res://tools/story_check.tscn

# ---------------------------------------------------------------- O cofre sobre rodas (aterro_noturno)

=== aterro_noturno_intro
on: job_accept aterro_noturno
kind: scene
title: O cofre sobre rodas
Sônia Faísca: Pelo caderno, o dinheiro do Major sai do porto de madrugada. Se o cofre sumir, os homens dele somem junto.
Ademar: Tem um blindado com canhão lateral na frente do comboio. Não fica do lado dele. Nunca.
Seu Dito: Coloquei suporte pro canhão e pros foguetes no teu carro, se tu tiver. Cada um pesa: carro pesado é carro lento.

=== aterro_noturno_outro
on: job_won aterro_noturno
kind: scene
Rádio PX: ...repito, comboio perdido. O Major quer o preso do galpão sete transferido pra Copacabana. Agora.
Sônia Faísca: O preso é o Chico. Vão levar ele pra casa do Major, na Atlântica.
Ademar: Quem dirige pro Major em Copacabana é o Marcão Turbo. E o Marcão nunca recusou um pega.

=== aterro_noturno_r_start
on: job_start aterro_noturno
kind: radio
note: início
Ademar: Tão de farol apagado. Procura o brilho da caçamba.

=== aterro_noturno_r_target_down
on: job_event aterro_noturno target_down
kind: radio
note: alvo destruído
Ademar: Uma a menos. Continua!

=== aterro_noturno_r_win
on: job_event aterro_noturno win
kind: radio
note: venceu
Ademar: Nenhuma vitrola chegou. Dançaram. Tá pago.

=== aterro_noturno_r_lose
on: job_event aterro_noturno lose
kind: radio
note: perdeu
Ademar: Passaram. Amanhã a gente conversa.

# ---------------------------------------------------------------- Pega com o Marcão Turbo (aterro_pega_marcao)

=== aterro_pega_marcao_intro
on: job_accept aterro_pega_marcao
kind: scene
title: Pega com o Marcão Turbo
Marcão Turbo: O Tião e a Sônia já eram, né? Que bonitinho. O Furacão V8 é outra conversa.
Marcão Turbo: Avenida Atlântica de ponta a ponta, sem tiro. Se tu ganhar, eu te conto onde o Major guarda o teu irmãozinho.
Seu Dito: Retas longas, motor grande. Ele vai sumir na tua frente. Ganha dele nas curvas e na saída delas.

=== aterro_pega_marcao_outro
on: job_won aterro_pega_marcao
kind: scene
Marcão Turbo: Tá, tá. Palavra é palavra. O Chico tá na garagem do prédio do Major, no Posto Seis.
Marcão Turbo: Mas presta atenção: o Major mandou a cidade inteira atrás de ti. Viatura, rádio-patrulha, barreira. Tudo.

=== aterro_pega_marcao_r_start
on: job_start aterro_pega_marcao
kind: radio
note: início
Marcão: Escuta esse ronco e já pode chorar.

=== aterro_pega_marcao_r_go
on: job_event aterro_pega_marcao go
kind: radio
note: largada
Marcão: Fogo!

=== aterro_pega_marcao_r_half
on: job_event aterro_pega_marcao half
kind: radio
note: metade do caminho
Marcão: Isso é motor envenenado, moleque!

=== aterro_pega_marcao_r_win
on: job_event aterro_pega_marcao win
kind: radio
note: venceu
Marcão: Leva. Mas eu volto com outro.

=== aterro_pega_marcao_r_lose
on: job_event aterro_pega_marcao lose
kind: radio
note: perdeu
Marcão: Vai treinar no estacionamento.

