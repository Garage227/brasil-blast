# ROTEIRO DE TRABALHO v0.3 — Capítulo 2: A Queda (o capítulo escuro)
# Estrutura em três atos (Daniel, 2026-12-08): o capítulo 2 termina com tudo caindo, como em
# O Império Contra-Ataca. A equipe é presa, o caderno vai pro Major, a oficina queima.
# Flags da equipe (sistema de parceiros): preso_<id>, morto_<id>, salvou_<id>; grande_fuga_feita.
# Rascunho: o Daniel reescreve depois. Formato: docs/STORY_FORMAT.md.

# ================================================================ antes da queda: o plano de comprar o Chico

=== zeze_dinheiro
on: hub
if: done:santa_escolta !done:lapa_pega !queda_feita
title: Santa Teresa, varanda da Zezé
note: Central do Brasil: a Zezé já trata o Juca como filho e finge que não. O plano de comprar o Chico é a armadilha que a gente vê e o Juca não.
[shot: heads left=juca right=zeze]
[music: velha_roupa]
Dona Zezé: O Galpão Sete tem um sargento que vende qualquer coisa. Até preso. Cobra caro.
Dona Zezé: Quarenta mil. Em tutu, nota velha, numa sacola de feira.
Juca: Eu tô duro, Dona Zezé. Não tenho nem a parcela do Seu Dito.
Dona Zezé: Tem uma turma da pesada na Lapa que precisa de piloto. O Ademar sabe quem é. Não pergunta o que eles fazem.
Dona Zezé: E arruma a Sônia. Sem ela a gente não sabe o que tem no caderno.

=== lapa_piloto_outro
on: job_won lapa_piloto
note: Primeiro contato real com a Estela (PLACEHOLDER do Daniel). Ela planta o Galpão Sete: gente dela já passou por lá. Tom sério, sem discurso.
[shot: heads left=juca right=estela]
Estela: Bom de braço, motorista. Melhor do que o teu irmão, e olha que ele era bom.
Juca: Tu conhecia o Chico?
Estela: Ele levou uns companheiros nossos pra longe do Galpão Sete uma vez. Quem entra ali não sai igual.
Estela: Se um dia tu precisar entrar lá, me procura. A gente sabe onde fica cada porta.
[set: estela_conhece_galpao]

# ================================================================ a queda (fim do capítulo 2)

