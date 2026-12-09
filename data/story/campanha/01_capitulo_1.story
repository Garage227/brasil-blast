# Capítulo 1 — O Ventania
# Convertido de data/missions/*.tres: intro (job_accept), outro (job_won) e rádio de cada trampo.
# Formato: docs/STORY_FORMAT.md. Valide com: godot --headless res://tools/story_check.tscn

# ---------------------------------------------------------------- A primeira entrega (prologo_entrega)

=== prologo_entrega_intro
on: job_accept prologo_entrega
kind: scene
title: A primeira entrega
[shot: stage district=oficina tod=noon cam=wide move=push cars=hero_coupe wear=0.6 people=seu_dito,juca]
Seu Dito: Motor de seis cilindros, câmbio de quatro e uma metralhadora no capô que o Chico nunca me explicou. Cuidado com ela.
Seu Dito: Hoje é só entrega. Três caixotes, três armazéns da Saúde, a ordem tu escolhe. Tudo na porta do Ademar, no cais.
Seu Dito: Cada caixote no porta-malas te dá um tempinho a mais, mas o carro fica pesado. E tem uma rádio-patrulha rodando o bairro: não encosta nela.
Seu Dito: Segura o carro nas curvas, que ele é pesado. Pisa fundo saindo delas e a traseira vem junto. Isso não é defeito, é tocada.

=== prologo_entrega_outro
on: job_won prologo_entrega
kind: scene
Ademar: Então tu é o irmão do Chico. Tem a mesma cara de quem dirige rápido demais.
Ademar: O Chico me fazia uns serviços. Peruas de muamba, gente que não paga imposto nem respeito. Ele parava elas no Aterro.
Ademar: Tô com um bico desses agora. Paga bem, e o que sobrar no asfalto é teu pra levar pro Seu Dito.

=== prologo_entrega_r_start
on: job_start prologo_entrega
kind: radio
note: início
Seu Dito: Vai, vai! O Ademar fecha às cinco em ponto.

=== prologo_entrega_r_pickup
on: job_event prologo_entrega pickup
kind: radio
note: pegou um caixote
Seu Dito: Um no porta-malas. Vai pro próximo, que o relógio não espera.

=== prologo_entrega_r_loaded
on: job_event prologo_entrega loaded
kind: radio
note: carregou os três
Seu Dito: Tudo carregado. Agora desce pro cais, porta do Ademar.

=== prologo_entrega_r_alarm
on: job_event prologo_entrega alarm
kind: radio
note: bateu na patrulha
Seu Dito: Encostou na cana? Tá maluco? Se manda daí, garoto!

=== prologo_entrega_r_hurry
on: job_event prologo_entrega hurry
kind: radio
note: tempo acabando
Seu Dito: Tá em cima da hora, garoto! Costura esse trânsito!

=== prologo_entrega_r_win
on: job_event prologo_entrega win
kind: radio
note: venceu
Ademar: Chegou. Na marca. Joia.

=== prologo_entrega_r_lose
on: job_event prologo_entrega lose
kind: radio
note: perdeu
Seu Dito: Fechou a porta na tua cara, né? Amanhã tem mais.

# ---------------------------------------------------------------- Peruas do contrabando (aterro_intercept)

=== aterro_intercept_intro
on: job_accept aterro_intercept
kind: scene
title: Peruas do contrabando
[shot: stage district=oficina tod=noon cam=insert on=phone cars=hero_coupe wear=0.6]
[ring]
[shot: stage district=oficina tod=noon cam=phone spot=phone cars=hero_coupe wear=0.6 people=juca,seu_dito]
Ademar: Uma perua e um furgão blindado saem do porto agora, rumo ao túnel. Uísque, cigarro, vitrola. Coisa que não paga imposto.
Ademar: A escolta anda em sedã vermelho, com um atirador no banco do carona. Eles gostam de encostar do lado. Não deixa.
Seu Dito: A metralhadora do capô vira só um pouquinho. Mira um pouco à frente de quem corre: a bala demora a chegar.
Seu Dito: E quando um carro desses virar sucata, passa por cima da caixa amarela. Peça boa vem da rua, não da loja.

