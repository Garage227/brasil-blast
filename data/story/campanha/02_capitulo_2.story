# Capítulo 2 — Lapa e Santa Teresa
# Convertido de data/missions/*.tres: intro (job_accept), outro (job_won) e rádio de cada trampo.
# Formato: docs/STORY_FORMAT.md. Valide com: godot --headless res://tools/story_check.tscn

# ---------------------------------------------------------------- Fuga pela Lapa (lapa_getaway)

=== lapa_getaway_intro
on: job_accept lapa_getaway
kind: scene
title: Fuga pela Lapa
Dona Zezé: O irmão do Chico. Ele falava de ti. Dizia que tu dirigia melhor que ele, só não tinha coragem.
Dona Zezé: Antes de eu te contar qualquer coisa, tu vai me provar que é de confiança. Tem um pacote no teu banco de trás.
Dona Zezé: A polícia já sabe dele. Atravessa a Lapa e me entrega no galpão depois dos Arcos. Mas não me traz polícia na porta.
Rádio PX: QAP, unidades da Lapa: fastback laranja, placa encoberta, elemento suspeito de transporte ilícito.

=== lapa_getaway_outro
on: job_won lapa_getaway
kind: scene
Dona Zezé: Bom. O pacote era jornal velho. O teste era tu.
Dona Zezé: Agora a verdade: o Chico levava pra mim um caderno. A contabilidade do Major, tudo que ele rouba do porto, com nome e data.
Dona Zezé: Desde que o Chico sumiu, os homens do Major rodam Santa Teresa atrás de mim. Amanhã eu desço o morro. E tu vai junto.

=== lapa_getaway_r_start
on: job_start lapa_getaway
kind: radio
note: início
Rádio PX: Atenção viaturas, Ventania laranja saindo da Mem de Sá!

=== lapa_getaway_r_backup
on: job_event lapa_getaway backup
kind: radio
note: reforço chegou
Rádio PX: Mais uma viatura entrando na perseguição.

=== lapa_getaway_r_heat_down
on: job_event lapa_getaway heat_down
kind: radio
note: calor baixou
Rádio PX: Perdemos o contato visual... QTH desconhecido.

=== lapa_getaway_r_half
on: job_event lapa_getaway half
kind: radio
note: metade do caminho
Dona Zezé: Tô vendo os Arcos daqui. Vem limpo.

=== lapa_getaway_r_win
on: job_event lapa_getaway win
kind: radio
note: venceu
Dona Zezé: Chegou inteiro e sozinho. Assim que eu gosto.

=== lapa_getaway_r_lose
on: job_event lapa_getaway lose
kind: radio
note: perdeu
Dona Zezé: Esquece meu número.

# ---------------------------------------------------------------- Escolta no bondinho (santa_escolta)

=== santa_escolta_intro
on: job_accept santa_escolta
kind: scene
title: Escolta no bondinho
Dona Zezé: Eu dirijo devagar, que o Galaxie é velho e eu também. Tu fica colado e mete bala em quem chegar perto de mim.
Ademar: Os sedãs vermelhos encostam do lado dela pra o carona atirar. A caçamba preta tenta entrar na frente e frear. Já conhece o jogo.
Seu Dito: Ladeira, paralelepípedo e bonde. A traseira vai querer sair. Deixa ela sair um pouco e segura no volante.

=== santa_escolta_outro
on: job_won santa_escolta
kind: scene
Dona Zezé: Viva. E com a maquiagem no lugar. O Chico tinha razão sobre ti.
Dona Zezé: O caderno não estava com ele quando o pegaram. Ele escondeu antes. A última pessoa que viu o Chico solto foi a Sônia Faísca.
Dona Zezé: Ela só fala com quem ganha dela. Boa sorte, menino.

=== santa_escolta_r_start
on: job_start santa_escolta
kind: radio
note: início
Dona Zezé: Tô saindo. Fica do meu lado, ouviu?

=== santa_escolta_r_half
on: job_event santa_escolta half
kind: radio
note: metade do caminho
Dona Zezé: Metade da ladeira. Meu coração não aguenta isso.

=== santa_escolta_r_ally_hurt
on: job_event santa_escolta ally_hurt
kind: radio
note: aliado atingido
Dona Zezé: Tão me acertando! Cadê tu?

=== santa_escolta_r_ambush
on: job_event santa_escolta ambush
kind: radio
note: emboscada
Ademar: Carro parado na ladeira, farol apagado. É emboscada!

=== santa_escolta_r_win
on: job_event santa_escolta win
kind: radio
note: venceu
Dona Zezé: Cheguei! Inteira. Quase.

=== santa_escolta_r_lose
on: job_event santa_escolta lose
kind: radio
note: perdeu
Rádio PX: Galaxie branco abatido na ladeira. Ninguém viu nada. QSL.

# ---------------------------------------------------------------- Pega com a Sônia Faísca (lapa_pega)

=== lapa_pega_intro
on: job_accept lapa_pega
kind: scene
title: Pega com a Sônia Faísca
Sônia Faísca: O irmão do Chico. Ele me devia uma revanche. Tu paga por ele.
Sônia Faísca: Pela Lapa, sem tiro. Meu besouro é leve e cola no chão nas curvas. Nas retas tu me passa. Se conseguir chegar nelas.

=== lapa_pega_outro
on: job_won lapa_pega
kind: scene
Sônia Faísca: Bem pilotado. O besouro é teu, cuida dele.
Sônia Faísca: O Chico tá vivo. Eu vi quando tiraram ele da viatura no cais. Ele tá preso num galpão do Porto, onde o Major guarda os blindados.
Sônia Faísca: E o caderno ele deixou comigo. Tá aqui. Agora o Major vai atrás de nós dois.

=== lapa_pega_r_start
on: job_start lapa_pega
kind: radio
note: início
Sônia: Olha o tamanho do meu carro e o tamanho do teu ego.

=== lapa_pega_r_go
on: job_event lapa_pega go
kind: radio
note: largada
Sônia: Agora!

=== lapa_pega_r_half
on: job_event lapa_pega half
kind: radio
note: metade do caminho
Sônia: Nas curvas da Lapa ninguém me pega.

=== lapa_pega_r_win
on: job_event lapa_pega win
kind: radio
note: venceu
Sônia: Tá limpo. Cuida bem dele, que ele é brabo.

=== lapa_pega_r_lose
on: job_event lapa_pega lose
kind: radio
note: perdeu
Sônia: Volta pro Aterro, que lá é reta.

