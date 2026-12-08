# ROTEIRO DE TRABALHO v0.2 — Capítulo 1, O Ventania (rascunho)
# Referências: Cidade de Deus (o narrador e os freeze-frames já estão em arco/), Gone in 60 Seconds
# (a crew na oficina, a Lia), pornochanchada (a confusão dos gêmeos, sempre por acaso, nunca disfarce),
# Vanishing Point (o DJ começa a seguir o laranjinha pelo scanner).

# ================================================================ Peruas do contrabando: o carimbo

=== aterro_intercept_outro_major
on: job_won aterro_intercept
replaces: aterro_intercept_outro
note: Primeira vez que o nome do Major aparece com patente e seção. O Agente Secreto: o vilão é um cargo, uma sala, uma pasta.
[shot: stage district=porto tod=dusk cam=low move=push at=640 cars=hero_coupe,wagon burn=wagon people=seu_dito,ademar,juca]
[camera: cam=insert on=crates]
Seu Dito: Olha o carimbo nesses caixotes. "Delegacia do Porto". Mercadoria apreendida que nunca chegou no depósito.
Ademar: Coisa do Major Sousa. Segunda Seção, Comando Militar do Leste. Gente que não sai em foto.
Ademar: Ele prende a muamba de manhã, carimba, e revende de noite. Pra mim, inclusive. O Chico sabia disso.
Juca: E tu compra do homem que sumiu com meu irmão?
Ademar: Eu compro de quem vende, meu chapa. Agora tu também vende. Isso é malandragem, não é pecado. Bem-vindo ao Rio.
Ademar: Se tu quer saber do Chico, começa pelo Tião Cromado. Ele correu com o Chico na última noite.

# ================================================================ Pega com o Tião: o que ele viu

=== aterro_pega_outro_major
on: job_won aterro_pega
replaces: aterro_pega_outro
note: Tião é o alívio cômico que sabe mais do que parece. A primeira pista: o Chico ganhou do Major e isso não se faz.
[shot: stage district=aterro tod=dusk cam=side move=pan at=3900 cars=hero_coupe,cometa_gt people=tiao,juca]
[camera: cam=insert on=keys from=tiao to=juca]
Tião Cromado: Tá limpo, tá limpo, bicho. O carro é teu. Mas escuta: o Chico não fugiu.
Tião Cromado: Naquela noite ele correu com a Viúva Negra, o carro do Major. E deixou ele comendo poeira, buzinando.
[camera: cam=insert on=car car=1 move=push]
Tião Cromado: Ninguém ganha do Major na frente dos outros. Na saída do túnel, viatura sem placa. Fim.
Juca: E tu fez o quê?
Tião Cromado (envergonhado): Eu fui pro boteco chorar. É o que eu faço.
Tião Cromado: Quem sabe o resto é a Dona Zezé, lá em Santa Teresa. O Chico levava umas coisas pra ela.

# ================================================================ derrotas (debrief)

=== prologo_entrega_perdeu
on: job_lost prologo_entrega
kind: scene
once: no
Seu Dito: O Ademar fechou a porta na tua cara? O Chico fazia esse trecho comendo pastel.

=== aterro_intercept_perdeu
on: job_lost aterro_intercept
kind: scene
once: no
Ademar: As peruas chegaram no túnel e o uísque chegou no Major. Amanhã ele vende pra mim. Obrigado por nada.

=== aterro_pega_perdeu
on: job_lost aterro_pega
kind: scene
once: no
Tião Cromado: Volta quando tiver motor, barbeiro. E cabelo de piloto.

# ================================================================ a oficina: a Lia arma o carro (Gone in 60 Seconds)

=== oficina_lia_armas
on: hub
if: done:aterro_intercept !done:aterro_pega
title: O ferro-velho, de tarde
note: Gone in 60 Seconds: a crew se mostra pelo ofício. A Lia é a mão que arma o carro. Os carros têm nome de mulher; a Viúva Negra é a "Eleanor" do jogo.
[shot: stage district=oficina tod=noon cam=close move=push cars=hero_coupe wear=0.2 people=lia,juca]
[music: oficina]
[sfx: scrape]
[camera: cam=insert on=gun]
Lia: O teu irmão dava nome de mulher pra tudo. A metralhadora do capô é a Neusa. A mina é a Dalva.
Juca: E o carro?
Lia: O carro é o Ventania. Carro é homem, que é pra apanhar.
Lia: Tem um carro que ele nunca conseguiu tocar: a Viúva Negra, o fastback blindado do Major. Chapa por todo lado.
Lia: O Chico dizia que ela tem um ponto cego. Nunca me disse qual. Morria de medo de eu contar pro Seu Dito.
Juca: Por quê?
Lia: Porque o Seu Dito aposta. E perde.

# ================================================================ os gêmeos: o jornaleiro (pornochanchada)

=== gemeos_jornaleiro
on: hub
if: done:prologo_entrega !done:lapa_getaway
title: Banca da esquina
note: Comédia dos gêmeos. Quem vê pouco confunde; o Juca aproveita, nunca se disfarça. O recado da vedete volta no capítulo 2.
[shot: stage district=lapa tod=noon cam=insert on=banca at=520 people=jornaleiro,juca]
[camera: cam=close move=push]
Jornaleiro: Seu Chico! Voltou! Engordou, hein? O senhor tá comendo bem lá onde o senhor tava.
Juca: ...
Jornaleiro: A revista do senhor tá guardada. A de mulher pelada e a de carro. E a Marlene, do teatro, deixou recado.
Jornaleiro: Domingo, Cinema Íris, sessão das duas. Disse que o senhor sabe a poltrona.
? Pegar as revistas e ir pro cinema. -> foi
? "Eu sou o Juca, rapaz." -> corrigiu
[label: foi]
Juca: Guarda o troco, garoto.
[set: marlene_cinema]
> No domingo, na poltrona de sempre, a Marlene levou três minutos de filme pra perceber. E mais três pra decidir que não ligava.
[end]
[label: corrigiu]
Juca: Eu sou o Juca. O irmão.
Jornaleiro: O gordinho? Ih. Então a revista de mulher pelada também é do senhor? Pode levar, ninguém vai buscar mesmo.

# ================================================================ o DJ começa a seguir o laranjinha (Vanishing Point)

=== dj_laranjinha
on: tier 2
kind: dj
station: suingue
note: Vanishing Point: o DJ cego que guia o Kowalski pelo rádio. Aqui o Zé Agulha ouve o scanner e começa a torcer. O nome vem só no capítulo 3 (arco/dj_nome_no_ar).
Zé Agulha: Alô, alô, rapaziada! Suingue noventa e quatro e um. A escuta da polícia fala de um fastback laranja que deixou o Tião Cromado comendo poeira no Aterro.
Zé Agulha: Laranja, seis cilindros, faz curva de lado. Eu conheço esse carro. Ou conhecia.
Zé Agulha: Laranjinha, se for tu, essa é tua. É uma brasa, mora!
[music: alquimistas]