=== a_queda
on: job_won lapa_pega
replaces: lapa_pega_outro
title: A noite em que tudo caiu
note: O Império Contra-Ataca: a vitória vira derrota na mesma noite. Gone in 60 Seconds: a equipe inteira na oficina, feliz, pela única vez. Bacurau ao contrário: aqui o sistema entra na comunidade. O Agente Secreto: o Major nunca aparece, só liga. A piada dos gêmeos vira crueldade: o Brasa deixa o Juca porque "já tem o Ventania".
Sônia Faísca: Tá, tu é bom de braço. O besouro é teu, cuida dele.
Sônia Faísca: O Chico tá vivo. Eu vi quando tiraram ele da viatura no cais. Galpão Sete, onde o Major guarda os blindados.
Sônia Faísca: E o caderno ele deixou comigo. Dentro do estepe do besouro. Que agora é teu, então parabéns: tu tá carregando a prova.
[fade: out t=0.8]
[shot: stage district=oficina tod=night cam=wide move=push cars=hero_coupe,besouro_turbo people=seu_dito,juca,lia,sonia,zeze,tiao,ademar]
[music: mandamentos_black]
> Naquela noite, pela primeira e última vez, a oficina do Seu Dito estava cheia.
Tião Cromado (bêbado): Um brinde ao laranjinha! Que ganhou de mim, ganhou da Sônia e vai ganhar do Major!
Lia: Ninguém faz brinde com a minha solda na mão, Tião.
Dona Zezé: Juca, dança comigo. O teu irmão pisava no meu pé. Vamos ver se é de família.
Seu Dito: Amanhã eu cobro a parcela. Hoje não. Hoje eu sou um homem generoso.
Ademar: Vou buscar gelo.
> O Ademar saiu pra buscar gelo. Ninguém reparou que ele levou o chapéu.
[music: stop]
[sfx: engine_off]
> A luz da rua apagou. Depois a da oficina.
[shot: stage district=oficina tod=night cam=low move=push cars=wagon,sedan,sedan people=juca,seu_dito]
> Sem sirene. Sem farol. Um rabecão preto parado no portão, e o Sargento Brasa encostado nele, fumando.
Sargento Brasa: Boa noite, pessoal. Festa bonita. Ninguém corre, que é pior. Camburão pra quem fica, rabecão pra quem corre.
? Correr pro carro. -> carro
? Voltar pela Lia. -> lia
[label: lia]
Juca: Lia!
> O Juca chega até a Lia. Um cassetete chega até o Juca primeiro.
[set: juca_voltou_pela_lia]
[goto: depois]
[label: carro]
> O Juca chega até o Ventania. As chaves não estão na ignição. Estão no bolso da Lia, que estão levando pelo braço.
[label: depois]
[sfx: glass]
Sônia Faísca: Tira a mão de mim!
Sargento Brasa: O estepe do besouro, rapaz. Fundo falso. Exatamente onde o teu amigo dedo-duro disse.
> No meio da oficina, a Sônia olha pro Juca. Depois olha pra porta, pra onde o Ademar saiu.
Dona Zezé: Juca, não. Não faz nada. Fica vivo.
Seu Dito: Deixa as meninas! Leva o velho, porra! Leva o velho!
[sfx: impact]
> O Seu Dito caiu no chão da própria oficina. Levaram a Sônia, a Dona Zezé e a Lia. Levaram o caderno.
Sargento Brasa: E esse aí?
Rádio PX: Negativo, Sargento. O Ventania tá no Galpão Sete faz três semanas.
Sargento Brasa: Então esse é o gordo. Deixa. O Major não paga por gordo.
[set: preso_sonia preso_zeze preso_lia queda_feita caderno_com_major ademar_traiu]
[sfx: explosion]
[shot: stage district=oficina tod=night cam=wide move=pull cars=hero_coupe burn=hero_coupe people=juca,tiao,seu_dito]
> Jogaram um coquetel no galpão quando saíram. A oficina do Seu Dito queimou até de manhã.
Tião Cromado (sussurrando): Eu tava no banheiro. Juro por Deus, Juca. Eu tava no banheiro.
[ring]
> No meio do fogo, o telefone da oficina toca. O Juca atende.
[shot: heads left=juca right=major_sousa]
Major Sousa: Boa noite. O senhor Ademar mandou lembranças. Ele pediu pra eu dizer que sente muito. Eu não sinto.
Major Sousa: O caderno está comigo. As moças estão comigo. O seu irmão está comigo.
Major Sousa: Positivo, senhor Juca: agora o senhor não tem mais ninguém. Vá pra casa, senhor Juca. Ainda dá tempo de ser funcionário de cartório.
[hangup]
[set: oficina_queimada]
[shot: black]
[music: preciso_me_encontrar]
Juca: Eu achei que tava ganhando. Na rua é assim: tu só descobre que perdeu quando já perdeu tudo.
[card: Fim do capítulo 2 | A Queda]

# ================================================================ depois da queda: as cinzas

=== cinzas_oficina
on: tier 3
if: queda_feita
title: Madureira, de manhã
note: O fundo do poço antes do terceiro ato. O Seu Dito, com as mãos queimadas, impede o Juca de ir sozinho. É aqui que nasce o plano da fuga.
[shot: stage district=oficina tod=dawn cam=close move=push cars=hero_coupe wear=0.9 people=seu_dito,juca,tiao]
[music: stop]
> De manhã sobrou o esqueleto do galpão, o cheiro de óleo queimado e o Ventania, preto de fuligem, mas inteiro.
Seu Dito: O motor pegou. Seis cilindros. Esse carro é teimoso igual a família de vocês.
Juca: Eu vou lá sozinho. Hoje.
Seu Dito: Sozinho tu morre no portão e eles ganham mais um Ventania pra pendurar na parede.
Seu Dito: Pra tirar gente do Galpão Sete precisa de gente. De muita gente. De gente que o Major nem sabe que existe.
Tião Cromado: Eu conheço gente, bicho. Conheço gente pra caramba. A maioria me odeia, mas conheço.
Seu Dito: Então começa ligando.
[set: plano_comecou]

=== dj_luto
on: hub
kind: dj
station: suingue
if: queda_feita !grande_fuga_feita
note: Vanishing Point: o DJ sabe antes da polícia. Ele não pode dizer nada no ar, então diz com a música.
Zé Agulha: Suingue noventa e quatro e um. Hoje não tem brasa, mora. Hoje eu não vou falar muito.
Zé Agulha: Tem uma oficina em Madureira que amanheceu sem teto. Tem umas moças que não voltaram pra casa.
Zé Agulha: Laranjinha, se tu tá ouvindo: a cidade tá contigo. Só não pode dizer em voz alta.
[music: preciso_me_encontrar]
