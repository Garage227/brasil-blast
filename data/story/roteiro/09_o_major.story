# ROTEIRO DE TRABALHO v0.3 — Capítulo 4: O Major (religado à estrutura em três atos)
# O Chico já está livre desde a fuga do Galpão Sete. O capítulo 4 vai buscar o caderno no cofre do
# banco (Expropriação, em três etapas: banco -> Fuga do Posto Seis -> ponte) e termina no pega final.
# O banco é o trampo copa_banco (grade de Copacabana); a fuga é aterro_ultima_fuga.
# chico_livre (o Chico vira parceiro em trampo) é ligado na ponte, como combinado com o sistema da equipe.

# ================================================================ Expropriação, etapa 1 e 2: o banco e a fuga

=== copa_banco_intro
on: job_accept copa_banco
title: Banco Comercial da Guanabara, Posto Seis
note: Expropriação etapa 1 (copa_banco). Referências: filmes de assalto setentistas (Um Dia de Cão como clima), a equipe no seu posto, a Estela como líder do serviço (PLACEHOLDER do Daniel). Stand-in: sem a Sônia, a Estela planeja sozinha.
[shot: stage district=copacabana tod=dusk at=500 cam=low move=push cars=hero_coupe,wagon people=juca,chico]
[music: imunizacao]
> Sexta-feira, quatro e meia da tarde. Porta giratória, ar-condicionado, um guarda dormindo em pé.
[if: morto_sonia -> sem_sonia]
Sônia Faísca: Cofre de aluguel duzentos e catorze. Quatro minutos lá dentro. Nem um segundo a mais.
[goto: dentro]
[label: sem_sonia]
Estela: A Sônia tinha cronometrado tudo. Quatro minutos. A gente faz em quatro, por ela.
[label: dentro]
Estela: Ninguém se machuca, ninguém fala nome. Isso aqui é expropriação, não é assalto.
Chico Ventania: Pra mim tem cara de assalto.
Estela: Então tu fica frio no carro. Juca, tu para na porta e espera.
Juca: Já fiz isso antes.
Estela: Fez pra dinheiro. Hoje é pra ti.

=== copa_banco_outro
on: job_won copa_banco
note: O caderno sai do cofre. Emenda na Fuga do Posto Seis (aterro_ultima_fuga).
> Três minutos e cinquenta. A Estela saiu com uma pasta de couro. Dentro, um caderno escolar de capa azul.
Chico Ventania: É ele. A minha letra feia.
Rádio PX: QTC, todas as unidades: assalto no Posto Seis, fastback laranja, dois elementos iguais. Autorizado o uso de força.
[set: caderno_recuperado]
[clear: caderno_com_major]

=== aterro_ultima_fuga_intro_v3
on: job_accept aterro_ultima_fuga
replaces: aterro_ultima_fuga_intro
title: A Fuga do Posto Seis
note: Expropriação etapa 2: só a fuga. O banco agora é o trampo copa_banco.
[shot: stage district=copacabana tod=dusk at=500 cam=low move=push cars=hero_coupe people=juca,chico]
[music: imunizacao]
Chico Ventania: Eu seguro o caderno, tu segura o volante.
Estela: Atlântica inteira até o túnel. Não para em sinal nenhum.

# ================================================================ Expropriação, etapa 3: a ponte

=== ponte_gaviao_intro_v3
on: job_accept ponte_gaviao
replaces: ponte_gaviao_intro
title: O Gavião do Major
note: Akira: a ponte como pista de luz; Fury Road: o inimigo vem do céu. O Chico volta ao volante (chico_livre liga o Chico como parceiro). Stand-ins: sem a Lia, o Seu Dito montou o carro; sem a Zezé, a Sônia fala da ponte.
[set: chico_livre]
[if: morto_lia -> dito_monta]
Lia: Remontei o Cometa do Tião pro Chico. Tem metralhadora, tem foguete e tem freio. Quase sempre. Gambiarra de primeira.
[goto: gaviao]
[label: dito_monta]
Seu Dito: Montei o Cometa pro Chico com o que a Lia deixou na bancada. Ficou torto. Ela ia rir.
[label: gaviao]
Chico Ventania: Escuta isso. Pá, pá, pá, pá. É o Gavião do Major. Helicóptero do tempo da guerra, com metralhadora na porta.
Juca: E eu vou fazer o quê, bicho? Jogar pedra?
Chico Ventania: Ele precisa parar no ar pra mirar. Quando parar na tua frente, levanta o cano e esvazia. Se subir longe e mergulhar, sai da pista: é foguete.
[if: morto_zeze -> sonia_ponte]
Dona Zezé: A gráfica de Niterói tá com as máquinas quentes. Na ponte não tem prédio, nem túnel, nem esconderijo. Só vocês e ele.
[end]
[label: sonia_ponte]
Sônia Faísca: A Zezé deixou a gráfica esperando. Na ponte não tem esconderijo. Só vocês e ele. Por ela.

