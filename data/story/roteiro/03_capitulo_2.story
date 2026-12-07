# ROTEIRO DE TRABALHO v0.2 — Capítulo 2, Lapa e Santa Teresa (rascunho)
# Referências: Central do Brasil (a mulher mais velha e o rapaz, confiança que se ganha na estrada:
# Zezé e Juca), Tropa de Elite (o baile: arco/rival_sonia_baile), O Agente Secreto (o jornal oficial
# e a cara limpa do regime), Gone in 60 Seconds (a Sônia vira a planejadora da crew).

# ================================================================ Fuga pela Lapa: o caderno

=== lapa_getaway_outro_major
on: job_won lapa_getaway
replaces: lapa_getaway_outro
note: Central do Brasil: a Zezé testa o Juca como a Dora testa o Josué, e muda de lado devagar. Aqui ela explica o Major pela primeira vez.
[shot: heads left=juca right=zeze]
Dona Zezé: Bom. O pacote era jornal velho. O teste era tu.
Dona Zezé: Agora a verdade: o Chico levava pra mim um caderno. A contabilidade do Major Sousa. Tudo que ele rouba do porto, com nome e data.
Juca: Major de quê?
Dona Zezé: Do E2, meu filho. Inteligência do Exército. Não é polícia, é pior: polícia tem delegacia. Ele tem sala sem janela.
Dona Zezé: Desde que o Chico sumiu, os homens dele rodam Santa Teresa atrás de mim. Amanhã eu desço o morro. E tu vai junto.

# ================================================================ Pega com a Sônia: o galpão

=== lapa_pega_outro_major
on: job_won lapa_pega
replaces: lapa_pega_outro
note: A virada do capítulo: o Chico está vivo. A Sônia passa de rival a aliada sem pedir desculpa (Gone in 60 Seconds, a Sway).
Sônia Faísca: Bem pilotado. O besouro é teu, cuida dele.
Sônia Faísca: O Chico tá vivo. Eu vi quando tiraram ele da viatura no cais. Galpão sete, no Porto, onde o Major guarda os blindados.
Sônia Faísca: E o caderno ele deixou comigo. Tá aqui, dentro do estepe.
Juca: Tu podia ter falado antes do pega.
Sônia Faísca: Podia. Mas aí eu não sabia se tu dirigia. Agora o Major vai atrás de nós dois.

=== lapa_getaway_perdeu
on: job_lost lapa_getaway
kind: scene
once: no
Dona Zezé: Trouxe polícia na minha porta. O Chico nunca fez isso comigo. Nem bêbado.

=== santa_escolta_perdeu
on: job_lost santa_escolta
kind: scene
once: no
Seu Dito: A Zezé saiu do Galaxie andando, graças a Deus. Mas disse que da próxima vez ela mesma dirige e tu vai no banco de trás.

=== lapa_pega_perdeu
on: job_lost lapa_pega
kind: scene
once: no
Sônia Faísca: O Chico pelo menos perdia bonito. Volta pro Aterro, que lá é reta.

# ================================================================ a cara limpa do Major (O Agente Secreto)

=== jornal_medalha_major
on: hub
kind: news
if: done:lapa_getaway !done:lapa_pega
note: O Agente Secreto: o regime é a manchete calma. O jogador vê o rosto público do Major antes de ouvir a voz dele. Notícia inventada, sem pessoa real.
[news]
jornal: Diário da Guanabara
data: Rio de Janeiro, terça-feira
preco: Cr$ 1,00
manchete: Major Sousa recebe medalha por combate ao contrabando
sub: Oficial do Comando Militar do Leste é homenageado no Porto por "apreensões recordes".
foto: none
texto: Em cerimônia discreta no cais, o Major Sousa recebeu a Medalha do Pacificador. "O Rio está mais limpo", disse, sem dar entrevista.\nAs mercadorias apreendidas seguem para o depósito da Delegacia do Porto, onde aguardam destinação legal.
rodape: Polícia procura fastback laranja visto na Lapa. Testemunhas falam em "dois motoristas iguais".
[/news]
Juca: Destinação legal. O bar do Ademar.

# ================================================================ a Marlene, de novo (se o Juca foi ao cinema)

=== marlene_zeze
on: hub
if: marlene_cinema done:santa_escolta
title: Santa Teresa, varanda da Zezé
note: Pornochanchada. A confusão dos gêmeos cobra a conta. A Zezé sabe tudo da Lapa, inclusive isso.
[shot: heads left=juca right=zeze]
Dona Zezé: A Marlene do Teatro Rival passou aqui. Disse que o Chico voltou mais carinhoso e mais pesado.
Juca: Ela que achou.
Dona Zezé: Ela que achou, tu que deixou. Igualzinho ao teu irmão. Só que o teu irmão pelo menos sabia dançar.
Dona Zezé: Domingo que vem ela quer de novo. Resolve tua vida, menino. Que a dela já tá resolvida.

# ================================================================ a Sônia monta a crew (Gone in 60 Seconds)

=== sonia_planeja
on: hub
if: done:lapa_pega !done:aterro_noturno
title: O ferro-velho, de madrugada
note: Gone in 60 Seconds: o quadro do plano, cada um com seu papel. A Sônia planeja; a Lia arma; o Ademar compra e vende; a Zezé tem a imprensa; o Tião faz barulho.
[shot: heads left=sonia right=juca]
[music: noturno]
Sônia Faísca: O caderno é contabilidade. Data, caixote, comprador. Toda terça de madrugada o dinheiro do Major sai do porto num cofre sobre rodas.
Sônia Faísca: A Lia põe canhão no teu carro. O Ademar diz por onde o comboio passa. A Zezé tem um amigo na gráfica de Niterói.
Juca: E o Tião?
Sônia Faísca: O Tião faz barulho do outro lado da cidade. É a única coisa que ele faz bem.
Lia: Canhão pesa, Juca. Carro pesado é carro lento. Escolhe o que tu leva.
Sônia Faísca: E ninguém fala o nome do Major no telefone. Ninguém.

# ================================================================ trampos extras do capítulo (desfechos curtos)

=== aterro_fuga_outro
on: job_won aterro_fuga
Dona Zezé: Entrou no túnel limpo. Tô começando a gostar de ti, e isso nunca é bom pra ninguém.

=== lapa_comboio_outro
on: job_won lapa_comboio
Ademar: Nenhuma perua chegou no fim da Lapa. O Major vai ter que comprar uísque de outro. De mim, por exemplo.

=== santa_corcovado_outro
on: job_won santa_corcovado
note: Gancho do fotógrafo: os filmes dele podem virar fotos do jornal no final.
Dona Zezé: O fotógrafo chegou antes do sol. Disse que fotografou o teu carro subindo. Falou que parecia o do Chico, só que mais pesado.

=== lapa_arcos_outro
on: job_won lapa_arcos
Mestre Surdo: A fantasia chegou inteira e o mestre-sala vai desfilar. A Lapa te deve uma, Ventania. O outro Ventania.

=== lapa_pancadaria_outro
on: job_won lapa_pancadaria
Bigode: Contei as cabeças. Tá pago. Tu bate igualzinho ao teu irmão, Chico. Ah, é o Juca? Bate igual também.
