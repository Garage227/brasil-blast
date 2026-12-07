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
Rádio PX: Todas as unidades, ordem do Major. O fastback laranja não sai de Copacabana esta noite.
Juca: Ele tá ali dentro. Meu irmão tá ali dentro.

# ================================================================ Resgate no Posto Seis: a confusão salva

=== aterro_ultima_fuga_intro_major
on: job_accept aterro_ultima_fuga
replaces: aterro_ultima_fuga_intro
title: Resgate no Posto Seis
note: A comédia dos gêmeos vira arma por acaso: o recruta viu o Chico de longe e acha que o preso fugiu e voltou. O Juca aproveita, não se disfarça. Depois, o reencontro (Central do Brasil, seco, sem abraço).
[shot: stage district=copacabana tod=dusk at=500 cam=low move=push cars=hero_coupe,patrol people=juca]
> Subsolo dois do prédio do Major. Um recruta de dezenove anos, um rádio de pilha e um molho de chaves.
Rádio PX: Ué. Como é que tu saiu da cela?
Juca: ...Esqueci minha escova de dentes.
> O recruta abre a grade pra ele entrar. Leva uns bons dez segundos pra perceber que tem dois.
[shot: heads left=juca right=chico]
Chico Ventania (fraco): Tu demorou, irmão. E engordou. E pegou meu carro sem pedir.
Juca: Tu sumiu sem avisar. Tamo quite.
Chico Ventania: Pisa. Eles vão fechar a Atlântica inteira. Eu seguro o caderno, tu segura o volante.
Rádio PX: Todas as unidades: fuga do Posto Seis, fastback, dois ocupantes iguais. Autorizado o uso de força.

=== aterro_ultima_fuga_outro_major
on: job_won aterro_ultima_fuga
replaces: aterro_ultima_fuga_outro
Chico Ventania: Limpo. Nunca vi ninguém dirigir assim. Nem eu.
Dona Zezé: A gráfica do jornal fica em Niterói. Se o caderno atravessar a ponte, amanhã cedo o nome do Major sai na primeira página.
Rádio PX: Gavião do Major decolando do Santos Dumont. Alvo: fastback laranja, dois ocupantes.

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
Chico Ventania (fraco): Grampo. Coisa de amador. O Major nem esconde mais.
Lia: Tem um Fusca bege na esquina desde as seis. Dois caras dentro, lendo o mesmo jornal.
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

=== ponte_gaviao_intro_major
on: job_accept ponte_gaviao
replaces: ponte_gaviao_intro
title: O Gavião do Major
note: Akira: a ponte como pista de luz; Fury Road: o inimigo vem do céu e a estrada não tem saída.
Chico Ventania: Escuta isso. Pá, pá, pá, pá. É o Gavião do Major. Helicóptero do tempo da guerra, com metralhadora na porta.
Juca: E eu vou fazer o quê, jogar pedra?
Chico Ventania: Ele precisa parar no ar pra mirar. Quando parar na tua frente, levanta o cano e esvazia. Se subir longe e mergulhar, sai da pista: é foguete.
Dona Zezé: Na ponte não tem prédio, nem túnel, nem esconderijo. Só vocês e ele.

=== ponte_gaviao_outro_major
on: job_won ponte_gaviao
replaces: ponte_gaviao_outro_ferida
note: Planta a ferida. O Major fala em canal aberto pela primeira vez: o desafio é ritual (Fury Road), não raiva.
[shot: stage district=ponte tod=dusk at=1500 cam=low move=push cars=hero_coupe people=juca,chico]
[music: fe_cega]
> O Gavião do Major caiu no meio da ponte e queimou até o fim da tarde. A gráfica de Niterói rodou o caderno inteiro.
Juca: Chico. Tu tá branco.
Chico Ventania (escondendo): Não é nada, irmão. Pisa.
> No banco do carona, uma mancha escura que o Juca não vê.
[set: chico_ferido]
[shot: heads left=juca right=major_sousa]
Major Sousa: Aqui é o Major Sousa, em canal aberto. Para quem estiver ouvindo, e eu sei que está.
Major Sousa: Ventania. Aterro, pôr do sol. Do Monumento ao túnel. Só nós dois. Sem regra.
Chico Ventania: Ele perdeu o helicóptero e o jornal. Só sobrou o carro preto e o orgulho.

=== ponte_gaviao_perdeu
on: job_lost ponte_gaviao
kind: scene
once: no
Rádio PX: Gavião acompanhando o fastback até Niterói. A gráfica foi fechada. Ordem do Major.

# ================================================================ O Major: o ritual antes do pega

=== final_suburbio_major
on: job_accept final_coronel
replaces: final_suburbio
priority: 5
note: Bacurau: a comunidade inteira se arma e fecha as ruas. Sem discurso, só presença. Toca antes da fala do Major.
[shot: stage district=aterro tod=dusk at=150 cam=wide move=push cars=hero_coupe people=mestre_surdo,seu_dito,chico,lia,sonia]
[music: foi_um_rio]
> De Madureira veio o caminhão de som do Trovão Black. Atrás dele, a oficina inteira, o bar do Ademar e metade da Lapa.
Mestre Surdo: As ruas do lado são nossas. Nenhum carro do Major entra no Aterro por elas.
Lia: A Neusa tá cheia, a Dalva tá cheia, e eu soldei uma chapa onde tu costuma levar tiro.
> O Seu Dito olha o Chico, cinza de pálido, e não diz nada.
[if: !chico_ferido -> fim]
Chico Ventania: Eu fico no rádio, irmão. Tu dirige. Igual sempre devia ter sido.
[label: fim]

