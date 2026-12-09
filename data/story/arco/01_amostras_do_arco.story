# Amostras do arco v0.1 (doc "campaign story arc v0.1", 2026-12-05)
# Beats de exemplo para o framework, não o roteiro final. Cada um mostra uma ferramenta:
# cartão de capítulo com plano no motor, freeze-frame de rival, DJ no ar, ligação com escolha,
# rádio que lembra da escolha, cena de paranoia no hub, a ferida do Chico e o final escolhido.
# Formato: docs/STORY_FORMAT.md. Retratos e corpos são provisórios até a arte dos personagens.

# ================================================================ capítulos

=== cap1_cartao
on: chapter 1
title: Capítulo 1 — O Ventania
[shot: stage district=porto tod=dusk at=300 cam=low lens=35 move=push time=14 cars=hero_coupe people=juca]
[music: preciso_me_encontrar]
Juca: Meu nome é Juca. Na rua ninguém sabe. Pra rua eu sou o irmão do Chico.
Juca: Gêmeo, mas não igual. Ele é o bonito. Eu sou o que sobrou do almoço.
Seu Dito: Para de choramingar e entra no carro. O Ademar não espera.

=== cap2_cartao
on: chapter 2
title: Capítulo 2 — Lapa e Santa Teresa
[shot: stage district=lapa tod=night weather=rain at=500 cam=skyline move=pan cars=hero_coupe]
[music: velha_roupa]
Juca: O Tião falou demais. O rastro do Chico sobe a ladeira de Santa Teresa.
> Lá em cima mora a Dona Zezé, que já foi a rainha da Lapa e ainda acha que é.

=== cap3_cartao
on: chapter 3
title: Capítulo 3 — O Porto
[shot: stage district=porto tod=dawn at=900 cam=low move=push cars=hero_coupe,besouro_turbo]
[music: som_sangue_raca]
Sônia: O caderno diz que o dinheiro do Major sai do porto de madrugada.
Juca: E a gente vai buscar.
Sônia: A gente, não. Eu planejo. Tu dirige.

=== cap4_cartao
on: chapter 4
title: Capítulo 4 — O Major
[shot: stage district=copacabana tod=night at=700 cam=sky move=rise cars=hero_coupe,patrol,patrol]
[music: canto_ossanha]
Rádio PX: Todas as unidades. O fastback laranja não sai de Copacabana esta noite.
Juca: Ele tá ali dentro. Meu irmão tá ali dentro.

# ================================================================ freeze-frames dos rivais (Cidade de Deus)

=== rival_tiao
on: job_accept aterro_pega
priority: 10
[shot: stage district=aterro tod=dusk at=200 cam=low move=push cars=cometa_gt,hero_coupe people=tiao]
[camera: cam=single who=tiao lens=85]
[music: alquimistas]
Juca: E aí tem o Tião.
[freeze]
[card: Este é o Tião Cromado. | Cometa GT amarelo, cromado até no cinzeiro. Correu com o Chico na última noite. Quando perde, chora no bar até fechar. | who=tiao]

=== rival_sonia_baile
on: job_accept lapa_pega
priority: 10
title: Baile da Pedreira
[shot: stage district=lapa tod=night at=300 cam=side move=orbit cars=besouro_turbo people=sonia,mestre_surdo]
[music: mandamentos_black]
> Sábado, baile do Trovão Black. A parede de caixas da equipe faz tremer o asfalto da Lapa.
Mestre Surdo: Olha quem chegou, brother! O Ventania! Ah, não. É o outro.
Juca: É o outro mesmo. Cadê a Sônia?
[freeze]
[card: Esta é a Sônia Faísca. | Besouro verde, envenenado em casa. Namorou o Chico, ganhou do Chico, devolveu o Chico. Não nessa ordem. | who=sonia]
Sônia: Tu tem o andar dele. O resto, nem perto. Amanhã, na Lapa, sem tiro.

=== rival_marcao
on: job_accept aterro_pega_marcao
priority: 10
[shot: stage district=copacabana tod=night at=400 cam=front move=pull cars=furacao_v8 people=marcao]
[music: alquimistas]
[freeze]
[card: Este é o Marcão Turbo. | Furacão V8, oito cilindros e nenhum neurônio de reserva. Dirige pro Major e nunca recusou um pega. | who=marcao]

