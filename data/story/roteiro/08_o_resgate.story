# ROTEIRO DE TRABALHO v0.3 — Capítulo 3: O Resgate (abre o último ato)
# O capítulo abre com a grande fuga do Galpão Sete: um plano da equipe inteira, em etapas.
# ENQUANTO o trampo porto_galpao_sete não existir, a fuga toca como cena (on: chapter 3) e liga
# grande_fuga_feita. Quando o trampo existir: aposentar grande_fuga_cena e trocar os beats
# "on: manual" do fim deste arquivo pelos gatilhos indicados no note de cada um.

=== cap3_resgate_cartao
on: chapter 3
replaces: cap3_cartao
priority: 30
title: Capítulo 3 — O Resgate
note: Abre o último ato. Cidade de Deus: o narrador muda de tom.
[shot: stage district=porto tod=night at=900 cam=low move=push cars=hero_coupe]
[music: som_sangue_raca]
Juca: Na rua, quando levam os teus, tu tem duas escolhas. Esquecer ou ir buscar.
Juca: Eu nunca fui de ir buscar nada. Nem pão.

# ================================================================ o plano (hub, depois da queda)

=== o_plano
on: hub
if: plano_comecou !grande_fuga_feita
priority: 10
title: O plano, no chão da oficina
note: Gone in 60 Seconds + filmes de assalto: cada um ganha um papel, uma especialidade e uma piada. O Ademar volta pela porta dos fundos (o Lando). Comédia dos gêmeos: o Bigode acha que é o Chico e cobra barato.
[shot: stage district=oficina tod=night cam=wide move=push cars=hero_coupe people=seu_dito,juca,tiao,mestre_surdo,bigode]
[music: noturno]
> O Seu Dito desenhou o Galpão Sete com giz no chão queimado, com as mãos ainda enfaixadas.
Seu Dito: Portão de chapa, guarita, pátio dos guindastes, as celas no fundo. Troca de guarda à meia-noite.
Tião Cromado: Eu e o Juca entramos pelo portão. De frente. Com carro. É o meu único plano e eu gosto dele.
Mestre Surdo: E pra cana não chegar, a equipe do Trovão Black solta o som na Avenida Brasil, brother. Sem licença. Com briga.
Bigode: E a banca paga uns carros pra fechar as transversais. Pro Chico eu faço preço de amigo. Tá na pule.
Juca: ...
Bigode: Engordou na cadeia, hein, Chico? Lá dentro dão comida boa?
Juca: Dão.
[if: estela_conhece_galpao -> estela]
[goto: radio]
[label: estela]
Estela: A gente sabe onde fica cada porta. A cela das mulheres é a do meio. O teu irmão tá na última, sozinho.
[label: radio]
Seu Dito: E o Zé Agulha põe no ar um alarme falso da polícia. Ele imita delegado melhor que delegado.
[sfx: car_door]
> Alguém bate na porta dos fundos. É o Ademar, de chapéu na mão.
Ademar: Eu dei uma de dedo-duro, Juca. Eles tinham a minha mulher. Tinham o bar, os meus filhos, a minha dívida. Eu vendi vocês.
Ademar: Eu tenho a escala da guarda do Galpão Sete. Hora por hora. Sem isso vocês morrem no pátio.
? Deixar o Ademar entrar. -> entra
? Fechar a porta. -> fora
[label: entra]
Juca: Entra. Depois a gente acerta.
Seu Dito (seco): Depois a gente acerta.
[set: ademar_perdoado]
[end]
[label: fora]
> O Juca fecha a porta. Um minuto depois, a escala da guarda passa por baixo dela, dobrada em quatro.
Tião Cromado: Ele escreve bonito, o alcaguete.
[set: ademar_banido]

# ================================================================ a fuga (cena provisória até o trampo existir)

