# ROTEIRO DE TRABALHO v0.3 — A equipe: presos, resgatados e mortos
# O sistema de parceiros liga preso_<id>, morto_<id> e salvou_<id> (o Juca salvou alguém).
# Regras (Daniel, 2026-12-08): antes da grande fuga, parceiro que cai vira preso e sai na fuga.
# Depois dela, quem morre em trampo de história não volta; preso pode ser resgatado num bico.
# Cada beat aviso_* / luto_* toca uma vez por acontecimento (a flag aviso_ é limpa no resgate).
# Ids: sonia, zeze, lia, tiao, ademar.

# ================================================================ presos (antes da fuga: o Galpão Sete)

=== preso_antes_da_fuga
on: hub
if: !grande_fuga_feita !queda_feita preso_tiao !aviso_preso_tiao
note: Antes da queda, um parceiro preso vai pro mesmo Galpão Sete do Chico. A fuga resolve.
[shot: heads left=juca right=seu_dito]
Seu Dito: O Tião dançou. Levaram ele pro cais. O mesmo galpão do teu irmão. Pelo menos agora o Chico tem com quem brigar.
[set: aviso_preso_tiao]

# ================================================================ presos (depois da fuga: resgate num bico)

=== preso_sonia_aviso
on: hub
kind: phone
speaker: Major Sousa
if: grande_fuga_feita preso_sonia !aviso_preso_sonia
note: O Major usa o preso como isca. Tom de O Agente Secreto.
[ring]
Major Sousa: A senhora Sônia está conosco de novo. Elemento muito educado. Não disse nada.
Major Sousa: O senhor sabe onde me encontrar. Eu também sei onde encontrar o senhor. É uma relação de confiança.
[hangup]
[set: aviso_preso_sonia]

=== preso_zeze_aviso
on: hub
kind: phone
speaker: Major Sousa
if: grande_fuga_feita preso_zeze !aviso_preso_zeze
[ring]
Major Sousa: A Dona Zezé está tomando chá na minha sala. Ela reclamou do chá. Reclamou de tudo, na verdade.
Major Sousa: Uma senhora de idade não devia andar com essa gente, senhor Juca.
[hangup]
[set: aviso_preso_zeze]

=== preso_lia_aviso
on: hub
if: grande_fuga_feita preso_lia !aviso_preso_lia
[shot: heads left=juca right=seu_dito]
Seu Dito: Levaram a Lia. De novo. A menina mal tirou a fuligem do cabelo.
Seu Dito: O Ademar vai descobrir pra onde. E tu vai buscar. Sem ela eu não sei soldar nem a minha dentadura.
[set: aviso_preso_lia]

=== preso_tiao_aviso
on: hub
if: grande_fuga_feita preso_tiao !aviso_preso_tiao
[shot: heads left=juca right=sonia]
Sônia Faísca: Pegaram o Tião. Ele vai falar, Juca. Ele vai falar tudo. Ele é dedo-duro de nascença. Do Major, da mãe dele, do Flamengo.
Sônia Faísca: A gente tira ele antes que ele conte a vida inteira.
[set: aviso_preso_tiao]

=== preso_ademar_aviso
on: hub
if: grande_fuga_feita preso_ademar !aviso_preso_ademar
[shot: heads left=juca right=seu_dito]
Seu Dito: O Major pegou o Ademar. Pela segunda vez na vida o Ademar tá do lado certo e na hora errada.
[set: aviso_preso_ademar]

# ================================================================ resgatados (o Juca salvou alguém)

=== salvou_sonia_beat
on: hub
if: salvou_sonia aviso_preso_sonia !preso_sonia
once: no
Sônia Faísca: Tu voltou por mim. Ninguém nunca voltou por mim. Não se acostuma.
[clear: aviso_preso_sonia]

=== salvou_zeze_beat
on: hub
if: salvou_zeze aviso_preso_zeze !preso_zeze
once: no
Dona Zezé: Meu filho, o chá daquele homem era uma desgraça. Obrigada. Agora me leva pra casa que eu preciso de uma birita. Conhaque.
[clear: aviso_preso_zeze]