=== ponte_gaviao_outro_v3
on: job_won ponte_gaviao
replaces: ponte_gaviao_outro_ferida
note: Planta a ferida. O Chico abandona o Cometa em chamas e entra no carro do Juca. O Major em canal aberto: o desafio é ritual (Fury Road).
[shot: stage district=ponte tod=dusk at=1500 cam=low move=push cars=hero_coupe,cometa_gt burn=cometa_gt people=juca,chico]
[music: fe_cega]
> O Gavião do Major caiu no meio da ponte e queimou até o fim da tarde. O Cometa do Chico queimou do lado dele. A gráfica de Niterói rodou o caderno inteiro.
Chico Ventania: Abre a porta, irmão. O meu carro tá ocupado pegando fogo.
Juca: Chico. Tu tá branco.
Chico Ventania (escondendo): Não é nada. Pé na tábua.
> No banco do carona, uma mancha escura que o Juca não vê.
[set: chico_ferido]
[shot: heads left=juca right=major_sousa]
Major Sousa: Aqui é o Major Sousa, em canal aberto. Para quem estiver ouvindo, e eu sei que está.
Major Sousa: Ventania. Aterro, pôr do sol. Do Monumento ao túnel. Só nós dois. Sem regra.
Chico Ventania: Ele perdeu o galpão, o helicóptero e o jornal. Só sobrou o carro preto e o orgulho.

# ================================================================ o subúrbio vem junto (Bacurau)

=== final_suburbio_v3
on: job_accept final_coronel
replaces: final_suburbio
priority: 5
note: Bacurau: a comunidade inteira fecha as ruas. Os mortos da equipe estão presentes na fala de quem ficou.
[shot: stage district=aterro tod=dusk at=150 cam=wide move=push cars=hero_coupe people=mestre_surdo,seu_dito,chico,sonia,tiao]
[music: foi_um_rio]
> De Madureira veio o caminhão de som do Trovão Black. Atrás dele, a oficina queimada inteira, o bar do Ademar e metade da Lapa.
Mestre Surdo: As ruas do lado são da equipe, brother. Nenhum carro do Major entra no Aterro por elas.
[if: morto_lia -> sem_lia]
Lia: A Neusa tá cheia, a Dalva tá cheia, e eu soldei uma chapa onde tu costuma levar tiro.
[goto: tiao]
[label: sem_lia]
Seu Dito: A Neusa tá cheia, a Dalva tá cheia. A Lia ia querer que eu dissesse isso.
[label: tiao]
[if: morto_tiao -> sem_tiao]
Tião Cromado: Eu fico na boca do túnel. Se o Major passar de ti, passa por cima de mim. Literalmente, que eu vou estar deitado lá.
[goto: chico]
[label: sem_tiao]
Mestre Surdo: O Tião ia ficar na boca do túnel. Fica o Trovão Black no lugar dele.
[label: chico]
> O Seu Dito olha o Chico, cinza de pálido, e não diz nada.
[if: !chico_ferido -> fim]
Chico Ventania: Eu fico no rádio, irmão. Tu dirige. Igual sempre devia ter sido.
[label: fim]

# ================================================================ o final: receita de bolo + a morte do Chico + o velório

=== final_major_outro_v3
on: job_won final_coronel
replaces: final_coronel_outro_receita
title: O Major caiu
note: Final decidido (Daniel, 2026-12-05) na estrutura em três atos. O velório brinda o Chico e cada parceiro que morreu no caminho (flags morto_<id>).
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
Chico Ventania (fraco): Juca. Bota a minha fita. Tá no porta-luvas, onde eu mandei tu guardar.
[tape: curvas_santos]
Zé Agulha: Bom dia, Rio. A matéria caiu e o jornal de vocês saiu com receita de bolo. O meu não.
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
[music: gostava_tanto]
[wait: 3.0]
[fade: out t=1.2]
[shot: stage district=oficina tod=night cam=wide move=push cars=hero_coupe wear=0.9 people=seu_dito,juca]
[music: aquele_abraco]
> De noite, no esqueleto da oficina do Seu Dito, só quem sabia.
Seu Dito: Ao Chico.
[if: morto_lia -> brinde_lia]
Lia: Ao Chico, que quebrava tudo e me pagava fiado, em pastel.
[goto: sonia]
[label: brinde_lia]
Seu Dito: E à Lia, que soldava melhor que eu e nunca deixou eu esquecer.
[label: sonia]
[if: morto_sonia -> brinde_sonia]
Sônia Faísca: Ao Chico. Que me devia uma revanche e pagou com o irmão.
[goto: zeze]
[label: brinde_sonia]
Juca: E à Sônia, que planejou tudo isso e não viu o fim.
[label: zeze]
[if: morto_zeze -> brinde_zeze]
Dona Zezé: Ao Chico, que dançava mal e dirigia bem.
[goto: tiao]
[label: brinde_zeze]
Seu Dito: E à Zezé, a rainha da Lapa. Que a Lapa nunca mais tem outra.
[label: tiao]
[if: morto_tiao -> brinde_tiao]
Tião Cromado (chorando): Ao Chico!
[goto: ademar]
[label: brinde_tiao]
Juca: E ao Tião, que tava no banheiro na hora errada e no portão na hora certa.
[label: ademar]
[if: morto_ademar -> brinde_ademar]
[if: ademar_banido -> fora]
Ademar: Ao Chico. E a quem me deixou voltar.
[goto: fora]
[label: brinde_ademar]
Seu Dito: E ao Ademar. Que vendeu a gente e depois pagou. Com juros.
[label: fora]
> Lá fora, o rádio repete "o Ventania vive", e a cidade inteira discute qual dos dois foi.
[set: extra_fita_do_chico]