=== grande_fuga_cena
on: manual
if: !grande_fuga_feita
priority: 20
title: A grande fuga do Galpão Sete
note: APOSENTADA (2026-12-08): o trampo porto_galpao_sete existe agora. Era a cena que contava a fuga enquanto ele não existia. Estrutura do trampo (cadeia do manual): Rabo -> Postos -> Cerco -> Fuga. Referências: Fury Road (todo mundo junto no mesmo veículo de guerra), Bacurau (a comunidade como exército), Gone in 60 Seconds (cada um no seu posto).
[if: seen:o_plano -> fuga]
[shot: heads left=juca right=seu_dito]
Seu Dito: Não deu tempo de desenhar bonito, então escuta: o Tião e tu no portão, o Surdo na Avenida Brasil, o Zé Agulha no ar. Meia-noite.
[label: fuga]
[letterbox: on]
[shot: stage district=porto tod=night at=300 cam=side move=pan cars=hero_coupe,cometa_gt]
[music: som_sangue_raca]
> Meia-noite. Na Praça Mauá, a troca de guarda passa de Kombi, como a escala do Ademar dizia.
Juca: Rabo neles. Sem farol. Distância de três postes.
[shot: stage district=porto tod=night at=1400 cam=wide move=push people=mestre_surdo]
> Na Avenida Brasil, o caminhão do Trovão Black liga a parede de caixas no meio da pista. Em dois minutos são mil pessoas dançando e trinta brigando.
Zé Agulha: QAP, todas as viaturas, aqui é o doutor... Deodoro. Delegado. Confusão grave na Avenida Brasil. Todo mundo pra lá. Agora.
Rádio PX: ...Delegado quem?
[shot: stage district=porto tod=night at=2200 cam=low move=push cars=hero_coupe,cometa_gt,blindado]
> No cais, o Juca e o Tião entram no portão de chapa a cem por hora.
Tião Cromado: Eu falei que era um bom plano!
[sfx: crash_heavy]
[shot: heads left=juca right=radio_px]
> Lá dentro, um recruta de dezenove anos, um rádio de pilha e um molho de chaves.
Rádio PX: Ué. Como é que tu saiu do xadrez?
Juca: ...Esqueci minha escova de dentes.
> O recruta abre a grade. Leva uns bons dez segundos pra perceber que tem dois.
[shot: heads left=juca right=chico]
[music: gostava_tanto]
Chico Ventania (fraco): Tu demorou, irmão. E engordou. E tá usando a minha jaqueta.
Juca: Tu sumiu sem avisar. Tamo quite.
[shot: heads left=sonia right=zeze]
Sônia Faísca: Demorou também, mas trouxe barulho. Gostei.
Dona Zezé: Me tira desse xilindró antes que eu me acostume com esse colchão.
Lia: Cadê a minha chave? Alguém viu a minha chave?
[clear: preso_sonia preso_zeze preso_lia preso_tiao preso_ademar]
[set: grande_fuga_feita chico_resgatado]
[shot: stage district=porto tod=night at=3000 cam=sky move=rise cars=hero_coupe,cometa_gt,wagon]
> Saíram do cais com gente pendurada em todo carro, e o Rabecão Preto do Brasa acendendo o farol atrás deles.
Sargento Brasa: Fecha o cais! Fecha a porra do cais! QTC pra todo mundo!
[letterbox: off]
Juca: Foi a primeira vez que a rua inteira trabalhou pro mesmo lado. Não ia ser a última.

# ================================================================ depois da fuga: o Major declara guerra

=== major_guerra
on: job_won porto_galpao_sete
if: queda_feita
priority: 15
title: Canal aberto
note: Fury Road: o vilão transforma a perda em ritual público. PROVISÓRIO no chapter 3, logo depois da cena da fuga; quando o trampo existir, trocar por on: job_won porto_galpao_sete. Daqui em diante a morte de parceiro em trampo de história é definitiva (regra da equipe).
[clear: preso_sonia preso_zeze preso_lia preso_tiao preso_ademar]
[set: grande_fuga_feita chico_resgatado]
[shot: heads left=juca right=major_sousa]
[sfx: radio_static]
Major Sousa: Aqui é o Major Sousa, em todas as frequências. Para os que saíram do Galpão Sete esta noite.
Major Sousa: Até hoje eu prendia. A partir de hoje eu não prendo mais ninguém. Não existe mais preso. Existe elemento. E elemento vira baixa.
Major Sousa: Cada um de vocês tem nome, endereço e mãe. Eu tenho tudo isso numa pasta. Segurança nacional.
Sônia Faísca: Ele perdeu o galpão. Agora só sobrou o caderno. E o caderno a gente vai buscar.
[card: Daqui pra frente | Parceiro que cair em trampo não volta.]
[set: major_declarou_guerra]

