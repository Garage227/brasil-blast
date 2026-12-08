# ROTEIRO DE TRABALHO v0.2 — Capítulo 3, O Porto (rascunho)
# Referências: O Agente Secreto (o telefonema educado do Major), Fury Road (os comboios do vilão
# como procissão; o cofre sobre rodas), Vanishing Point (o nome no ar: arco/dj_nome_no_ar),
# Cidade de Deus (freeze-frame do Marcão: arco/rival_marcao).

=== radio_major_lembra
on: job_start aterro_pega_marcao
kind: radio
if: major_desafiado
Rádio PX: QTC pro fastback laranja, recado do Major: ele continua ligando.
Juca: Que ligue. Hoje eu não tô em casa.

# ================================================================ Pega com o Marcão

=== aterro_pega_marcao_intro_major
on: job_accept aterro_pega_marcao
replaces: aterro_pega_marcao_intro
title: Pega com o Marcão Turbo
Marcão Turbo: O Tião e a Sônia já dançaram, né? Que bonitinho. O Furacão V8 é outra conversa.
Marcão Turbo: Avenida Atlântica de ponta a ponta, sem tiro. Se tu ganhar, eu te conto onde o Major guarda o teu irmãozinho.
Marcão Turbo: Se perder, o Major me dá a tua carcaça de presente de Natal.
Seu Dito: Retas longas, motor grande. Ele vai sumir na tua frente. Ganha dele nas curvas e na saída delas.

=== aterro_noturno_perdeu
on: job_lost aterro_noturno
kind: scene
once: no
Ademar: O cofre passou. Amanhã a gente conversa. Hoje eu tenho que fingir que não te conheço.

=== aterro_pega_marcao_perdeu
on: job_lost aterro_pega_marcao
kind: scene
once: no
Marcão Turbo: Vai treinar no estacionamento do Maracanã, moleque. Em dia sem jogo.

# ================================================================ trampos extras do capítulo (desfechos curtos)

=== lapa_cerco_outro
on: job_won lapa_cerco
Dona Zezé: Desceu Santa Teresa com a mala e sem farda atrás. A rádio-patrulha ainda tá procurando o Chico no Largo dos Guimarães.

=== aterro_bondinho_outro
on: job_won aterro_bondinho
Sônia Faísca: O cofre da Urca afundou no Aterro e o bondinho nem balançou. Página quarenta e dois do caderno: riscada.

=== porto_maracana_outro
on: job_won porto_maracana
note: Bacurau/Cidade de Deus: a cidade torce pelo laranjinha como torce no estádio.
Ademar: O envelope da bilheteria tá contigo e o Major tá sem troco. E o estádio inteiro gritando gol na hora que tu passou.
Juca: Gol de quem?
Ademar: Sei lá. O povo tava gritando pra ti.

=== porto_maua_outro
on: job_won porto_maua
Ademar: O uísque do navio não chegou no galpão. Chegou no meu boteco, na moita. O Major que se vire com cerveja.