=== aterro_intercept_outro
on: job_won aterro_intercept
kind: scene
Seu Dito: Olha o carimbo nesses caixotes, garoto. "Delegacia do Porto". Mercadoria apreendida que nunca chegou no depósito.
Ademar: Coisa do Major. Ele prende a muamba de manhã e revende de noite. O Chico sabia disso.
Ademar: Alguém já tinha pago por essa carga. Um sujeito de terno, na Lapa. Quero saber pra onde ele leva o resto.

=== aterro_intercept_r_start
on: job_start aterro_intercept
kind: radio
note: início
Ademar: Elas estão na tua frente. Pisa.

=== aterro_intercept_r_target_down
on: job_event aterro_intercept target_down
kind: radio
note: alvo destruído
Ademar: Uma já era. Falta a outra!

=== aterro_intercept_r_half
on: job_event aterro_intercept half
kind: radio
note: metade do caminho
Ademar: Metade do Aterro. O túnel não espera.

=== aterro_intercept_r_win
on: job_event aterro_intercept win
kind: radio
note: venceu
Ademar: Joia. Passa no ferro-velho que eu acerto contigo.

=== aterro_intercept_r_lose
on: job_event aterro_intercept lose
kind: radio
note: perdeu
Ademar: Que mancada, rapaz.

# ---------------------------------------------------------------- O comprador (lapa_comprador)

=== lapa_comprador_intro
on: job_accept lapa_comprador
kind: scene
title: O comprador
[shot: stage district=oficina tod=noon cam=insert on=phone cars=hero_coupe wear=0.6]
[ring]
[shot: stage district=oficina tod=noon cam=phone spot=phone cars=hero_coupe wear=0.6 people=juca,seu_dito]
Ademar: O homem do terno tá no Lavradio, num sedã de luxo. Pagou as peruas adiantado, com nota novinha.
Ademar: Fica longe, mas não perde ele. Se ele te ver no retrovisor, some e leva a carga junto.
Seu Dito: E nada de tiro, Juca. Hoje tu é sombra.

=== lapa_comprador_outro
on: job_won lapa_comprador
kind: scene
Juca: Uma garagem cheia, Seu Dito. Caixote até o teto, tudo com o carimbo da Delegacia do Porto.
Seu Dito: Então é isso: o Major apreende de manhã, guarda na Lapa e revende de noite. E os homens dele vigiam a porta.
Ademar: O Chico sabia dessa garagem. E eu tenho três caixotes desses no meu galpão, comprados de boa-fé. Agora eles são prova. E perigo.

# ---------------------------------------------------------------- O furgão do Ademar (porto_furgao)
# Mission Builder Manual 2026-12-08, ch1 slot 4 (Escalation), S2. PLACEHOLDER lines: Daniel writes the script.

=== porto_furgao_intro
on: job_accept porto_furgao
kind: scene
title: O furgão do Ademar
note: Escalada. Os caixotes carimbados viram prova, e o Major quer a prova de volta. Juca escolhe um lado.
[shot: stage district=oficina tod=noon cam=insert on=phone cars=hero_coupe wear=0.6]
[ring]
[shot: stage district=oficina tod=noon cam=phone spot=phone cars=hero_coupe wear=0.6 people=juca,seu_dito]
Ademar: Os homens do Major passaram na Saúde hoje cedo perguntando por caixote carimbado. De porta em porta.
Ademar: Meu furgão leva tudo morro acima, pra um lugar que nem a polícia sobe. Tu vai do lado. Carro preto saindo de travessa, tu chega nele primeiro.
Seu Dito: Furgão é lento e grande, Juca. Tu é que tem que ser rápido por ele.