=== irmaos_de_novo
on: hub
if: grande_fuga_feita !done:aterro_pega_marcao
title: O telhado da oficina
note: Central do Brasil e pornochanchada juntos: ternura e piada de gêmeo. A única cena calma dos irmãos. Planta a fita (As Curvas da Estrada de Santos).
[shot: heads left=juca right=chico]
[music: gostava_tanto]
Chico Ventania: A tua calça não fecha em mim, irmão. Eu nunca achei que ia dizer isso.
Juca: Na cadeia tu emagreceu. Eu engordei de preocupação. Agora a gente tá quase igual.
Chico Ventania: Quase. Tu ainda penteia pro lado errado.
Chico Ventania: A Marlene do teatro... ela...
Juca: Ela achou que era tu. Eu deixei ela achar.
Chico Ventania: Come-quieto. Gostei. Guarda a minha fita no porta-luvas, tá? Um dia tu bota pra mim.
[set: fita_guardada]

=== dj_fuga
on: hub
kind: dj
station: suingue
if: grande_fuga_feita
note: O Zé Agulha comemora sem poder comemorar.
Zé Agulha: Alô, alô, rapaziada! Suingue noventa e quatro e um. Ontem à noite um delegado chamado Deodoro mandou a polícia toda pra Avenida Brasil.
Zé Agulha: Ninguém conhece esse delegado. Que pena. Era um homem de muita visão.
Zé Agulha: Essa vai pra quem voltou pra casa.
[music: maria_fumaca]

# ================================================================ o resto do capítulo 3 (religado à nova estrutura)

=== sonia_planeja_v3
on: chapter 3
if: queda_feita !morto_sonia
priority: 10
title: O ferro-velho, de madrugada
note: Gone in 60 Seconds: o quadro do plano. Agora a Sônia planeja a volta do caderno, não a do Chico.
[shot: heads left=sonia right=juca]
[music: noturno]
Sônia Faísca: O Major tirou o caderno do galpão. Tá num cofre de banco, em algum lugar da cidade. Pra saber qual, a gente aperta onde dói: no dinheiro.
Sônia Faísca: Toda terça de madrugada o dinheiro dele sai do porto num cofre sobre rodas. Se o cofre sumir, ele vai mudar tudo de lugar. E alguém vai ter que dirigir pra ele.
Lia: Canhão no teu carro, Juca. Pesa que nem carroça. Escolhe o que tu leva.
Sônia Faísca: E ninguém fala o nome do Major no telefone. Ninguém.

=== aterro_noturno_intro_v3
on: job_accept aterro_noturno
replaces: aterro_noturno_intro
title: O cofre sobre rodas
note: Fury Road: o comboio é a procissão do vilão. Stand-ins: sem a Sônia, a Zezé planeja; sem a Lia, o Seu Dito arma.
[if: morto_sonia -> zeze_planeja]
Sônia Faísca: Pelo caderno, o dinheiro do Major sai do porto às três e dez. Toda terça. Militar adora horário.
[goto: armas]
[label: zeze_planeja]
Dona Zezé: A Sônia tinha decorado os horários do caderno. Três e dez, toda terça. Eu decorei por ela.
[label: armas]
Ademar: Na frente vai um blindado com canhão lateral. Não fica do lado dele. Nunca.
[if: morto_lia -> dito_arma]
Lia: Coloquei suporte pro canhão e pros foguetes. Se tu tiver. Se não tiver, reza.
[end]
[label: dito_arma]
Seu Dito: Eu mesmo soldei o suporte do canhão. A Lia fazia melhor. Reza.

=== aterro_noturno_outro_v3
on: job_won aterro_noturno
replaces: aterro_noturno_outro
Rádio PX: ...QSL, repito, comboio perdido. Ordem do Major: o material do arquivo vai pro cofre do banco na Atlântica. Hoje.
Sônia Faísca: O caderno. Ele tá mudando o caderno de lugar.
Ademar: Quem dirige pro Major em Copacabana é o Marcão Turbo. Ele sabe qual banco. E o Marcão nunca recusou um pega.