=== final_major_intro
on: job_accept final_coronel
replaces: final_coronel_intro
title: O Major
note: Fury Road (o vilão em pessoa, uniforme, o carro preto como altar) + O Agente Secreto (nunca levanta a voz). Primeira vez que o Major aparece de corpo inteiro.
[shot: stage district=aterro tod=dusk weather=rain at=120 cam=front move=pull cars=viuva_negra people=major_sousa]
[music: chefe]
> O Major Sousa chega de uniforme de passeio, como quem vai a um casamento. A Viúva Negra atrás dele, pingando chuva.
Major Sousa: O senhor me custou um comboio, um caderno, um helicóptero e um preso. Eu não guardo rancor. Guardo recibo.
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
Major Sousa: Ninguém ganha do Major. Arquivem.

=== final_dj_no_ar
on: job_event final_coronel half
kind: dj
station: suingue
note: Vanishing Point: o DJ volta do sumiço e narra o final ao vivo. O Zé Agulha tinha saído do ar no capítulo 4 (paranoia).
Zé Agulha: Voltei, Rio. Me tiraram do ar, mas esqueceram que eu tenho um transmissor no banheiro.
Zé Agulha: O Ventania tá no Aterro com o carro preto do Major colado. Quem tiver janela pro Aterro, acende a luz.
[music: br3]

=== final_coronel_perdeu
on: job_lost final_coronel
kind: scene
once: no
Seu Dito: A Viúva passou. Levanta, lava o rosto, e volta lá. O Major não vai embora sozinho.

# ================================================================ o final: receita de bolo + a morte do Chico

=== final_major_outro_receita
on: job_won final_coronel
replaces: final_coronel_outro_receita
title: O Major caiu
note: Final decidido (Daniel, 2026-12-05). Cidade de Deus (o fim é o começo da lenda), Central do Brasil (a estrada ao amanhecer), Vanishing Point (o DJ fala por todos). A receita é prática real da censura (Jornal da Tarde publicou receitas no lugar de matérias). O Major cai do jeito do regime: preso pela própria farda e "transferido" na nota oficial.
[shot: stage district=aterro tod=night at=2600 cam=low move=push cars=viuva_negra,hero_coupe burn=viuva_negra]
[music: maria_fumaca]
> A Viúva Negra queimou na boca do túnel. O Major Sousa saiu dela vivo e algemado, por gente que até ontem batia continência pra ele.
[fade: out t=0.8]
[shot: black]
[music: stop]
[sfx: tape_eject]
Jornaleiro: Olha o jornal! Edição da manhã! O caderno do Major... olha o jornal!
[news]
jornal: Diário da Guanabara
data: Rio de Janeiro, sexta-feira
preco: Cr$ 1,00
manchete: Bolo de fubá da vovó
sub: A matéria desta página foi retirada pela censura durante a madrugada.
foto: censura
texto: Ingredientes: 3 xícaras de fubá, 2 de açúcar, 4 ovos, 1 quilo de sal, 1 colher de fermento e uma pitada de major ralado.\nModo de fazer: misture tudo e asse até a verdade sair.
rodape: Nota oficial: o Major Sousa foi transferido, a pedido, para Tabatinga.
[/news]
[set: extra_jornal_censurado]
[shot: stage district=ponte tod=dawn at=1200 cam=side move=pan time=30 cars=hero_coupe]
Chico Ventania (fraco): Juca. Bota a minha fita.
[tape: curvas_santos]
Zé Agulha: Bom dia, Rio. O jornal de vocês saiu com receita de bolo. O meu não.
Zé Agulha: Página um do caderno. Delegacia do Porto, apreensão de março, revendida em abril. Assinado: Major Sousa.
Chico Ventania: Tu dirige melhor que eu. Sempre dirigiu. Só faltava coragem.
Juca: Chico?
[wait: 2.5]
> O Chico não respondeu mais. O Juca continuou dirigindo até o fim da ponte.
[set: chico_morreu]
[camera: cam=skyline move=rise time=12]
[wait: 2.0]
Zé Agulha: Dizem que um dos irmãos ficou na ponte. Ninguém sabe qual. Eu só sei de uma coisa:
Zé Agulha: o Ventania vive. Essa vai pros dois.
[music: br3]
[wait: 3.0]
[fade: out t=1.2]
[shot: heads left=seu_dito right=sonia]
[music: aquele_abraco]
> De noite, na oficina do Seu Dito, só quem sabia.
Seu Dito: Ao Chico.
Lia: Ao Chico, que quebrava tudo e me pagava em pastel.
Sônia Faísca: Ao Chico.
Dona Zezé: Ao Chico, que dançava mal e dirigia bem.
Tião Cromado (chorando): Ao Chico!
> Lá fora, o rádio repete "o Ventania vive", e a cidade inteira discute qual dos dois foi.
[set: extra_fita_do_chico]

# ================================================================ depois do fim: o telefone toca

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
Lia: Tem trampo?
Seu Dito: Sempre tem trampo. Esse telefone não para.
[hangup]

# ================================================================ trampos extras do capítulo (desfechos curtos)

=== lapa_blindados_outro
on: job_won lapa_blindados
Ademar: Os dois blindados viraram sucata na Avenida Brasil. Agora o Major vai ter que aparecer pessoalmente. Era isso que tu queria, né?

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