# ================================================================ o nome no ar (DJ)

# Toca no rádio do carro no primeiro trampo depois do cartão do capítulo 3,
# interrompendo o que estiver tocando. Depois volta o dial.
=== dj_nome_no_ar
on: chapter 3
kind: dj
station: suingue
Zé Agulha: Suingue noventa e quatro e um, a rádio que não dorme. Recado pra escuta da polícia:
Zé Agulha: o laranjinha ganhou do Tião e ganhou da Sônia. Laranjinha, não. De hoje em diante é Juca Ventania.
Zé Agulha: É uma brasa, mora! Essa vai pro Juca Ventania!
[music: mandamentos_black]
[set: juca_ventania]

# Na mesma noite, o rádio da polícia aprende o nome também.
=== radio_noturno_nome
on: job_event aterro_noturno half
kind: radio
once: yes
if: juca_ventania
Rádio PX: QSL, central. Fastback laranja no comboio. Confirmado: é o tal Juca Ventania.
Sônia: Ouviu? Agora tu tem nome. Não estraga.

# ================================================================ os gêmeos: confusão que cai no colo

=== bigode_engano
on: hub
kind: phone
speaker: Bigode
if: tier>=2 !done:aterro_noturno
Bigode: Chico! Até que enfim, rapaz. Achei que os homens tinham te sumido.
Juca: ...
Bigode: O envelope do mês tá com o apontador da esquina do Seu Dito. Oitocentos. Aquele serviço da Penha tu fez bonito.
? Não corrigir. Pegar o envelope. -> pegou
? Dizer que é o Juca. -> corrigiu
[label: pegou]
Juca: Valeu, Bigode. O de sempre.
[cash: +800]
[set: bigode_acha_chico]
Bigode: Tá com a voz grossa, Chico. Tá comendo bem, hein?
[end]
[label: corrigiu]
Juca: Bigode, é o Juca. O irmão.
Bigode: O gordinho? Então o Chico sumiu mesmo... Fica com o envelope assim mesmo. Uma hora tu me paga em serviço.
[cash: +800]
[set: deve_bigode]

=== radio_bigode_confusao
on: job_start *
kind: radio
once: yes
if: bigode_acha_chico tier>=2
Rádio PX: Atenção: o fastback laranja voltou à rua. Fonte do jogo do bicho diz que é o Chico Ventania em pessoa.
Juca: Ninguém pergunta, eu não respondo.

# ================================================================ capítulo 4: paranoia (O Agente Secreto)

=== paranoia_oficina
on: hub
if: done:aterro_ultima_fuga !done:ponte_gaviao
title: Madureira, de noite
[shot: heads left=juca right=chico]
[music: stop]
[sfx: radio_static]
> O telefone da oficina faz um clique antes de dar linha. Faz isso desde ontem.
Chico (fraco): Grampo. Coisa de amador. O Major nem esconde mais.
Juca: O Zé Agulha saiu do ar no meio da vinheta. Ninguém sabe dele.
Seu Dito: E a vizinha da frente não tira o olho daqui. Trinta anos que ela não me dá bom dia.
Chico: Amanhã a gente atravessa a ponte com o caderno. Depois disso, que grampeiem a cidade inteira.

# ================================================================ a ferida (plantada na ponte)

=== ponte_gaviao_outro_ferida
on: job_won ponte_gaviao
replaces: ponte_gaviao_outro
[shot: stage district=ponte tod=dusk at=1500 cam=low move=push cars=hero_coupe people=juca,chico]
[music: fe_cega]
> O Gavião do Major caiu no meio da ponte e queimou até o fim da tarde. A gráfica de Niterói rodou o caderno inteiro.
Juca: Chico. Tu tá branco.
Chico (escondendo): Não é nada, irmão. Pisa.
> No banco do carona, uma mancha escura que o Juca não vê.
[set: chico_ferido]
[shot: heads left=juca right=major_sousa]
Rádio PX: Aqui é o Major, em canal aberto. Ventania: Aterro, pôr do sol. Só nós dois. Sem regra.
Chico: Ele perdeu o helicóptero e o jornal. Só sobrou o carro preto e o orgulho.