=== major_telefone_v3
on: hub
kind: phone
speaker: Major Sousa
if: done:aterro_noturno !done:aterro_pega_marcao
priority: 5
note: O Agente Secreto. Educado, sem pressa, sabe demais. A escolha só muda o tom; a história segue igual.
[ring]
Major Sousa: Boa noite. É da oficina do senhor Benedito? Ah, é verdade, a oficina não existe mais. Então é de onde o senhor estiver.
Major Sousa: O Juca, não é? O gêmeo. Nos arquivos o senhor aparece pouco. Funcionário de cartório, quatro anos. Nenhuma multa. Um elemento careta.
Major Sousa: O senhor me tirou um galpão, sete presos e um comboio. O caderno o senhor não tira. Ele dorme num lugar onde nem eu entro sem hora marcada.
? "E se eu entrar sem hora marcada?" -> desafia
? Desligar sem dizer nada. -> desliga
[label: desafia]
Juca: E se eu entrar sem hora marcada?
Major Sousa: Aí eu continuo ligando. O senhor ouviu o clique quando atendeu? Vai ouvir sempre.
[set: major_desafiado]
[hangup]
[end]
[label: desliga]
[hangup]
> O telefone toca de novo um minuto depois. Ninguém fala. Só se ouve uma máquina de escrever ao fundo.
[set: major_silencio]

=== aterro_pega_marcao_outro_v3
on: job_won aterro_pega_marcao
replaces: aterro_pega_marcao_outro
note: O Marcão entrega o banco por orgulho ferido. Abre o capítulo 4: a Expropriação.
Marcão Turbo: Tá limpo, tá limpo. Palavra é palavra. Banco Comercial da Guanabara, Posto Seis. Cofre de aluguel duzentos e catorze.
Marcão Turbo: Eu levo o Major lá toda sexta. Ele desce sozinho e volta com a pasta.
Marcão Turbo: E presta atenção: o Major mandou a cidade inteira atrás de vocês. Viatura, rádio-patrulha, barreira. Tudo.
[set: sabe_do_banco]

# ================================================================ o trampo da fuga (quando porto_galpao_sete existir)
# Trocar "on: manual" pelo gatilho do note, e aposentar grande_fuga_cena (replaces).

=== galpao_intro
on: job_accept porto_galpao_sete
title: A grande fuga do Galpão Sete
note: GATILHO: on: job_accept porto_galpao_sete
Seu Dito: Meia-noite em ponto. O Tião e tu no portão. O Surdo na Avenida Brasil. O Zé Agulha no ar.
Ademar: A guarda troca às doze e quatro. Vocês têm onze minutos. Depois eles fecham o cais.
Juca: Onze minutos pra tirar seis pessoas de uma cadeia do Exército.
Tião Cromado: Dá e sobra, bicho. Eu tiro a roupa em menos.

=== galpao_r_start
on: job_start porto_galpao_sete
kind: radio
note: GATILHO: on: job_start porto_galpao_sete (etapa Rabo)
Ademar: A Kombi da guarda saiu da Mauá. Três postes de distância. Sem farol.

=== galpao_r_postos
on: job_event porto_galpao_sete stage_2
kind: radio
note: GATILHO: on: job_event porto_galpao_sete <etapa Postos>
Mestre Surdo: Som na caixa na Avenida Brasil, brother! Já tem mil dançando e trinta brigando!
Zé Agulha: QAP, viaturas, aqui é o doutor Deodoro. Todo mundo pra Avenida Brasil. QSL?

=== galpao_r_cerco
on: job_event porto_galpao_sete stage_3
kind: radio
note: GATILHO: on: job_event porto_galpao_sete <etapa Cerco>
Tião Cromado: Portão no chão! Segura o pátio, Juca, que eu vou buscar as moças!
Lia: Quem abriu a minha cela? Fala que foi tu, Tião, que eu te dou um beijo.

=== galpao_r_ally_hurt
on: job_event porto_galpao_sete crew_hit
kind: radio
note: GATILHO: on: job_event porto_galpao_sete ally_hurt
Sônia Faísca: Tão em cima do Tião! Juca, volta!

=== galpao_r_fuga
on: job_event porto_galpao_sete stage_4
kind: radio
note: GATILHO: on: job_event porto_galpao_sete <etapa Fuga>
Chico Ventania: Tô no banco de trás de um carro que não é meu, com o meu irmão dirigindo feito barbeiro. Que saudade.
Rádio PX: Rabecão Preto em perseguição! Todas as unidades pro cais!

=== galpao_r_win
on: job_event porto_galpao_sete win
kind: radio
note: GATILHO: on: job_event porto_galpao_sete win
Seu Dito: Todo mundo fora. Todo mundo. Eu contei duas vezes.

=== galpao_r_lose
on: job_event porto_galpao_sete lose
kind: radio
note: GATILHO: on: job_event porto_galpao_sete lose
Rádio PX: Fugitivos contidos no cais. Ordem do Major: ninguém sai vivo do pátio.