=== porto_furgao_outro
on: job_won porto_furgao
kind: scene
note: Respiro curto. A prova está escondida; o Major vai responder no cais.
Ademar: Tá tudo lá em cima. O Major não sabe onde, e quem sabe não fala.
Juca: E agora?
Ademar: Agora ele vai procurar quem ajudou. E tu andou de laranja pela Saúde inteira.

=== porto_furgao_perdeu
on: job_lost porto_furgao
kind: scene
once: no
note: A derrota tem custo de história: a prova voltou para o Major.
Ademar: Levaram o furgão e os caixotes. Amanhã a prova tá carimbada de novo, num depósito da polícia.

# ---------------------------------------------------------------- Cerco no Cais (porto_cais)
# Ch1 slot 5 (Set piece), S3: the turn. PLACEHOLDER lines.

=== porto_cais_intro
on: job_accept porto_cais
kind: scene
title: Cerco no Cais
note: O Major responde com força. Primeira vez que os homens dele vêm atrás do Juca, e não da carga.
[shot: stage district=oficina tod=noon cam=insert on=phone cars=hero_coupe wear=0.6]
[ring]
[shot: stage district=oficina tod=noon cam=phone spot=phone cars=hero_coupe wear=0.6 people=juca,seu_dito]
Ademar: Eles vieram pro cais com três carros e sem placa. Meus homens demoram. Segura o pátio até a gente chegar.
Seu Dito: Os contêineres são teu escudo, garoto. E cuidado com o guindaste: ele não para pra ninguém.

=== porto_cais_outro
on: job_won porto_cais
kind: scene
note: A virada. Eles não procuravam os caixotes: procuravam o carro do Chico. O fio leva ao Tião.
Ademar: Fugiram. Mas olha o que um deles gritou pro outro: "o fastback laranja, é esse".
Juca: Eles conhecem o carro.
Seu Dito: Conhecem o carro e quem dirigia. Quem viu o Chico por último foi o Tião Cromado. Tá na hora de tu conversar com ele.

=== porto_cais_perdeu
on: job_lost porto_cais
kind: scene
once: no
note: Perder o cais custa caro: a oficina fica marcada.
Ademar: Levaram tudo. E anotaram a placa do teu carro, garoto.

# ---------------------------------------------------------------- Pega com o Tião Cromado (aterro_pega)

=== aterro_pega_intro
on: job_accept aterro_pega
kind: scene
title: Pega com o Tião Cromado
Tião Cromado: Então o irmão do Chico quer papo? Aqui papo se faz no asfalto, laranjinha.
Tião Cromado: Do Monumento até o túnel, sem tiro. Se tu ganhar, leva o Cometa e o que eu sei. Se perder, o Ventania é meu.
Seu Dito: Pega não é guerra: arma travada. É curva, freio e coragem. E o Cometa dele tem mais motor que o teu.

=== aterro_pega_outro
on: job_won aterro_pega
kind: scene
Tião Cromado: Tá bom, tá bom. O carro é teu. Mas escuta: o Chico não fugiu.
Tião Cromado: Naquela noite ele correu com um carro preto do Major. Ganhou. E aí uma viatura sem placa fechou ele na saída do túnel.
Tião Cromado: Quem sabe o resto é a Dona Zezé, lá em Santa Teresa. O Chico carregava umas coisas pra ela.

=== aterro_pega_r_start
on: job_start aterro_pega
kind: radio
note: início
Tião: Três, dois, um... e não chora quando comer poeira.

=== aterro_pega_r_go
on: job_event aterro_pega go
kind: radio
note: largada
Tião: Vai!

=== aterro_pega_r_half
on: job_event aterro_pega half
kind: radio
note: metade do caminho
Tião: Tá me vendo pelo retrovisor, barbeiro?

=== aterro_pega_r_win
on: job_event aterro_pega win
kind: radio
note: venceu
Tião: Tá limpo, tá limpo. A chave é tua.

=== aterro_pega_r_lose
on: job_event aterro_pega lose
kind: radio
note: perdeu
Tião: Volta quando tiver motor.