=== dj_gaviao_caiu
on: job_event ponte_gaviao heli_down
kind: dj
station: suingue
Zé Agulha: Gente, eu tô vendo daqui da janela: tem um helicóptero pegando fogo na ponte!
Zé Agulha: Se for de quem eu tô pensando, essa vai pros meninos.
[music: fe_cega]

# ================================================================ o subúrbio vem junto (Bacurau)

=== final_suburbio
on: job_accept final_coronel
priority: -5
[shot: stage district=aterro tod=dusk at=150 cam=wide move=push cars=hero_coupe people=mestre_surdo,seu_dito,chico]
[music: foi_um_rio]
> De Madureira veio o caminhão de som do Trovão Black, e atrás dele a oficina inteira.
Mestre Surdo: As ruas do lado são nossas. Nenhum carro do Major entra no Aterro por elas.
> O Seu Dito olha o Chico, cinza de pálido, e não diz nada.
[if: !chico_ferido -> fim]
Chico: Eu fico no rádio, irmão. Tu dirige. Igual sempre devia ter sido.
[label: fim]

# ================================================================ o final escolhido: A receita de bolo + a morte do Chico

=== final_coronel_outro_receita
on: job_won final_coronel
replaces: final_coronel_outro
title: O Major caiu
[shot: stage district=aterro tod=night at=2600 cam=low move=push cars=viuva_negra,hero_coupe burn=viuva_negra]
[music: maria_fumaca]
> A Viúva Negra queimou na boca do túnel. O Major saiu dela vivo e algemado, por gente que até ontem batia continência pra ele.
[fade: out t=0.8]
[shot: black]
[music: stop]
[sfx: tape_eject]
Jornaleiro: Olha o jornal! Edição da manhã! O caderno do Major... olha o jornal!
[news]
jornal: Diário da Guanabara
data: Rio de Janeiro, sexta-feira
manchete: Bolo de fubá da vovó
sub: A matéria desta página foi retirada pela censura durante a madrugada.
foto: censura
texto: Ingredientes: 3 xícaras de fubá, 2 de açúcar, 4 ovos, 1 quilo de sal, 1 colher de fermento e uma pitada de coronel ralado. Modo de fazer: misture tudo e asse até a verdade sair.
rodape: Leia amanhã: "Como fazer um caderno desaparecer", por um leitor fardado.
[/news]
[set: extra_jornal_censurado]
[shot: stage district=ponte tod=dawn at=1200 cam=side move=pan time=30 cars=hero_coupe]
Chico (fraco): Juca. Bota a minha fita.
[tape: curvas_santos]
Zé Agulha: Bom dia, Rio. O jornal de vocês saiu com receita de bolo. O meu não.
Zé Agulha: Página um do caderno. Delegacia do Porto, apreensão de março, revendida em abril...
Chico: Tu dirige melhor que eu. Sempre dirigiu. Só faltava coragem.
Juca: Chico?
[wait: 2.5]
> O Chico não respondeu mais. O Juca continuou dirigindo até o fim da ponte.
[set: chico_morreu]
[camera: cam=skyline move=rise time=12]
[wait: 2.0]
Zé Agulha: Dizem que um dos irmãos ficou na ponte. Ninguém sabe qual. Eu só sei de uma coisa:
Zé Agulha: o Ventania vive. Essa vai pros dois.
[music: gostava_tanto]
[wait: 3.0]
[fade: out t=1.2]
[shot: heads left=seu_dito right=sonia]
[music: aquele_abraco]
> De noite, na oficina do Seu Dito, só quem sabia.
Seu Dito: Ao Chico.
Sônia: Ao Chico.
Dona Zezé: Ao Chico, que dançava mal e dirigia bem.
Tião Cromado (chorando): Ao Chico!
> Lá fora, o rádio repete "o Ventania vive", e a cidade inteira discute qual dos dois foi.
[set: extra_fita_do_chico]