=== salvou_lia_beat
on: hub
if: salvou_lia aviso_preso_lia !preso_lia
once: no
[if: juca_voltou_pela_lia -> de_novo]
Lia: Tu veio. Achei que tu ia mandar o Tião.
[clear: aviso_preso_lia]
[end]
[label: de_novo]
Lia: Duas vezes que tu volta por mim. Na primeira tu levou uma cacetada. Essa foi melhor.
[clear: aviso_preso_lia]

=== salvou_tiao_beat
on: hub
if: salvou_tiao aviso_preso_tiao !preso_tiao
once: no
Tião Cromado: Eu não falei nada! Quer dizer, falei do Flamengo. Mas do resto não falei nada.
[clear: aviso_preso_tiao]

=== salvou_ademar_beat
on: hub
if: salvou_ademar aviso_preso_ademar !preso_ademar
once: no
Ademar: Agora a gente tá quite, meu chapa. Quase. Eu ainda te devo umas caixas de uísque.
[clear: aviso_preso_ademar]

# ================================================================ mortos (definitivo, depois da fuga)

=== luto_sonia
on: hub
if: morto_sonia !luto_sonia
title: A Sônia
note: Cidade de Deus: o freeze-frame dela volta, agora como despedida. Stand-in: a Zezé passa a planejar.
[shot: black]
[music: colecao]
[card: Esta era a Sônia Faísca. | Ganhou do Chico, devolveu o Chico, planejou a fuga do Galpão Sete. Morreu no volante, que era onde ela queria. | who=sonia]
Dona Zezé: Os planos agora são comigo, menino. Eu não sou ela. Mas eu ouvia tudo o que ela dizia.
[set: luto_sonia]

=== luto_zeze
on: hub
if: morto_zeze !luto_zeze
title: A Dona Zezé
note: Central do Brasil: a despedida seca de quem virou família. Stand-in: a Sônia fala com a gráfica.
[shot: black]
[music: velha_roupa]
[card: Esta era a Dona Zezé. | Rainha da Lapa quando a Lapa tinha rainha. Morreu de batom, como prometeu. | who=zeze]
Sônia Faísca: O homem da gráfica só falava com ela. Agora vai ter que falar comigo.
[set: luto_zeze]

=== luto_lia
on: hub
if: morto_lia !luto_lia
title: A Lia
note: Gone in 60 Seconds: a mais nova da equipe. Stand-in: o Seu Dito volta pra solda, mal.
[shot: black]
[music: stop]
[card: Esta era a Lia Chave-de-Boca. | Deu nome de mulher pra toda arma do carro. A Neusa e a Dalva continuam no capô. | who=lia]
Seu Dito: Eu vou soldar. Vai ficar torto. Ela ia rir de mim.
[set: luto_lia]

=== luto_tiao
on: hub
if: morto_tiao !luto_tiao
title: O Tião
note: O alívio cômico que morre deixa um buraco de silêncio. Stand-in: o Mestre Surdo faz o barulho.
[shot: black]
[music: alquimistas]
[card: Este era o Tião Cromado. | Cromado até no cinzeiro. Chorou em todo bar da cidade. Ninguém chorou mais do que choraram por ele. | who=tiao]
Mestre Surdo: O barulho agora é com o Trovão Black. Mas ninguém vai fazer barulho igual àquele homem.
[set: luto_tiao]

=== luto_ademar
on: hub
if: morto_ademar !luto_ademar
title: O Ademar
note: O traidor que pagou a dívida. Stand-in: a Sônia passa a vender as peças.
[shot: black]
[card: Este era o Ademar do Caju. | Vendeu a equipe uma vez. Depois deu a vida por ela. Na rua, isso fecha a conta. | who=ademar]
Seu Dito: O bar do Caju vai ficar fechado uma semana. Depois abre, que o Ademar ia querer o dinheiro entrando.
[set: luto_ademar]
