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

=== lapa_getaway_perdeu
on: job_lost lapa_getaway
kind: scene
once: no
Dona Zezé: Trouxe a cana na minha porta. O Chico nunca fez isso comigo. Nem bêbado.

=== santa_escolta_perdeu
on: job_lost santa_escolta
kind: scene
once: no
Seu Dito: A Zezé saiu do Galaxie andando, graças a Deus. Mas disse que da próxima vez ela mesma dirige e tu vai no banco de trás.

=== lapa_pega_perdeu
on: job_lost lapa_pega
kind: scene
once: no
Sônia Faísca: Barbeiro. O Chico pelo menos perdia bonito. Volta pro Aterro, que lá é reta.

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
if: marlene_cinema done:santa_escolta !preso_zeze !morto_zeze
title: Santa Teresa, varanda da Zezé
note: Pornochanchada. A confusão dos gêmeos cobra a conta. A Zezé sabe tudo da Lapa, inclusive isso.
[shot: heads left=juca right=zeze]
Dona Zezé: A Marlene do Teatro Rival passou aqui. Disse que o Chico voltou mais carinhoso e mais pesado. Um garanhão de padaria.
Juca: Ela que achou.
Dona Zezé: Ela que achou, tu que deixou. Igualzinho ao teu irmão. Só que o teu irmão pelo menos sabia dançar.
Dona Zezé: Domingo que vem ela quer de novo. Resolve tua vida, menino. Que a dela já tá resolvida.

# ================================================================ a Sônia monta a crew (Gone in 60 Seconds)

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
Mestre Surdo: A fantasia chegou inteira e o mestre-sala vai desfilar, brother. A Lapa te deve uma, Ventania. O outro Ventania.

=== lapa_pancadaria_outro
on: job_won lapa_pancadaria
Bigode: Contei as cabeças. Vale o que está escrito: tá pago. Tu bate igualzinho ao teu irmão, Chico. Ah, é o Juca? Bate igual também.
