# Brasil Blast: mapa do roteiro

Gerado por tools/story_check.tscn. Um beat por linha: gatilho, tipo, condições, primeira fala.

| gatilho | beat | tipo | se | arquivo | começa com |
|---|---|---|---|---|---|
| career_end | epilogo_telefone | scene |  | roteiro/05_capitulo_4.story:128 | Seu Dito: Oficina. ...É. Ele mesmo. Um minuto. |
| chapter:1 | cap1_cartao | scene |  | arco/01_amostras_do_arco.story:9 | Juca: Meu nome é Juca. Na rua ninguém sabe. Pra rua eu sou o irmão do Chico. |
| chapter:2 | cap2_cartao | scene |  | arco/01_amostras_do_arco.story:18 | Juca: O Tião falou demais. O rastro do Chico sobe a ladeira de Santa Teresa. |
| chapter:3 | cap3_resgate_cartao | scene |  | roteiro/08_o_resgate.story:7 | Juca: Na rua, quando levam os teus, tu tem duas escolhas. Esquecer ou ir bus |
| chapter:3 | sonia_planeja_v3 | scene | queda_feita !morto_sonia | roteiro/08_o_resgate.story:151 | Sônia Faísca: O Major tirou o caderno do galpão. Tá num cofre de banco, em algum lug |
| chapter:3 | dj_nome_no_ar | dj |  | arco/01_amostras_do_arco.story:80 | Zé Agulha: Suingue noventa e quatro e um, a rádio que não dorme. Recado pra escut |
| chapter:4 | cap4_cartao_major | scene |  | roteiro/05_capitulo_4.story:7 | Rádio PX: QTC, todas as unidades, ordem do Major: o fastback laranja não sai de  |
| debt_missed:1 | conta_atrasada_1 | phone |  | campanha/00_abertura.story:24 | Seu Dito: Juca, a parcela venceu e eu não vi a cor do dinheiro. Juros de dez por |
| debt_missed:2 | conta_atrasada_2 | phone |  | campanha/00_abertura.story:31 | Seu Dito: Outra parcela, garoto? O teu irmão pelo menos pagava atrasado. Tá na p |
| debt_missed:3 | conta_atrasada_3 | phone |  | campanha/00_abertura.story:38 | Seu Dito: Eu não tomo carro de ninguém, Juca. Mas não respondo pelo Tonhão. Paga |
| debt_paid | conta_zerada_major | phone |  | roteiro/01_abertura.story:266 | Seu Dito: Conta zerada, papo firme. Quem diria, o gêmeo gordinho do Ventania hon |
| hub | o_plano | scene | plano_comecou !grande_fuga_feita | roteiro/08_o_resgate.story:20 | Narrador: O Seu Dito desenhou o Galpão Sete com giz no chão queimado, com as mão |
| hub | major_telefone_v3 | phone | done:aterro_noturno !done:aterro_pega_marcao | roteiro/08_o_resgate.story:189 | Major Sousa: Boa noite. É da oficina do senhor Benedito? Ah, é verdade, a oficina n |
| hub | luto_ademar | scene | morto_ademar !luto_ademar | roteiro/10_equipe.story:154 | Seu Dito: O bar do Caju vai ficar fechado uma semana. Depois abre, que o Ademar  |
| hub | luto_tiao | scene | morto_tiao !luto_tiao | roteiro/10_equipe.story:143 | Mestre Surdo: O barulho agora é com o Trovão Black. Mas ninguém vai fazer barulho ig |
| hub | luto_lia | scene | morto_lia !luto_lia | roteiro/10_equipe.story:132 | Seu Dito: Eu vou soldar. Vai ficar torto. Ela ia rir de mim. |
| hub | luto_zeze | scene | morto_zeze !luto_zeze | roteiro/10_equipe.story:121 | Sônia Faísca: O homem da gráfica só falava com ela. Agora vai ter que falar comigo. |
| hub | luto_sonia | scene | morto_sonia !luto_sonia | roteiro/10_equipe.story:110 | Dona Zezé: Os planos agora são comigo, menino. Eu não sou ela. Mas eu ouvia tudo  |
| hub | salvou_ademar_beat | scene | salvou_ademar aviso_preso_ademar !preso_ademar | roteiro/10_equipe.story:101 | Ademar do Caju: Agora a gente tá quite, meu chapa. Quase. Eu ainda te devo umas caixas |
| hub | salvou_tiao_beat | scene | salvou_tiao aviso_preso_tiao !preso_tiao | roteiro/10_equipe.story:94 | Tião Cromado: Eu não falei nada! Quer dizer, falei do Flamengo. Mas do resto não fal |
| hub | salvou_lia_beat | scene | salvou_lia aviso_preso_lia !preso_lia | roteiro/10_equipe.story:82 | Lia Chave-de-Boca: Tu veio. Achei que tu ia mandar o Tião. |
| hub | salvou_zeze_beat | scene | salvou_zeze aviso_preso_zeze !preso_zeze | roteiro/10_equipe.story:75 | Dona Zezé: Meu filho, o chá daquele homem era uma desgraça. Obrigada. Agora me le |
| hub | salvou_sonia_beat | scene | salvou_sonia aviso_preso_sonia !preso_sonia | roteiro/10_equipe.story:68 | Sônia Faísca: Tu voltou por mim. Ninguém nunca voltou por mim. Não se acostuma. |
| hub | preso_ademar_aviso | scene | grande_fuga_feita preso_ademar !aviso_preso_ademar | roteiro/10_equipe.story:59 | Seu Dito: O Major pegou o Ademar. Pela segunda vez na vida o Ademar tá do lado c |
| hub | preso_tiao_aviso | scene | grande_fuga_feita preso_tiao !aviso_preso_tiao | roteiro/10_equipe.story:51 | Sônia Faísca: Pegaram o Tião. Ele vai falar, Juca. Ele vai falar tudo. Ele é dedo-du |
| hub | preso_lia_aviso | scene | grande_fuga_feita preso_lia !aviso_preso_lia | roteiro/10_equipe.story:43 | Seu Dito: Levaram a Lia. De novo. A menina mal tirou a fuligem do cabelo. |
| hub | preso_zeze_aviso | phone | grande_fuga_feita preso_zeze !aviso_preso_zeze | roteiro/10_equipe.story:32 | Major Sousa: A Dona Zezé está tomando chá na minha sala. Ela reclamou do chá. Recla |
| hub | preso_sonia_aviso | phone | grande_fuga_feita preso_sonia !aviso_preso_sonia | roteiro/10_equipe.story:20 | Major Sousa: A senhora Sônia está conosco de novo. Elemento muito educado. Não diss |
| hub | preso_antes_da_fuga | scene | !grande_fuga_feita !queda_feita preso_tiao !aviso_preso_tiao | roteiro/10_equipe.story:10 | Seu Dito: O Tião dançou. Levaram ele pro cais. O mesmo galpão do teu irmão. Pelo |
| hub | dj_fuga | dj | grande_fuga_feita | roteiro/08_o_resgate.story:138 | Zé Agulha: Alô, alô, rapaziada! Suingue noventa e quatro e um. Ontem à noite um d |
| hub | irmaos_de_novo | scene | grande_fuga_feita !done:aterro_pega_marcao | roteiro/08_o_resgate.story:123 | Chico Ventania: A tua calça não fecha em mim, irmão. Eu nunca achei que ia dizer isso. |
| hub | dj_luto | dj | queda_feita !grande_fuga_feita | roteiro/07_a_queda.story:115 | Zé Agulha: Suingue noventa e quatro e um. Hoje não tem brasa, mora. Hoje eu não v |
| hub | zeze_dinheiro | scene | done:santa_escolta !done:lapa_pega !queda_feita | roteiro/07_a_queda.story:9 | Dona Zezé: O Galpão Sete tem um sargento que vende qualquer coisa. Até preso. Cob |
| hub | paranoia_oficina_major | scene | done:aterro_ultima_fuga !done:ponte_gaviao | roteiro/05_capitulo_4.story:33 | Narrador: O telefone da oficina faz um clique antes de dar linha. Faz isso desde |
| hub | marlene_zeze | scene | marlene_cinema done:santa_escolta !preso_zeze !morto_zeze | roteiro/03_capitulo_2.story:60 | Dona Zezé: A Marlene do Teatro Rival passou aqui. Disse que o Chico voltou mais c |
| hub | jornal_medalha_major | news | done:lapa_getaway !done:lapa_pega | roteiro/03_capitulo_2.story:41 | Juca: Destinação legal. O bar do Ademar. |
| hub | gemeos_jornaleiro | scene | done:prologo_entrega !done:lapa_getaway | roteiro/02_capitulo_1.story:78 | Jornaleiro: Seu Chico! Voltou! Engordou, hein? O senhor tá comendo bem lá onde o s |
| hub | oficina_lia_armas | scene | done:aterro_intercept !done:aterro_pega | roteiro/02_capitulo_1.story:59 | Lia Chave-de-Boca: O teu irmão dava nome de mulher pra tudo. A metralhadora do capô é a N |
| hub | equipe_lia_presa_aviso | phone | preso_lia | equipe/01_lia.story:145 | Seu Dito: Juca. Os homens do Major levaram a Lia. Ninguém fala onde. |
| hub | bigode_engano | phone | tier>=2 !done:aterro_noturno | arco/01_amostras_do_arco.story:101 | Bigode: Chico! Até que enfim, rapaz. Achei que os homens tinham te sumido. |
| job_accept:aterro_intercept | aterro_intercept_intro | scene |  | campanha/01_capitulo_1.story:68 | Ademar do Caju: Uma perua e um furgão blindado saem do porto agora, rumo ao túnel. Uís |
| job_accept:aterro_noturno | aterro_noturno_intro_v3 | scene |  | roteiro/08_o_resgate.story:164 | Sônia Faísca: Pelo caderno, o dinheiro do Major sai do porto às três e dez. Toda ter |
| job_accept:aterro_pega | rival_tiao | scene |  | arco/01_amostras_do_arco.story:45 | Juca: E aí tem o Tião. |
| job_accept:aterro_pega | aterro_pega_intro | scene |  | campanha/01_capitulo_1.story:198 | Tião Cromado: Então o irmão do Chico quer papo? Aqui papo se faz no asfalto, laranji |
| job_accept:aterro_pega_marcao | rival_marcao_major | scene |  | roteiro/06_radio_major.story:4 |  |
| job_accept:aterro_pega_marcao | aterro_pega_marcao_intro_major | scene |  | roteiro/04_capitulo_3.story:15 | Marcão Turbo: O Tião e a Sônia já dançaram, né? Que bonitinho. O Furacão V8 é outra  |
| job_accept:aterro_ultima_fuga | aterro_ultima_fuga_intro_v3 | scene |  | roteiro/09_o_major.story:37 | Chico Ventania: Eu seguro o caderno, tu segura o volante. |
| job_accept:copa_banco | copa_banco_intro | scene |  | roteiro/09_o_major.story:9 | Narrador: Sexta-feira, quatro e meia da tarde. Porta giratória, ar-condicionado, |
| job_accept:final_coronel | final_suburbio_v3 | scene |  | roteiro/09_o_major.story:89 | Narrador: De Madureira veio o caminhão de som do Trovão Black. Atrás dele, a ofi |
| job_accept:final_coronel | final_major_intro | scene |  | roteiro/05_capitulo_4.story:65 | Narrador: O Major Sousa chega de terno de tergal e óculos grossos, cigarro aceso |
| job_accept:lapa_brasa | lapa_brasa_intro | scene |  | campanha/05_extras.story:546 | Narrador: Sargento Brasa. Vinte anos de polícia, nenhuma foto. Dirige o Rabecão  |
| job_accept:lapa_comprador | lapa_comprador_intro | scene |  | campanha/01_capitulo_1.story:119 | Ademar do Caju: O homem do terno tá no Lavradio, num sedã de luxo. Pagou as peruas adi |
| job_accept:lapa_getaway | lapa_getaway_intro | scene |  | campanha/02_capitulo_2.story:7 | Dona Zezé: O irmão do Chico. Ele falava de ti. Dizia que tu dirigia melhor que el |
| job_accept:lapa_pega | rival_sonia_baile | scene |  | arco/01_amostras_do_arco.story:55 | Narrador: Sábado, baile do Trovão Black. A parede de caixas da equipe faz tremer |
| job_accept:lapa_pega | lapa_pega_intro | scene |  | campanha/02_capitulo_2.story:114 | Sônia Faísca: O irmão do Chico. Ele me devia uma revanche. Tu paga por ele. |
| job_accept:lapa_piloto | lapa_piloto_intro | scene |  | campanha/05_extras.story:621 | Ademar do Caju: Uma turma da pesada precisa de piloto bom de braço. Não é contrabando, |
| job_accept:ponte_gaviao | ponte_gaviao_intro_v3 | scene |  | roteiro/09_o_major.story:49 | Lia Chave-de-Boca: Remontei o Cometa do Tião pro Chico. Tem metralhadora, tem foguete e t |
| job_accept:porto_cais | porto_cais_intro | scene |  | campanha/01_capitulo_1.story:170 | Ademar do Caju: Eles vieram pro cais com três carros e sem placa. Meus homens demoram. |
| job_accept:porto_furgao | porto_furgao_intro | scene |  | campanha/01_capitulo_1.story:140 | Ademar do Caju: Os homens do Major passaram na Saúde hoje cedo perguntando por caixote |
| job_accept:porto_galpao_sete | galpao_intro | scene |  | roteiro/08_o_resgate.story:225 | Seu Dito: Meia-noite em ponto. O Tião e tu no portão. O Surdo na Avenida Brasil. |
| job_accept:prologo_entrega | prologo_entrega_intro | scene |  | campanha/01_capitulo_1.story:7 | Seu Dito: Motor de seis cilindros, câmbio de quatro e uma metralhadora no capô q |
| job_accept:santa_escolta | santa_escolta_intro | scene |  | campanha/02_capitulo_2.story:61 | Dona Zezé: Eu dirijo devagar, que o Galaxie é velho e eu também. Tu fica colado e |
| job_event:*:crew_lia_attack | equipe_lia_attack_1 | radio |  | equipe/01_lia.story:18 | Lia Chave-de-Boca: Esse é meu! |
| job_event:*:crew_lia_attack | equipe_lia_attack_2 | radio |  | equipe/01_lia.story:23 | Lia Chave-de-Boca: Vou pelo lado dele! |
| job_event:*:crew_lia_attack | equipe_lia_attack_3 | radio |  | equipe/01_lia.story:28 | Lia Chave-de-Boca: Deixa esse comigo! |
| job_event:*:crew_lia_bait | equipe_lia_bait_1 | radio |  | equipe/01_lia.story:133 | Lia Chave-de-Boca: Ei, vocês! Aqui, ó! Vem pegar a caçamba! |
| job_event:*:crew_lia_down | equipe_lia_down_1 | radio |  | equipe/01_lia.story:73 | Lia Chave-de-Boca: Motor morreu! Juca, me cobre! |
| job_event:*:crew_lia_down | equipe_lia_down_2 | radio |  | equipe/01_lia.story:78 | Lia Chave-de-Boca: Tô parada! Segura eles longe da caçamba! |
| job_event:*:crew_lia_grabbed | equipe_lia_grabbed_1 | radio |  | equipe/01_lia.story:93 | Lia Chave-de-Boca: Juca! Me tiraram do carro! JUCA! |
| job_event:*:crew_lia_hello | equipe_lia_hello_1 | radio |  | equipe/01_lia.story:8 | Lia Chave-de-Boca: Seu Dito mandou eu vir com a caçamba. Tô na tua cola, Juca. |
| job_event:*:crew_lia_hello | equipe_lia_hello_2 | radio |  | equipe/01_lia.story:13 | Lia Chave-de-Boca: Cheguei! A Neusa da caçamba tá carregada. |
| job_event:*:crew_lia_hurry | equipe_lia_hurry_1 | radio |  | equipe/01_lia.story:138 | Lia Chave-de-Boca: Aguenta, Juca! Tô ouvindo o motor do Ademar! |
| job_event:*:crew_lia_kill | equipe_lia_kill_1 | radio |  | equipe/01_lia.story:33 | Lia Chave-de-Boca: Peguei um! Vai pro ferro-velho do Seu Dito. |
| job_event:*:crew_lia_kill | equipe_lia_kill_2 | radio |  | equipe/01_lia.story:38 | Lia Chave-de-Boca: Esse não solda mais! |
| job_event:*:crew_lia_kill | equipe_lia_kill_3 | radio |  | equipe/01_lia.story:43 | Lia Chave-de-Boca: Mais um! |
| job_event:*:crew_lia_out | equipe_lia_out_1 | radio |  | equipe/01_lia.story:98 | Lia Chave-de-Boca: Pulei antes do fogo. Tô inteira, mas a caçamba já era. |
| job_event:*:crew_lia_player_hurt | equipe_lia_player_hurt_1 | radio |  | equipe/01_lia.story:103 | Lia Chave-de-Boca: Juca, tão te furando! |
| job_event:*:crew_lia_player_hurt | equipe_lia_player_hurt_2 | radio |  | equipe/01_lia.story:108 | Lia Chave-de-Boca: Cuidado, tem um atrás de você! |
| job_event:*:crew_lia_praise | equipe_lia_praise_1 | radio |  | equipe/01_lia.story:113 | Lia Chave-de-Boca: Isso, laranjinha! |
| job_event:*:crew_lia_praise | equipe_lia_praise_2 | radio |  | equipe/01_lia.story:118 | Lia Chave-de-Boca: Belo tiro! |
| job_event:*:crew_lia_praise | equipe_lia_praise_3 | radio |  | equipe/01_lia.story:123 | Lia Chave-de-Boca: A Neusa do capô tá cantando bonito. |
| job_event:*:crew_lia_revived | equipe_lia_revived_1 | radio |  | equipe/01_lia.story:83 | Lia Chave-de-Boca: Pegou no tranco! Voltei! |
| job_event:*:crew_lia_revived | equipe_lia_revived_2 | radio |  | equipe/01_lia.story:88 | Lia Chave-de-Boca: Tô de pé, bora! |
| job_event:*:crew_lia_saved | equipe_lia_saved_1 | radio |  | equipe/01_lia.story:63 | Lia Chave-de-Boca: Valeu, Juca! Te devo uma cerveja. |
| job_event:*:crew_lia_saved | equipe_lia_saved_2 | radio |  | equipe/01_lia.story:68 | Lia Chave-de-Boca: Ufa! O Chico não fazia melhor. |
| job_event:*:crew_lia_trouble | equipe_lia_trouble_1 | radio |  | equipe/01_lia.story:48 | Lia Chave-de-Boca: Juca! Tem um na minha cola! |
| job_event:*:crew_lia_trouble | equipe_lia_trouble_2 | radio |  | equipe/01_lia.story:53 | Lia Chave-de-Boca: Tira esse cara de mim, Juca! |
| job_event:*:crew_lia_trouble | equipe_lia_trouble_3 | radio |  | equipe/01_lia.story:58 | Lia Chave-de-Boca: Tão furando a caçamba! |
| job_event:*:crew_lia_win | equipe_lia_win_1 | radio |  | equipe/01_lia.story:128 | Lia Chave-de-Boca: Acabou. Vamo embora antes que chegue mais. |
| job_event:aterro_bondinho:half | aterro_bondinho_r_half | radio |  | campanha/05_extras.story:115 | Sônia Faísca: Metade do Aterro. O túnel tá chegando. |
| job_event:aterro_bondinho:lose | aterro_bondinho_r_lose | radio |  | campanha/05_extras.story:127 | Sônia Faísca: Passou no túnel. Lá se foi o dinheiro. |
| job_event:aterro_bondinho:target_down | aterro_bondinho_r_target_down | radio |  | campanha/05_extras.story:109 | Sônia Faísca: Uma a menos! Continua. |
| job_event:aterro_bondinho:win | aterro_bondinho_r_win | radio |  | campanha/05_extras.story:121 | Sônia Faísca: Nada passou. Esse cofre agora é sucata e fumaça. |
| job_event:aterro_fuga:backup | aterro_fuga_r_backup | radio |  | campanha/05_extras.story:281 | Rádio PX: Reforço chegando pelo Flamengo. |
| job_event:aterro_fuga:half | aterro_fuga_r_half | radio |  | campanha/05_extras.story:293 | Dona Zezé: Já tô vendo o túnel. Não me traz rabo, nem cana. |
| job_event:aterro_fuga:heat_down | aterro_fuga_r_heat_down | radio |  | campanha/05_extras.story:287 | Rádio PX: Perdemos ele de vista na curva... |
| job_event:aterro_fuga:lose | aterro_fuga_r_lose | radio |  | campanha/05_extras.story:305 | Dona Zezé: Perdi a encomenda e a paciência. |
| job_event:aterro_fuga:win | aterro_fuga_r_win | radio |  | campanha/05_extras.story:299 | Dona Zezé: Limpinho. Tu tá ficando famoso, menino. Um pão. |
| job_event:aterro_intercept:half | aterro_intercept_r_half | radio |  | campanha/01_capitulo_1.story:99 | Ademar do Caju: Metade do Aterro. O túnel não espera. |
| job_event:aterro_intercept:lose | aterro_intercept_r_lose | radio |  | campanha/01_capitulo_1.story:111 | Ademar do Caju: Que mancada, rapaz. |
| job_event:aterro_intercept:target_down | aterro_intercept_r_target_down | radio |  | campanha/01_capitulo_1.story:93 | Ademar do Caju: Uma já era. Falta a outra! |
| job_event:aterro_intercept:win | aterro_intercept_r_win | radio |  | campanha/01_capitulo_1.story:105 | Ademar do Caju: Joia. Passa no ferro-velho que eu acerto contigo. |
| job_event:aterro_noturno:half | radio_noturno_nome | radio | juca_ventania | arco/01_amostras_do_arco.story:91 | Rádio PX: QSL, central. Fastback laranja no comboio. Confirmado: é o tal Juca Ve |
| job_event:aterro_noturno:lose | aterro_noturno_r_lose | radio |  | campanha/03_capitulo_3.story:40 | Ademar do Caju: Passaram. Amanhã a gente conversa. |
| job_event:aterro_noturno:target_down | aterro_noturno_r_target_down | radio |  | campanha/03_capitulo_3.story:28 | Ademar do Caju: Uma a menos. Continua! |
| job_event:aterro_noturno:win | aterro_noturno_r_win | radio |  | campanha/03_capitulo_3.story:34 | Ademar do Caju: Nenhuma vitrola chegou. Dançaram. Tá pago. |
| job_event:aterro_pancadaria:half | aterro_pancadaria_r_half | radio |  | campanha/05_extras.story:365 | Bigode: Metade do Aterro. Tem mais vindo. |
| job_event:aterro_pancadaria:hurry | aterro_pancadaria_r_hurry | radio |  | campanha/05_extras.story:371 | Bigode: Vinte segundos, garoto! |
| job_event:aterro_pancadaria:lose | aterro_pancadaria_r_lose | radio |  | campanha/05_extras.story:383 | Bigode: Fraquinho hoje, hein. Isso não vale nem uma centena. |
| job_event:aterro_pancadaria:win | aterro_pancadaria_r_win | radio |  | campanha/05_extras.story:377 | Bigode: Que festa! Deu milhar. Passa na banca pra pegar o teu. |
| job_event:aterro_pega:go | aterro_pega_r_go | radio |  | campanha/01_capitulo_1.story:219 | Tião Cromado: Vai! |
| job_event:aterro_pega:half | aterro_pega_r_half | radio |  | campanha/01_capitulo_1.story:225 | Tião Cromado: Tá me vendo pelo retrovisor, barbeiro? |
| job_event:aterro_pega:lose | aterro_pega_r_lose | radio |  | campanha/01_capitulo_1.story:237 | Tião Cromado: Volta quando tiver motor. |
| job_event:aterro_pega:win | aterro_pega_r_win | radio |  | campanha/01_capitulo_1.story:231 | Tião Cromado: Tá limpo, tá limpo. A chave é tua. |
| job_event:aterro_pega_marcao:go | aterro_pega_marcao_r_go | radio |  | campanha/03_capitulo_3.story:68 | Marcão Turbo: Fogo! |
| job_event:aterro_pega_marcao:half | aterro_pega_marcao_r_half | radio |  | campanha/03_capitulo_3.story:74 | Marcão Turbo: Isso é motor envenenado, moleque! |
| job_event:aterro_pega_marcao:lose | aterro_pega_marcao_r_lose | radio |  | campanha/03_capitulo_3.story:86 | Marcão Turbo: Vai treinar no estacionamento. |
| job_event:aterro_pega_marcao:win | aterro_pega_marcao_r_win | radio |  | campanha/03_capitulo_3.story:80 | Marcão Turbo: Leva. Mas eu volto com outro. |
| job_event:aterro_ultima_fuga:backup | aterro_ultima_fuga_r_backup | radio |  | campanha/04_capitulo_4.story:28 | Rádio PX: QRV, mais duas unidades a caminho da Atlântica! |
| job_event:aterro_ultima_fuga:half | aterro_ultima_fuga_r_half | radio |  | campanha/04_capitulo_4.story:40 | Chico Ventania: Metade de Copacabana. O túnel tá logo ali. |
| job_event:aterro_ultima_fuga:heat_down | aterro_ultima_fuga_r_heat_down | radio |  | campanha/04_capitulo_4.story:34 | Chico Ventania: Esses comeram poeira. Continua. |
| job_event:aterro_ultima_fuga:lose | aterro_ultima_fuga_r_lose | radio |  | campanha/04_capitulo_4.story:52 | Rádio PX: Fastback contido. Os dois ocupantes detidos. |
| job_event:aterro_ultima_fuga:win | aterro_ultima_fuga_r_win | radio |  | campanha/04_capitulo_4.story:46 | Chico Ventania: Túnel! Tá todo mundo pra trás! |
| job_event:copa_reveillon:backup | copa_reveillon_r_backup | radio |  | campanha/05_extras.story:211 | Rádio PX: Todas as unidades da Atlântica, fastback laranja no meio da festa! |
| job_event:copa_reveillon:half | copa_reveillon_r_half | radio |  | campanha/05_extras.story:223 | Chico Ventania: Olha o céu! Metade da praia. |
| job_event:copa_reveillon:heat_down | copa_reveillon_r_heat_down | radio |  | campanha/05_extras.story:217 | Chico Ventania: Perderam a gente no meio dos fogos. Segue. |
| job_event:copa_reveillon:lose | copa_reveillon_r_lose | radio |  | campanha/05_extras.story:235 | Rádio PX: Fastback contido na Atlântica. Bom ano pra nós. |
| job_event:copa_reveillon:win | copa_reveillon_r_win | radio |  | campanha/05_extras.story:229 | Chico Ventania: Túnel! Ano novo, vida nova. |
| job_event:final_coronel:go | final_major_r_go | radio |  | roteiro/05_capitulo_4.story:87 | Major Sousa: Agora. |
| job_event:final_coronel:half | final_major_r_half | radio |  | roteiro/05_capitulo_4.story:93 | Major Sousa: Ainda tem muito Aterro, senhor Juca. Ou é o senhor Chico? Tanto faz. E |
| job_event:final_coronel:half | final_dj_no_ar | dj |  | roteiro/05_capitulo_4.story:111 | Zé Agulha: Voltei, Rio. Me tiraram do ar, mas esqueceram que eu tenho um transmis |
| job_event:final_coronel:lose | final_major_r_lose | radio |  | roteiro/05_capitulo_4.story:105 | Major Sousa: Negativo. Ninguém ganha do Major. Arquivem. |
| job_event:final_coronel:win | final_major_r_win | radio |  | roteiro/05_capitulo_4.story:99 | Major Sousa: ...Anotado. |
| job_event:lapa_arcos:ally_hurt | lapa_arcos_r_ally_hurt | radio |  | campanha/05_extras.story:51 | Ademar do Caju: Tão furando a Kombi! Tira eles de lá! |
| job_event:lapa_arcos:half | lapa_arcos_r_half | radio |  | campanha/05_extras.story:45 | Ademar do Caju: Olha o bonde lá em cima dos Arcos. Metade do caminho. |
| job_event:lapa_arcos:lose | lapa_arcos_r_lose | radio |  | campanha/05_extras.story:63 | Rádio PX: Kombi atingida na Lapa. Fantasias espalhadas pela rua. |
| job_event:lapa_arcos:win | lapa_arcos_r_win | radio |  | campanha/05_extras.story:57 | Ademar do Caju: Chegou! O mestre-sala vai brilhar, e a bateria agradece. |
| job_event:lapa_blindados:lose | lapa_blindados_r_lose_major | radio |  | roteiro/06_radio_major.story:32 | Ademar do Caju: Os blindados passaram. O Major nem precisou olhar pra trás. |
| job_event:lapa_blindados:target_down | lapa_blindados_r_target_down_major | radio |  | roteiro/06_radio_major.story:26 | Ademar do Caju: Um blindado a menos! Dançou. O Major vai ter que preencher formulário. |
| job_event:lapa_blindados:win | lapa_blindados_r_win | radio |  | campanha/05_extras.story:345 | Ademar do Caju: Agora ele vai ter que vir pessoalmente. |
| job_event:lapa_brasa:boss_escape | lapa_brasa_r_boss_escape | radio |  | campanha/05_extras.story:591 | Ademar do Caju: Passou a barreira. Amanhã ele volta, e mais bravo. |
| job_event:lapa_brasa:boss_hidden | lapa_brasa_r_boss_hidden | radio |  | campanha/05_extras.story:567 | Ademar do Caju: Sumiu de novo. Ele conhece essas ruas melhor que tu. |
| job_event:lapa_brasa:boss_phase2 | lapa_brasa_r_boss_phase2 | radio |  | campanha/05_extras.story:579 | Ademar do Caju: Brasa chamou os amigos. Carro preto chegando! |
| job_event:lapa_brasa:boss_phase3 | lapa_brasa_r_boss_phase3 | radio |  | campanha/05_extras.story:585 | Ademar do Caju: Ele tá fugindo pra barreira! Não deixa sair! |
| job_event:lapa_brasa:boss_strike | lapa_brasa_r_boss_strike | radio |  | campanha/05_extras.story:561 | Ademar do Caju: Rabecão na tua cola! Ele saiu da travessa! |
| job_event:lapa_brasa:boss_weak | lapa_brasa_r_boss_weak | radio |  | campanha/05_extras.story:573 | Seu Dito: Na traseira! O estepe e o tanque ficam ali atrás. Bate ali! |
| job_event:lapa_brasa:hurry | lapa_brasa_r_hurry | radio |  | campanha/05_extras.story:597 | Ademar do Caju: O dia tá clareando. Acaba logo com isso. |
| job_event:lapa_brasa:lose | lapa_brasa_r_lose | radio |  | campanha/05_extras.story:609 | Ademar do Caju: O Brasa ganhou essa. Vai pra casa e dá um jeito nessa lata-velha. |
| job_event:lapa_brasa:win | lapa_brasa_r_win | radio |  | campanha/05_extras.story:603 | Ademar do Caju: O Rabecão foi pro ferro-velho. O Brasa vai ter que explicar isso pro M |
| job_event:lapa_cerco:lose | lapa_cerco_r_lose | radio |  | campanha/05_extras.story:325 | Dona Zezé: Perdi a mala e o motorista. Que noite. |
| job_event:lapa_cerco:win | lapa_cerco_r_win | radio |  | campanha/05_extras.story:319 | Dona Zezé: Chegou limpo. Toma, que tu mereceu. |
| job_event:lapa_comboio:half | lapa_comboio_r_half | radio |  | campanha/05_extras.story:255 | Ademar do Caju: Já passaram dos Arcos. Aperta! |
| job_event:lapa_comboio:lose | lapa_comboio_r_lose | radio |  | campanha/05_extras.story:267 | Ademar do Caju: Achei que tu era mais bom de braço. |
| job_event:lapa_comboio:target_down | lapa_comboio_r_target_down | radio |  | campanha/05_extras.story:249 | Ademar do Caju: Menos uma! |
| job_event:lapa_comboio:win | lapa_comboio_r_win | radio |  | campanha/05_extras.story:261 | Ademar do Caju: Serviço de gente grande. O dinheiro tá na oficina. |
| job_event:lapa_getaway:backup | lapa_getaway_r_backup | radio |  | campanha/02_capitulo_2.story:29 | Rádio PX: Mais uma viatura entrando na perseguição. |
| job_event:lapa_getaway:half | lapa_getaway_r_half | radio |  | campanha/02_capitulo_2.story:41 | Dona Zezé: Tô vendo os Arcos daqui. Vem limpo. |
| job_event:lapa_getaway:heat_down | lapa_getaway_r_heat_down | radio |  | campanha/02_capitulo_2.story:35 | Rádio PX: Perdemos o contato visual... QTH desconhecido. |
| job_event:lapa_getaway:lose | lapa_getaway_r_lose | radio |  | campanha/02_capitulo_2.story:53 | Dona Zezé: Esquece meu número. |
| job_event:lapa_getaway:win | lapa_getaway_r_win | radio |  | campanha/02_capitulo_2.story:47 | Dona Zezé: Chegou inteiro e sozinho. Assim que eu gosto. |
| job_event:lapa_pancadaria:half | lapa_pancadaria_r_half | radio |  | campanha/05_extras.story:397 | Bigode: Passou dos Arcos? Continua! |
| job_event:lapa_pancadaria:hurry | lapa_pancadaria_r_hurry | radio |  | campanha/05_extras.story:403 | Bigode: Tá acabando o tempo! |
| job_event:lapa_pancadaria:lose | lapa_pancadaria_r_lose | radio |  | campanha/05_extras.story:415 | Bigode: Na próxima, mais pé na tábua. |
| job_event:lapa_pancadaria:win | lapa_pancadaria_r_win | radio |  | campanha/05_extras.story:409 | Bigode: A Lapa vai falar disso uma semana. |
| job_event:lapa_pega:go | lapa_pega_r_go | radio |  | campanha/02_capitulo_2.story:134 | Sônia Faísca: Agora! |
| job_event:lapa_pega:half | lapa_pega_r_half | radio |  | campanha/02_capitulo_2.story:140 | Sônia Faísca: Nas curvas da Lapa ninguém me pega. |
| job_event:lapa_pega:lose | lapa_pega_r_lose | radio |  | campanha/02_capitulo_2.story:152 | Sônia Faísca: Volta pro Aterro, que lá é reta. |
| job_event:lapa_pega:win | lapa_pega_r_win | radio |  | campanha/02_capitulo_2.story:146 | Sônia Faísca: Tá limpo. Cuida bem dele, que ele é brabo. |
| job_event:lapa_piloto:alarm | lapa_piloto_r_alarm | radio |  | campanha/05_extras.story:649 | Estela: Abre a porta! Abre a porta! Vai, vai! |
| job_event:lapa_piloto:alarm_early | lapa_piloto_r_alarm_early | radio |  | campanha/05_extras.story:655 | Estela: A patrulha! Tu chamou a patrulha! Sai daqui, a gente pula no movimento |
| job_event:lapa_piloto:backup | lapa_piloto_r_backup | radio |  | campanha/05_extras.story:673 | Rádio PX: Atenção todas as viaturas: assalto a banco na Mem de Sá, fastback lara |
| job_event:lapa_piloto:crew_hit | lapa_piloto_r_crew_hit | radio |  | campanha/05_extras.story:667 | Estela: Pegaram um! Dirige direito, porra! |
| job_event:lapa_piloto:escape | lapa_piloto_r_escape | radio |  | campanha/05_extras.story:661 | Estela: Todo mundo dentro. Pisa! |
| job_event:lapa_piloto:heat_down | lapa_piloto_r_heat_down | radio |  | campanha/05_extras.story:679 | Estela: Perderam a gente. Calma agora, devagar até a troca. |
| job_event:lapa_piloto:hurry | lapa_piloto_r_hurry | radio |  | campanha/05_extras.story:685 | Ademar do Caju: A cidade inteira tá na rua atrás de vocês. Acaba logo. |
| job_event:lapa_piloto:wait | lapa_piloto_r_wait | radio |  | campanha/05_extras.story:637 | Estela: Fica frio, motorista. Três minutos. |
| job_event:lapa_piloto:wait_half | lapa_piloto_r_wait_half | radio |  | campanha/05_extras.story:643 | Estela: Metade. Se a patrulha passar, tu tá esperando a namorada. |
| job_event:ponte_comboio:half | ponte_comboio_r_half | radio |  | campanha/05_extras.story:185 | Sônia Faísca: Tá no vão central. Lá embaixo é só água. |
| job_event:ponte_comboio:lose | ponte_comboio_r_lose_major | radio |  | roteiro/06_radio_major.story:20 | Sônia Faísca: Chegaram em Niterói. O Major agora tem arma pra uma guerra. |
| job_event:ponte_comboio:target_down | ponte_comboio_r_target_down | radio |  | campanha/05_extras.story:179 | Sônia Faísca: Um a menos! Cuidado com o canhão. |
| job_event:ponte_comboio:win | ponte_comboio_r_win | radio |  | campanha/05_extras.story:191 | Sônia Faísca: Nenhum chegou em Niterói. O arsenal dele tá no fundo da baía. |
| job_event:ponte_gaviao:half | ponte_gaviao_r_half | radio |  | campanha/04_capitulo_4.story:112 | Dona Zezé: Vão central. Niterói já aparece. |
| job_event:ponte_gaviao:heli_down | dj_gaviao_caiu | dj |  | arco/01_amostras_do_arco.story:162 | Zé Agulha: Gente, eu tô vendo daqui da janela: tem um helicóptero pegando fogo na |
| job_event:ponte_gaviao:heli_down | ponte_gaviao_r_heli_down | radio |  | campanha/04_capitulo_4.story:106 | Chico Ventania: CAIU! O Gavião caiu! |
| job_event:ponte_gaviao:heli_hover | ponte_gaviao_r_heli_hover | radio |  | campanha/04_capitulo_4.story:82 | Chico Ventania: Parou na frente! Agora, agora! |
| job_event:ponte_gaviao:heli_phase2 | ponte_gaviao_r_heli_phase2 | radio |  | campanha/04_capitulo_4.story:94 | Rádio PX: Gavião Um, autorizado o uso de foguetes. |
| job_event:ponte_gaviao:heli_phase3 | ponte_gaviao_r_heli_phase3 | radio |  | campanha/04_capitulo_4.story:100 | Chico Ventania: Tá soltando fumaça! Mais um pouco! |
| job_event:ponte_gaviao:heli_rockets | ponte_gaviao_r_heli_rockets | radio |  | campanha/04_capitulo_4.story:88 | Chico Ventania: Subiu longe... vai mergulhar! Muda de faixa! |
| job_event:ponte_gaviao:lose | ponte_gaviao_r_lose | radio |  | campanha/04_capitulo_4.story:124 | Rádio PX: Gavião Um acompanhando o fastback até Niterói. Unidades em terra, agua |
| job_event:ponte_gaviao:win | ponte_gaviao_r_win | radio |  | campanha/04_capitulo_4.story:118 | Chico Ventania: A ponte é nossa, irmão. |
| job_event:porto_cais:crane | porto_cais_r_crane | radio |  | campanha/05_extras.story:491 | Ademar do Caju: O guindaste soltou a pilha! Sai de baixo! |
| job_event:porto_cais:hurry | porto_cais_r_hurry | radio |  | campanha/05_extras.story:497 | Ademar do Caju: Tô vendo o portão. Mais um pouco! |
| job_event:porto_cais:lose | porto_cais_r_lose | radio |  | campanha/05_extras.story:509 | Ademar do Caju: Levaram os caixotes. E o carro do teu irmão quase foi junto. |
| job_event:porto_cais:win | porto_cais_r_win | radio |  | campanha/05_extras.story:503 | Ademar do Caju: Chegamos. Eles fugiram. E garoto... eles perguntaram pelo fastback lar |
| job_event:porto_furgao:ally_hurt | porto_furgao_r_ally_hurt | radio |  | campanha/05_extras.story:463 | Ademar do Caju: Tão furando a lataria! Tira eles de cima de mim! |
| job_event:porto_furgao:half | porto_furgao_r_half | radio |  | campanha/05_extras.story:457 | Ademar do Caju: Metade do caminho. Ninguém vira a esquina sem tu ver. |
| job_event:porto_furgao:lose | porto_furgao_r_lose | radio |  | campanha/05_extras.story:475 | Ademar do Caju: Pegaram o furgão. Lá se foi a prova. |
| job_event:porto_furgao:win | porto_furgao_r_win | radio |  | campanha/05_extras.story:469 | Ademar do Caju: Chegou. Os caixotes tão no morro, e o Major não sabe onde. |
| job_event:porto_galpao_sete:crew_hit | galpao_r_ally_hurt | radio |  | roteiro/08_o_resgate.story:254 | Sônia Faísca: Tão em cima do Tião! Juca, volta! |
| job_event:porto_galpao_sete:lose | galpao_r_lose | radio |  | roteiro/08_o_resgate.story:273 | Rádio PX: Fugitivos contidos no cais. Ordem do Major: ninguém sai vivo do pátio. |
| job_event:porto_galpao_sete:stage_2 | galpao_r_postos | radio |  | roteiro/08_o_resgate.story:240 | Mestre Surdo: Som na caixa na Avenida Brasil, brother! Já tem mil dançando e trinta  |
| job_event:porto_galpao_sete:stage_3 | galpao_r_cerco | radio |  | roteiro/08_o_resgate.story:247 | Tião Cromado: Portão no chão! Segura o pátio, Juca, que eu vou buscar as moças! |
| job_event:porto_galpao_sete:stage_4 | galpao_r_fuga | radio |  | roteiro/08_o_resgate.story:260 | Chico Ventania: Tô no banco de trás de um carro que não é meu, com o meu irmão dirigin |
| job_event:porto_galpao_sete:win | galpao_r_win | radio |  | roteiro/08_o_resgate.story:267 | Seu Dito: Todo mundo fora. Todo mundo. Eu contei duas vezes. |
| job_event:porto_maracana:backup | porto_maracana_r_backup | radio |  | campanha/05_extras.story:141 | Rádio PX: QAP, viaturas do estádio, fastback suspeito na avenida! |
| job_event:porto_maracana:half | porto_maracana_r_half | radio |  | campanha/05_extras.story:153 | Ademar do Caju: Gol! Ouviu? É a geral do Maracanã. Metade do caminho. |
| job_event:porto_maracana:heat_down | porto_maracana_r_heat_down | radio |  | campanha/05_extras.story:147 | Ademar do Caju: Sumiu do rádio. Segue. |
| job_event:porto_maracana:lose | porto_maracana_r_lose | radio |  | campanha/05_extras.story:165 | Rádio PX: Fastback contido perto do estádio. |
| job_event:porto_maracana:win | porto_maracana_r_win | radio |  | campanha/05_extras.story:159 | Ademar do Caju: Galpão fechado. Envelope seguro. E o jogo acabou empatado. |
| job_event:porto_maua:lose | porto_maua_r_lose_major | radio |  | roteiro/06_radio_major.story:14 | Ademar do Caju: Chegou no galpão. Amanhã esse uísque tá carimbado e na mesa do Major. |
| job_event:porto_maua:surprise | porto_maua_r_surprise | radio |  | campanha/05_extras.story:19 | Ademar do Caju: Ouviu o apito? Desceu mais gente do Major pela rampa! |
| job_event:porto_maua:target_down | porto_maua_r_target_down | radio |  | campanha/05_extras.story:13 | Ademar do Caju: Uma já era. A outra tá correndo entre os contêineres! |
| job_event:porto_maua:win | porto_maua_r_win | radio |  | campanha/05_extras.story:25 | Ademar do Caju: Nenhum uísque chegou. Os estivadores vão brindar com água. |
| job_event:porto_pancadaria:hurry | porto_pancadaria_r_hurry | radio |  | campanha/05_extras.story:430 | Bigode: Vinte segundos! O vigia já tá olhando o relógio. |
| job_event:porto_pancadaria:lose | porto_pancadaria_r_lose | radio |  | campanha/05_extras.story:442 | Bigode: Os contêineres ganharam de ti, hein. |
| job_event:porto_pancadaria:win | porto_pancadaria_r_win | radio |  | campanha/05_extras.story:436 | Bigode: Parecia descarga de navio. Vale o que está escrito: passa aqui pra peg |
| job_event:porto_pedra_sal:hurry | porto_pedra_sal_r_hurry | radio |  | campanha/05_extras.story:525 | Zé Agulha: Último refrão, ouvinte! Corre! |
| job_event:porto_pedra_sal:lose | porto_pedra_sal_r_lose | radio |  | campanha/05_extras.story:537 | Zé Agulha: O disco acabou primeiro. Fica pra próxima, ouvinte. |
| job_event:porto_pedra_sal:win | porto_pedra_sal_r_win | radio |  | campanha/05_extras.story:531 | Zé Agulha: Fechou antes do disco! É uma brasa, mora! A Pedra do Sal te saúda! |
| job_event:prologo_chico:backup | prologo_chico_r_backup_major | radio |  | roteiro/01_abertura.story:246 | Rádio PX: QAP, todas as viaturas. Ordem do Major: fechem o fastback laranja ante |
| job_event:prologo_chico:block | prologo_chico_r_block_major | radio |  | roteiro/01_abertura.story:252 | Chico Ventania: Viatura sem placa na boca do túnel... isso não é polícia, é gente do M |
| job_event:prologo_chico:half | prologo_chico_r_half | radio |  | campanha/00b_noite_do_ventania.story:19 | Chico Ventania: Metade do Aterro. Foguete neles, mina na traseira. Vem! |
| job_event:prologo_chico:lose | prologo_chico_r_lose_major | radio |  | roteiro/01_abertura.story:258 | Rádio PX: Elemento contido. A lata vai pro ferro-velho, o motorista vai pro Majo |
| job_event:prologo_entrega:alarm | prologo_entrega_r_alarm | radio |  | campanha/01_capitulo_1.story:42 | Seu Dito: Encostou na cana? Tá maluco? Se manda daí, garoto! |
| job_event:prologo_entrega:hurry | prologo_entrega_r_hurry | radio |  | campanha/01_capitulo_1.story:48 | Seu Dito: Tá em cima da hora, garoto! Costura esse trânsito! |
| job_event:prologo_entrega:loaded | prologo_entrega_r_loaded | radio |  | campanha/01_capitulo_1.story:36 | Seu Dito: Tudo carregado. Agora desce pro cais, porta do Ademar. |
| job_event:prologo_entrega:lose | prologo_entrega_r_lose | radio |  | campanha/01_capitulo_1.story:60 | Seu Dito: Fechou a porta na tua cara, né? Amanhã tem mais. |
| job_event:prologo_entrega:pickup | prologo_entrega_r_pickup | radio |  | campanha/01_capitulo_1.story:30 | Seu Dito: Um no porta-malas. Vai pro próximo, que o relógio não espera. |
| job_event:prologo_entrega:win | prologo_entrega_r_win | radio |  | campanha/01_capitulo_1.story:54 | Ademar do Caju: Chegou. Na marca. Joia. |
| job_event:santa_corcovado:half | santa_corcovado_r_half | radio |  | campanha/05_extras.story:77 | Dona Zezé: Passou o trem? Então é metade. O Cristo tá te olhando. |
| job_event:santa_corcovado:hurry | santa_corcovado_r_hurry | radio |  | campanha/05_extras.story:83 | Dona Zezé: O céu já tá ficando roxo! Pisa! |
| job_event:santa_corcovado:lose | santa_corcovado_r_lose | radio |  | campanha/05_extras.story:95 | Dona Zezé: Escureceu. Vai sair tudo foto da lua. |
| job_event:santa_corcovado:win | santa_corcovado_r_win | radio |  | campanha/05_extras.story:89 | Dona Zezé: Chegou com sol! O fotógrafo quase chorou. |
| job_event:santa_escolta:ally_hurt | santa_escolta_r_ally_hurt | radio |  | campanha/02_capitulo_2.story:88 | Dona Zezé: Tão me acertando! Cadê tu? |
| job_event:santa_escolta:ambush | santa_escolta_r_ambush | radio |  | campanha/02_capitulo_2.story:94 | Ademar do Caju: Carro parado na ladeira, farol apagado. É emboscada! |
| job_event:santa_escolta:half | santa_escolta_r_half | radio |  | campanha/02_capitulo_2.story:82 | Dona Zezé: Metade da ladeira. Meu coração não aguenta isso. |
| job_event:santa_escolta:lose | santa_escolta_r_lose | radio |  | campanha/02_capitulo_2.story:106 | Rádio PX: Galaxie branco abatido na ladeira. Ninguém viu nada. QSL. |
| job_event:santa_escolta:win | santa_escolta_r_win | radio |  | campanha/02_capitulo_2.story:100 | Dona Zezé: Cheguei! Inteira. Quase. |
| job_lost:aterro_intercept | aterro_intercept_perdeu | scene |  | roteiro/02_capitulo_1.story:45 | Ademar do Caju: As peruas chegaram no túnel e o uísque chegou no Major. Amanhã ele ven |
| job_lost:aterro_noturno | aterro_noturno_perdeu | scene |  | roteiro/04_capitulo_3.story:24 | Ademar do Caju: O cofre passou. Amanhã a gente conversa. Hoje eu tenho que fingir que  |
| job_lost:aterro_pega | aterro_pega_perdeu | scene |  | roteiro/02_capitulo_1.story:51 | Tião Cromado: Volta quando tiver motor, barbeiro. E cabelo de piloto. |
| job_lost:aterro_pega_marcao | aterro_pega_marcao_perdeu | scene |  | roteiro/04_capitulo_3.story:30 | Marcão Turbo: Vai treinar no estacionamento do Maracanã, moleque. Em dia sem jogo. |
| job_lost:aterro_ultima_fuga | aterro_ultima_fuga_perdeu | scene |  | roteiro/05_capitulo_4.story:25 | Rádio PX: Fastback contido em Copacabana. Os dois ocupantes detidos. Ordem do Ma |
| job_lost:final_coronel | final_coronel_perdeu | scene |  | roteiro/05_capitulo_4.story:120 | Seu Dito: A Viúva passou. Levanta, lava o rosto, e volta lá. O Major não vai emb |
| job_lost:lapa_getaway | lapa_getaway_perdeu | scene |  | roteiro/03_capitulo_2.story:21 | Dona Zezé: Trouxe a cana na minha porta. O Chico nunca fez isso comigo. Nem bêbad |
| job_lost:lapa_pega | lapa_pega_perdeu | scene |  | roteiro/03_capitulo_2.story:33 | Sônia Faísca: Barbeiro. O Chico pelo menos perdia bonito. Volta pro Aterro, que lá é |
| job_lost:ponte_gaviao | ponte_gaviao_perdeu | scene |  | roteiro/05_capitulo_4.story:57 | Rádio PX: Gavião acompanhando o fastback até Niterói. A gráfica foi fechada. Ord |
| job_lost:porto_cais | porto_cais_perdeu | scene |  | campanha/01_capitulo_1.story:189 | Ademar do Caju: Levaram tudo. E anotaram a placa do teu carro, garoto. |
| job_lost:porto_furgao | porto_furgao_perdeu | scene |  | campanha/01_capitulo_1.story:160 | Ademar do Caju: Levaram o furgão e os caixotes. Amanhã a prova tá carimbada de novo, n |
| job_lost:prologo_entrega | prologo_entrega_perdeu | scene |  | roteiro/02_capitulo_1.story:39 | Seu Dito: O Ademar fechou a porta na tua cara? O Chico fazia esse trecho comendo |
| job_lost:santa_escolta | santa_escolta_perdeu | scene |  | roteiro/03_capitulo_2.story:27 | Seu Dito: A Zezé saiu do Galaxie andando, graças a Deus. Mas disse que da próxim |
| job_start:* | radio_bigode_confusao | radio | bigode_acha_chico tier>=2 | arco/01_amostras_do_arco.story:123 | Rádio PX: Atenção: o fastback laranja voltou à rua. Fonte do jogo do bicho diz q |
| job_start:aterro_bondinho | aterro_bondinho_r_start | radio |  | campanha/05_extras.story:103 | Sônia Faísca: Tão na tua frente. Olha pra cima depois: o bondinho é a melhor vista d |
| job_start:aterro_fuga | aterro_fuga_r_start | radio |  | campanha/05_extras.story:275 | Rádio PX: Todas as viaturas: Ventania laranja no Aterro, sentido túnel! |
| job_start:aterro_intercept | aterro_intercept_r_start | radio |  | campanha/01_capitulo_1.story:87 | Ademar do Caju: Elas estão na tua frente. Pisa. |
| job_start:aterro_noturno | aterro_noturno_r_start | radio |  | campanha/03_capitulo_3.story:22 | Ademar do Caju: Tão de farol apagado. Procura o brilho da caçamba. |
| job_start:aterro_pancadaria | aterro_pancadaria_r_start | radio |  | campanha/05_extras.story:359 | Bigode: Tão aí na frente. No muque, hein! |
| job_start:aterro_pega | aterro_pega_r_start | radio |  | campanha/01_capitulo_1.story:213 | Tião Cromado: Três, dois, um... e não chora quando comer poeira. |
| job_start:aterro_pega_marcao | aterro_pega_marcao_r_start | radio |  | campanha/03_capitulo_3.story:62 | Marcão Turbo: Escuta esse ronco e já pode chorar. |
| job_start:aterro_pega_marcao | radio_major_lembra | radio | major_desafiado | roteiro/04_capitulo_3.story:6 | Rádio PX: QTC pro fastback laranja, recado do Major: ele continua ligando. |
| job_start:aterro_ultima_fuga | aterro_ultima_fuga_r_start | radio |  | campanha/04_capitulo_4.story:22 | Chico Ventania: Vai, vai, vai! |
| job_start:copa_reveillon | copa_reveillon_r_start | radio |  | campanha/05_extras.story:205 | Chico Ventania: Feliz ano novo, irmão. Agora pisa! |
| job_start:final_coronel | final_major_r_start | radio |  | roteiro/05_capitulo_4.story:81 | Major Sousa: Pode rezar, rapaz. Eu espero. |
| job_start:lapa_arcos | lapa_arcos_r_start | radio |  | campanha/05_extras.story:39 | Ademar do Caju: A Kombi saiu. Fica colado, que esses malandros não respeitam nem fanta |
| job_start:lapa_blindados | lapa_blindados_r_start | radio |  | campanha/05_extras.story:333 | Ademar do Caju: Os dois tão na tua frente. Não emparelha com canhão apontado. |
| job_start:lapa_brasa | lapa_brasa_r_start | radio |  | campanha/05_extras.story:555 | Ademar do Caju: Ele tá nessas ruas, de farol apagado. Escuta o motor, olha as travessa |
| job_start:lapa_cerco | lapa_cerco_r_start | radio |  | campanha/05_extras.story:313 | Rádio PX: Atenção todas as viaturas: Ventania laranja em Santa Teresa, atirem no |
| job_start:lapa_comboio | lapa_comboio_r_start | radio |  | campanha/05_extras.story:243 | Ademar do Caju: Três dessa vez. A escolta atira primeiro e pergunta depois. |
| job_start:lapa_getaway | lapa_getaway_r_start | radio |  | campanha/02_capitulo_2.story:23 | Rádio PX: Atenção viaturas, Ventania laranja saindo da Mem de Sá! |
| job_start:lapa_pancadaria | lapa_pancadaria_r_start | radio |  | campanha/05_extras.story:391 | Bigode: Lapa é parede pra todo lado. Aproveita. |
| job_start:lapa_pega | lapa_pega_r_start | radio |  | campanha/02_capitulo_2.story:128 | Sônia Faísca: Olha o tamanho do meu carro e o tamanho do teu ego. |
| job_start:lapa_piloto | lapa_piloto_r_start | radio |  | campanha/05_extras.story:631 | Ademar do Caju: Para na porta do banco e espera. Não buzina, não desliga, não olha pra |
| job_start:ponte_comboio | ponte_comboio_r_start | radio |  | campanha/05_extras.story:173 | Sônia Faísca: Passaram o pedágio. Na ponte não tem pra onde correr. |
| job_start:ponte_gaviao | ponte_gaviao_r_start | radio |  | campanha/04_capitulo_4.story:76 | Chico Ventania: Lá vem ele, por trás! Segura a pista. |
| job_start:porto_cais | porto_cais_r_start | radio |  | campanha/05_extras.story:485 | Ademar do Caju: Tão entrando pelos dois portões. Aguenta! |
| job_start:porto_furgao | porto_furgao_r_start | radio |  | campanha/05_extras.story:451 | Ademar do Caju: Sobe devagar comigo. Qualquer carro preto saindo de travessa, tu chega |
| job_start:porto_galpao_sete | galpao_r_start | radio |  | roteiro/08_o_resgate.story:234 | Ademar do Caju: A Kombi da guarda saiu da Mauá. Três postes de distância. Sem farol. |
| job_start:porto_maracana | porto_maracana_r_start | radio |  | campanha/05_extras.story:135 | Ademar do Caju: A torcida tá cantando. Ninguém vai ouvir teu motor. Vai! |
| job_start:porto_maua | porto_maua_r_start | radio |  | campanha/05_extras.story:7 | Ademar do Caju: Tão no pátio, debaixo dos guindastes. Entra pelo portão e cola nelas. |
| job_start:porto_pancadaria | porto_pancadaria_r_start | radio |  | campanha/05_extras.story:424 | Bigode: Tão rodando o pátio. Contêiner não perdoa: usa. |
| job_start:porto_pedra_sal | porto_pedra_sal_r_start | radio |  | campanha/05_extras.story:519 | Zé Agulha: O disco tá na vitrola, rapaziada! Quatro esquinas, ordem tua. |
| job_start:prologo_chico | prologo_chico_r_start | radio |  | campanha/00b_noite_do_ventania.story:7 | Chico Ventania: Pé na tábua, Ventania. Túnel ou nada. |
| job_start:prologo_entrega | prologo_entrega_r_start | radio |  | campanha/01_capitulo_1.story:24 | Seu Dito: Vai, vai! O Ademar fecha às cinco em ponto. |
| job_start:santa_corcovado | santa_corcovado_r_start | radio |  | campanha/05_extras.story:71 | Dona Zezé: Vai, menino! O sol não espera ninguém. |
| job_start:santa_escolta | santa_escolta_r_start | radio |  | campanha/02_capitulo_2.story:76 | Dona Zezé: Tô saindo. Fica do meu lado, ouviu? |
| job_won:aterro_bondinho | aterro_bondinho_outro | scene |  | roteiro/04_capitulo_3.story:42 | Sônia Faísca: O cofre da Urca afundou no Aterro e o bondinho nem balançou. Página qu |
| job_won:aterro_fuga | aterro_fuga_outro | scene |  | roteiro/03_capitulo_2.story:73 | Dona Zezé: Entrou no túnel limpo. Tô começando a gostar de ti, e isso nunca é bom |
| job_won:aterro_intercept | aterro_intercept_outro_major | scene |  | roteiro/02_capitulo_1.story:8 | Seu Dito: Olha o carimbo nesses caixotes. "Delegacia do Porto". Mercadoria apree |
| job_won:aterro_noturno | aterro_noturno_outro_v3 | scene |  | roteiro/08_o_resgate.story:182 | Rádio PX: ...QSL, repito, comboio perdido. Ordem do Major: o material do arquivo |
| job_won:aterro_pega | aterro_pega_outro_major | scene |  | roteiro/02_capitulo_1.story:23 | Tião Cromado: Tá limpo, tá limpo, bicho. O carro é teu. Mas escuta: o Chico não fugi |
| job_won:aterro_pega_marcao | aterro_pega_marcao_outro_v3 | scene |  | roteiro/08_o_resgate.story:213 | Marcão Turbo: Tá limpo, tá limpo. Palavra é palavra. Banco Comercial da Guanabara, P |
| job_won:aterro_ultima_fuga | aterro_ultima_fuga_outro_major | scene |  | roteiro/05_capitulo_4.story:18 | Chico Ventania: Limpo. Nunca vi ninguém dirigir assim. Nem eu. |
| job_won:copa_banco | copa_banco_outro | scene |  | roteiro/09_o_major.story:28 | Narrador: Três minutos e cinquenta. A Estela saiu com uma pasta de couro. Dentro |
| job_won:copa_reveillon | copa_reveillon_outro | scene | done:aterro_ultima_fuga | roteiro/05_capitulo_4.story:154 | Chico Ventania: Feliz ano novo, irmão. Meio milhão de gente de branco e ninguém viu a  |
| job_won:copa_reveillon | copa_reveillon_outro_sem_chico | scene | !done:aterro_ultima_fuga | roteiro/05_capitulo_4.story:161 | Sônia Faísca: Feliz ano novo, Juca. A última remessa do Major virou fogos de artifíc |
| job_won:final_coronel | final_major_outro_v3 | scene |  | roteiro/09_o_major.story:117 | Narrador: A Viúva Negra queimou na boca do túnel. O Major Sousa saiu dela vivo e |
| job_won:lapa_arcos | lapa_arcos_outro | scene |  | roteiro/03_capitulo_2.story:86 | Mestre Surdo: A fantasia chegou inteira e o mestre-sala vai desfilar, brother. A Lap |
| job_won:lapa_blindados | lapa_blindados_outro | scene |  | roteiro/05_capitulo_4.story:146 | Ademar do Caju: Os dois blindados foram pro ferro-velho na Avenida Brasil. Agora o Maj |
| job_won:lapa_cerco | lapa_cerco_outro | scene |  | roteiro/04_capitulo_3.story:38 | Dona Zezé: Desceu Santa Teresa com a mala e sem farda atrás. A rádio-patrulha ain |
| job_won:lapa_comboio | lapa_comboio_outro | scene |  | roteiro/03_capitulo_2.story:77 | Ademar do Caju: Nenhuma perua chegou no fim da Lapa. O Major vai ter que comprar uísqu |
| job_won:lapa_comprador | lapa_comprador_outro | scene |  | campanha/01_capitulo_1.story:130 | Juca: Uma garagem cheia, Seu Dito. Caixote até o teto, tudo com o carimbo da |
| job_won:lapa_getaway | lapa_getaway_outro_major | scene |  | roteiro/03_capitulo_2.story:8 | Dona Zezé: Bom. O pacote era jornal velho. O teste era tu. |
| job_won:lapa_pancadaria | lapa_pancadaria_outro | scene |  | roteiro/03_capitulo_2.story:90 | Bigode: Contei as cabeças. Vale o que está escrito: tá pago. Tu bate igualzinh |
| job_won:lapa_pega | a_queda | scene |  | roteiro/07_a_queda.story:34 | Sônia Faísca: Tá, tu é bom de braço. O besouro é teu, cuida dele. |
| job_won:lapa_piloto | lapa_piloto_outro | scene |  | roteiro/07_a_queda.story:22 | Estela: Bom de braço, motorista. Melhor do que o teu irmão, e olha que ele era |
| job_won:ponte_comboio | ponte_comboio_outro | scene |  | roteiro/05_capitulo_4.story:150 | Sônia Faísca: O arsenal do Major não chegou em Niterói. Chegou no fundo da baía. Os  |
| job_won:ponte_gaviao | ponte_gaviao_outro_v3 | scene |  | roteiro/09_o_major.story:70 | Narrador: O Gavião do Major caiu no meio da ponte e queimou até o fim da tarde.  |
| job_won:porto_cais | porto_cais_outro | scene |  | campanha/01_capitulo_1.story:181 | Ademar do Caju: Fugiram. Mas olha o que um deles gritou pro outro: "o fastback laranja |
| job_won:porto_cais | equipe_lia_salvou_cais | scene | salvou_lia !preso_lia | equipe/01_lia.story:155 | Lia Chave-de-Boca: Lá no cais, quando aquele sedan grudou em mim... valeu. Não conta pro  |
| job_won:porto_furgao | porto_furgao_outro | scene |  | campanha/01_capitulo_1.story:152 | Ademar do Caju: Tá tudo lá em cima. O Major não sabe onde, e quem sabe não fala. |
| job_won:porto_galpao_sete | major_guerra | scene | queda_feita | roteiro/08_o_resgate.story:106 | Major Sousa: Aqui é o Major Sousa, em todas as frequências. Para os que saíram do G |
| job_won:porto_maracana | porto_maracana_outro | scene |  | roteiro/04_capitulo_3.story:46 | Ademar do Caju: O envelope da bilheteria tá contigo e o Major tá sem troco. E o estádi |
| job_won:porto_maua | porto_maua_outro | scene |  | roteiro/04_capitulo_3.story:53 | Ademar do Caju: O uísque do navio não chegou no galpão. Chegou no meu boteco, na moita |
| job_won:prologo_entrega | prologo_entrega_outro | scene |  | campanha/01_capitulo_1.story:17 | Ademar do Caju: Então tu é o irmão do Chico. Tem a mesma cara de quem dirige rápido de |
| job_won:santa_corcovado | santa_corcovado_outro | scene |  | roteiro/03_capitulo_2.story:81 | Dona Zezé: O fotógrafo chegou antes do sol. Disse que fotografou o teu carro subi |
| job_won:santa_escolta | santa_escolta_outro | scene |  | campanha/02_capitulo_2.story:69 | Dona Zezé: Viva. E com a maquiagem no lugar. O Chico tinha razão sobre ti. |
| manual | grande_fuga_cena | scene | !grande_fuga_feita | roteiro/08_o_resgate.story:60 | Seu Dito: Não deu tempo de desenhar bonito, então escuta: o Tião e tu no portão, |
| manual | abertura_montagem | scene |  | roteiro/01_abertura.story:82 | Narrador: Rio de Janeiro, 1974. Asfalto novo, ponte nova, túnel novo. E cada ped |
| new_career | abertura_oficina | scene |  | roteiro/01_abertura.story:217 | Narrador: Na boca do túnel, uma viatura sem placa fechou a pista. Ninguém viu o  |
| prologue | abertura_akira | scene |  | roteiro/01_abertura.story:10 | Juca: Esse aí é o meu irmão. Na rua ele era uma brasa. Em casa ele era o que |
| tier:2 | dj_laranjinha | dj |  | roteiro/02_capitulo_1.story:102 | Zé Agulha: Alô, alô, rapaziada! Suingue noventa e quatro e um. A escuta da políci |
| tier:3 | cinzas_oficina | scene | queda_feita | roteiro/07_a_queda.story:99 | Narrador: De manhã sobrou o esqueleto do galpão, o cheiro de óleo queimado e o V |
