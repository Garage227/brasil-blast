# ROTEIRO DE TRABALHO v0.2 — Capítulo 3, O Porto (rascunho)
# Referências: O Agente Secreto (o telefonema educado do Major), Fury Road (os comboios do vilão
# como procissão; o cofre sobre rodas), Vanishing Point (o nome no ar: arco/dj_nome_no_ar),
# Cidade de Deus (freeze-frame do Marcão: arco/rival_marcao).

=== cap3_cartao_major
on: chapter 3
replaces: cap3_cartao
title: Capítulo 3 — O Porto
[shot: stage district=porto tod=dawn at=900 cam=low move=push cars=hero_coupe,besouro_turbo]
[music: som_sangue_raca]
Sônia: O caderno diz que o dinheiro do Major sai do porto de madrugada.
Juca: E a gente vai buscar.
Sônia: A gente, não. Eu planejo. Tu dirige.

=== aterro_noturno_intro_major
on: job_accept aterro_noturno
replaces: aterro_noturno_intro
title: O cofre sobre rodas
note: Fury Road: o comboio do vilão é uma procissão com ordem e liturgia. Quebrar a procissão é ofender o Major em público.
Sônia Faísca: Pelo caderno, o dinheiro do Major sai do porto às três e dez. Toda terça. Militar adora horário.
Ademar: Na frente vai um blindado com canhão lateral. Não fica do lado dele. Nunca.
Lia: Coloquei suporte pro canhão e pros foguetes. Se tu tiver. Se não tiver, reza.
Seu Dito: E traz o carro de volta. Pelo menos o volante.

=== aterro_noturno_outro_major
on: job_won aterro_noturno
replaces: aterro_noturno_outro
Rádio PX: ...repito, comboio perdido. Ordem do Major: o preso do galpão sete vai pra Copacabana. Agora.
Sônia Faísca: O preso é o Chico. Vão levar ele pro prédio do Major, na Atlântica.
Ademar: Quem dirige pro Major em Copacabana é o Marcão Turbo. E o Marcão nunca recusou um pega.

# ================================================================ o Major liga (O Agente Secreto)

=== major_telefone
on: hub
kind: phone
speaker: Major Sousa
if: done:aterro_noturno !done:aterro_pega_marcao
priority: 5
note: O Agente Secreto. A primeira vez que se ouve o Major: educado, sem pressa, sabe demais. Nunca grita. A ameaça é o detalhe doméstico. A escolha só muda o tom; a história segue igual.
[ring]
Major Sousa: Boa noite. É da oficina do senhor Benedito? Não precisa chamar ele. Eu queria falar com o irmão.
Major Sousa: O Juca, não é? O gêmeo. Nos arquivos o senhor aparece pouco. Funcionário de cartório, quatro anos. Nenhuma multa.
Major Sousa: O seu irmão está bem alimentado. Mais do que o senhor imagina. Ele fala muito do senhor.
Major Sousa: O caderno volta pra mim, o senhor volta pro cartório, e o Chico volta pra casa. Ninguém precisa sair no jornal.
? "E se eu não devolver?" -> desafia
? Desligar sem dizer nada. -> desliga
[label: desafia]
Juca: E se eu não devolver?
Major Sousa: Aí eu continuo ligando. O senhor ouviu o clique quando atendeu? Vai ouvir sempre.
[set: major_desafiado]
[hangup]
[end]
[label: desliga]
[hangup]
> O telefone toca de novo um minuto depois. Ninguém fala. Só se ouve alguém respirando, e uma máquina de escrever ao fundo.
[set: major_silencio]

=== radio_major_lembra
on: job_start aterro_pega_marcao
kind: radio
if: major_desafiado
Rádio PX: Recado do Major pro fastback laranja: ele continua ligando.
Juca: Que ligue. Hoje eu não tô em casa.

# ================================================================ Pega com o Marcão

=== aterro_pega_marcao_intro_major
on: job_accept aterro_pega_marcao
replaces: aterro_pega_marcao_intro
title: Pega com o Marcão Turbo
Marcão Turbo: O Tião e a Sônia já eram, né? Que bonitinho. O Furacão V8 é outra conversa.
Marcão Turbo: Avenida Atlântica de ponta a ponta, sem tiro. Se tu ganhar, eu te conto onde o Major guarda o teu irmãozinho.
Marcão Turbo: Se perder, o Major me dá a tua carcaça de presente de Natal.
Seu Dito: Retas longas, motor grande. Ele vai sumir na tua frente. Ganha dele nas curvas e na saída delas.

=== aterro_pega_marcao_outro_major
on: job_won aterro_pega_marcao
replaces: aterro_pega_marcao_outro
note: O Marcão entrega o Chico por orgulho ferido, não por bondade. Plante a mentira: ele não sabe que o Chico está ferido.
Marcão Turbo: Tá, tá. Palavra é palavra. O Chico tá na garagem do prédio do Major, no Posto Seis. Subsolo dois.
Marcão Turbo: Os guardas são recruta. Não conhecem o Chico de perto. Viram ele uma vez, de longe, sangrando.
Marcão Turbo: E presta atenção: o Major mandou a cidade inteira atrás de ti. Viatura, rádio-patrulha, barreira. Tudo.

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
Ademar: O uísque do navio não chegou no galpão. Chegou no meu bar. O Major que se vire com cerveja.
