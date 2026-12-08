# Trampos de cartão-postal (landmarks) e extras
# Convertido de data/missions/*.tres.
# Formato: docs/STORY_FORMAT.md. Valide com: godot --headless res://tools/story_check.tscn

# ---------------------------------------------------------------- O navio da Praça Mauá (porto_maua)

=== porto_maua_r_start
on: job_start porto_maua
kind: radio
note: início
Ademar: Tão no pátio, debaixo dos guindastes. Entra pelo portão e cola nelas.

=== porto_maua_r_target_down
on: job_event porto_maua target_down
kind: radio
note: alvo destruído
Ademar: Uma já era. A outra tá correndo entre os contêineres!

=== porto_maua_r_surprise
on: job_event porto_maua surprise
kind: radio
note: o navio apita e desce reforço (o guindaste agora é só do Cerco no Cais)
Ademar: Ouviu o apito? Desceu mais gente do Major pela rampa!

=== porto_maua_r_win
on: job_event porto_maua win
kind: radio
note: venceu
Ademar: Nenhum uísque chegou. Os estivadores vão brindar com água.

=== porto_maua_r_lose
on: job_event porto_maua lose
kind: radio
note: perdeu
Ademar: Chegou no galpão. Amanhã esse uísque tá na mesa do Major.

# ---------------------------------------------------------------- Samba debaixo dos Arcos (lapa_arcos)

=== lapa_arcos_r_start
on: job_start lapa_arcos
kind: radio
note: início
Ademar: A Kombi saiu. Fica colado, que esses malandros não respeitam nem fantasia.

=== lapa_arcos_r_half
on: job_event lapa_arcos half
kind: radio
note: metade do caminho
Ademar: Olha o bonde lá em cima dos Arcos. Metade do caminho.

=== lapa_arcos_r_ally_hurt
on: job_event lapa_arcos ally_hurt
kind: radio
note: aliado atingido
Ademar: Tão furando a Kombi! Tira eles de lá!

=== lapa_arcos_r_win
on: job_event lapa_arcos win
kind: radio
note: venceu
Ademar: Chegou! O mestre-sala vai brilhar, e a bateria agradece.

=== lapa_arcos_r_lose
on: job_event lapa_arcos lose
kind: radio
note: perdeu
Rádio PX: Kombi atingida na Lapa. Fantasias espalhadas pela rua.

# ---------------------------------------------------------------- Subida do Corcovado (santa_corcovado)

=== santa_corcovado_r_start
on: job_start santa_corcovado
kind: radio
note: início
Dona Zezé: Vai, menino! O sol não espera ninguém.

=== santa_corcovado_r_half
on: job_event santa_corcovado half
kind: radio
note: metade do caminho
Dona Zezé: Passou o trem? Então é metade. O Cristo tá te olhando.

=== santa_corcovado_r_hurry
on: job_event santa_corcovado hurry
kind: radio
note: tempo acabando
Dona Zezé: O céu já tá ficando roxo! Pisa!

=== santa_corcovado_r_win
on: job_event santa_corcovado win
kind: radio
note: venceu
Dona Zezé: Chegou com sol! O fotógrafo quase chorou.

=== santa_corcovado_r_lose
on: job_event santa_corcovado lose
kind: radio
note: perdeu
Dona Zezé: Escureceu. Vai sair tudo foto da lua.

# ---------------------------------------------------------------- Debaixo do bondinho (aterro_bondinho)

=== aterro_bondinho_r_start
on: job_start aterro_bondinho
kind: radio
note: início
Sônia Faísca: Tão na tua frente. Olha pra cima depois: o bondinho é a melhor vista da cidade.

=== aterro_bondinho_r_target_down
on: job_event aterro_bondinho target_down
kind: radio
note: alvo destruído
Sônia Faísca: Uma a menos! Continua.

=== aterro_bondinho_r_half
on: job_event aterro_bondinho half
kind: radio
note: metade do caminho
Sônia Faísca: Metade do Aterro. O túnel tá chegando.

=== aterro_bondinho_r_win
on: job_event aterro_bondinho win
kind: radio
note: venceu
Sônia Faísca: Nada passou. Esse cofre agora é sucata e fumaça.

=== aterro_bondinho_r_lose
on: job_event aterro_bondinho lose
kind: radio
note: perdeu
Sônia Faísca: Passou no túnel. Lá se foi o dinheiro.

# ---------------------------------------------------------------- Noite de clássico (porto_maracana)

=== porto_maracana_r_start
on: job_start porto_maracana
kind: radio
note: início
Ademar: A torcida tá cantando. Ninguém vai ouvir teu motor. Vai!

=== porto_maracana_r_backup
on: job_event porto_maracana backup
kind: radio
note: reforço chegou
Rádio PX: QAP, viaturas do estádio, fastback suspeito na avenida!

=== porto_maracana_r_heat_down
on: job_event porto_maracana heat_down
kind: radio
note: calor baixou
Ademar: Sumiu do rádio. Segue.

=== porto_maracana_r_half
on: job_event porto_maracana half
kind: radio
note: metade do caminho
Ademar: Gol! Ouviu? É a geral do Maracanã. Metade do caminho.

=== porto_maracana_r_win
on: job_event porto_maracana win
kind: radio
note: venceu
Ademar: Galpão fechado. Envelope seguro. E o jogo acabou empatado.

=== porto_maracana_r_lose
on: job_event porto_maracana lose
kind: radio
note: perdeu
Rádio PX: Fastback contido perto do estádio.

# ---------------------------------------------------------------- Comboio na ponte (ponte_comboio)

=== ponte_comboio_r_start
on: job_start ponte_comboio
kind: radio
note: início
Sônia Faísca: Passaram o pedágio. Na ponte não tem pra onde correr.

=== ponte_comboio_r_target_down
on: job_event ponte_comboio target_down
kind: radio
note: alvo destruído
Sônia Faísca: Um a menos! Cuidado com o canhão.

=== ponte_comboio_r_half
on: job_event ponte_comboio half
kind: radio
note: metade do caminho
Sônia Faísca: Tá no vão central. Lá embaixo é só água.

=== ponte_comboio_r_win
on: job_event ponte_comboio win
kind: radio
note: venceu
Sônia Faísca: Nenhum chegou em Niterói. O arsenal dele tá no fundo da baía.

=== ponte_comboio_r_lose
on: job_event ponte_comboio lose
kind: radio
note: perdeu
Sônia Faísca: Chegaram em Niterói. O Major agora tem arma pra uma guerra.

# ---------------------------------------------------------------- Réveillon no Posto Seis (copa_reveillon)

=== copa_reveillon_r_start
on: job_start copa_reveillon
kind: radio
note: início
Chico Ventania: Feliz ano novo, irmão. Agora pisa!

=== copa_reveillon_r_backup
on: job_event copa_reveillon backup
kind: radio
note: reforço chegou
Rádio PX: Todas as unidades da Atlântica, fastback laranja no meio da festa!

=== copa_reveillon_r_heat_down
on: job_event copa_reveillon heat_down
kind: radio
note: calor baixou
Chico Ventania: Perderam a gente no meio dos fogos. Segue.

=== copa_reveillon_r_half
on: job_event copa_reveillon half
kind: radio
note: metade do caminho
Chico Ventania: Olha o céu! Metade da praia.

=== copa_reveillon_r_win
on: job_event copa_reveillon win
kind: radio
note: venceu
Chico Ventania: Túnel! Ano novo, vida nova.

=== copa_reveillon_r_lose
on: job_event copa_reveillon lose
kind: radio
note: perdeu
Rádio PX: Fastback contido na Atlântica. Bom ano pra nós.

# ---------------------------------------------------------------- Comboio da madrugada (lapa_comboio)

=== lapa_comboio_r_start
on: job_start lapa_comboio
kind: radio
note: início
Ademar: Três dessa vez. A escolta atira primeiro e pergunta depois.

=== lapa_comboio_r_target_down
on: job_event lapa_comboio target_down
kind: radio
note: alvo destruído
Ademar: Menos uma!

=== lapa_comboio_r_half
on: job_event lapa_comboio half
kind: radio
note: metade do caminho
Ademar: Já passaram dos Arcos. Aperta!

=== lapa_comboio_r_win
on: job_event lapa_comboio win
kind: radio
note: venceu
Ademar: Serviço de gente grande. O dinheiro tá na oficina.

=== lapa_comboio_r_lose
on: job_event lapa_comboio lose
kind: radio
note: perdeu
Ademar: Achei que tu era mais bom de braço.

# ---------------------------------------------------------------- Fuga pelo Aterro (aterro_fuga)

=== aterro_fuga_r_start
on: job_start aterro_fuga
kind: radio
note: início
Rádio PX: Todas as viaturas: Ventania laranja no Aterro, sentido túnel!

=== aterro_fuga_r_backup
on: job_event aterro_fuga backup
kind: radio
note: reforço chegou
Rádio PX: Reforço chegando pelo Flamengo.

=== aterro_fuga_r_heat_down
on: job_event aterro_fuga heat_down
kind: radio
note: calor baixou
Rádio PX: Perdemos ele de vista na curva...

=== aterro_fuga_r_half
on: job_event aterro_fuga half
kind: radio
note: metade do caminho
Dona Zezé: Já tô vendo o túnel. Não me traz rabo, nem cana.

=== aterro_fuga_r_win
on: job_event aterro_fuga win
kind: radio
note: venceu
Dona Zezé: Limpinho. Tu tá ficando famoso, menino. Um pão.

=== aterro_fuga_r_lose
on: job_event aterro_fuga lose
kind: radio
note: perdeu
Dona Zezé: Perdi a encomenda e a paciência.

# ---------------------------------------------------------------- Cerco na Lapa (lapa_cerco)

=== lapa_cerco_r_start
on: job_start lapa_cerco
kind: radio
note: início
Rádio PX: Atenção todas as viaturas: Ventania laranja em Santa Teresa, atirem nos pneus!

=== lapa_cerco_r_win
on: job_event lapa_cerco win
kind: radio
note: venceu
Dona Zezé: Chegou limpo. Toma, que tu mereceu.

=== lapa_cerco_r_lose
on: job_event lapa_cerco lose
kind: radio
note: perdeu
Dona Zezé: Perdi a mala e o motorista. Que noite.

# ---------------------------------------------------------------- Os blindados do Major (lapa_blindados)

=== lapa_blindados_r_start
on: job_start lapa_blindados
kind: radio
note: início
Ademar: Os dois tão na tua frente. Não emparelha com canhão apontado.

=== lapa_blindados_r_target_down
on: job_event lapa_blindados target_down
kind: radio
note: alvo destruído
Ademar: Um blindado a menos! O Major vai espumar.

=== lapa_blindados_r_win
on: job_event lapa_blindados win
kind: radio
note: venceu
Ademar: Agora ele vai ter que vir pessoalmente.

=== lapa_blindados_r_lose
on: job_event lapa_blindados lose
kind: radio
note: perdeu
Ademar: Os blindados passaram. O Major ri de nós.

# ---------------------------------------------------------------- Pancadaria no Aterro (aterro_pancadaria)

=== aterro_pancadaria_r_start
on: job_start aterro_pancadaria
kind: radio
note: início
Bigode: Tão aí na frente. No muque, hein!

=== aterro_pancadaria_r_half
on: job_event aterro_pancadaria half
kind: radio
note: metade do caminho
Bigode: Metade do Aterro. Tem mais vindo.

=== aterro_pancadaria_r_hurry
on: job_event aterro_pancadaria hurry
kind: radio
note: tempo acabando
Bigode: Vinte segundos, garoto!

=== aterro_pancadaria_r_win
on: job_event aterro_pancadaria win
kind: radio
note: venceu
Bigode: Que festa! Deu milhar. Passa na banca pra pegar o teu.

=== aterro_pancadaria_r_lose
on: job_event aterro_pancadaria lose
kind: radio
note: perdeu
Bigode: Fraquinho hoje, hein. Isso não vale nem uma centena.

# ---------------------------------------------------------------- Pancadaria na Lapa (lapa_pancadaria)

=== lapa_pancadaria_r_start
on: job_start lapa_pancadaria
kind: radio
note: início
Bigode: Lapa é parede pra todo lado. Aproveita.

=== lapa_pancadaria_r_half
on: job_event lapa_pancadaria half
kind: radio
note: metade do caminho
Bigode: Passou dos Arcos? Continua!

=== lapa_pancadaria_r_hurry
on: job_event lapa_pancadaria hurry
kind: radio
note: tempo acabando
Bigode: Tá acabando o tempo!

=== lapa_pancadaria_r_win
on: job_event lapa_pancadaria win
kind: radio
note: venceu
Bigode: A Lapa vai falar disso uma semana.

=== lapa_pancadaria_r_lose
on: job_event lapa_pancadaria lose
kind: radio
note: perdeu
Bigode: Na próxima, mais pé na tábua.


# ---------------------------------------------------------------- Pancadaria no Pátio (porto_pancadaria)

=== porto_pancadaria_r_start
on: job_start porto_pancadaria
kind: radio
note: início
Bigode: Tão rodando o pátio. Contêiner não perdoa: usa.

=== porto_pancadaria_r_hurry
on: job_event porto_pancadaria hurry
kind: radio
note: tempo acabando
Bigode: Vinte segundos! O vigia já tá olhando o relógio.

=== porto_pancadaria_r_win
on: job_event porto_pancadaria win
kind: radio
note: venceu
Bigode: Parecia descarga de navio. Vale o que está escrito: passa aqui pra pegar o teu.

=== porto_pancadaria_r_lose
on: job_event porto_pancadaria lose
kind: radio
note: perdeu
Bigode: Os contêineres ganharam de ti, hein.

# ---------------------------------------------------------------- O furgão do Ademar (porto_furgao)
# PLACEHOLDER radio (Mission Builder Manual 2026-12-08). Daniel writes the script.

=== porto_furgao_r_start
on: job_start porto_furgao
kind: radio
note: start
Ademar: Sobe devagar comigo. Qualquer carro preto saindo de travessa, tu chega nele antes.

=== porto_furgao_r_half
on: job_event porto_furgao half
kind: radio
note: half
Ademar: Metade do caminho. Ninguém vira a esquina sem tu ver.

=== porto_furgao_r_ally_hurt
on: job_event porto_furgao ally_hurt
kind: radio
note: ally_hurt
Ademar: Tão furando a lataria! Tira eles de cima de mim!

=== porto_furgao_r_win
on: job_event porto_furgao win
kind: radio
note: win
Ademar: Chegou. Os caixotes tão no morro, e o Major não sabe onde.

=== porto_furgao_r_lose
on: job_event porto_furgao lose
kind: radio
note: lose
Ademar: Pegaram o furgão. Lá se foi a prova.


# ---------------------------------------------------------------- Cerco no Cais (porto_cais)
# PLACEHOLDER radio (Mission Builder Manual 2026-12-08). Daniel writes the script.

=== porto_cais_r_start
on: job_start porto_cais
kind: radio
note: start
Ademar: Tão entrando pelos dois portões. Aguenta!

=== porto_cais_r_crane
on: job_event porto_cais crane
kind: radio
note: crane
Ademar: O guindaste soltou a pilha! Sai de baixo!

=== porto_cais_r_hurry
on: job_event porto_cais hurry
kind: radio
note: hurry
Ademar: Tô vendo o portão. Mais um pouco!

=== porto_cais_r_win
on: job_event porto_cais win
kind: radio
note: win
Ademar: Chegamos. Eles fugiram. E garoto... eles perguntaram pelo fastback laranja. Pelo nome.

=== porto_cais_r_lose
on: job_event porto_cais lose
kind: radio
note: lose
Ademar: Levaram os caixotes. E o carro do teu irmão quase foi junto.


# ---------------------------------------------------------------- Roda na Pedra do Sal (porto_pedra_sal)
# PLACEHOLDER radio (Mission Builder Manual 2026-12-08). Daniel writes the script.

=== porto_pedra_sal_r_start
on: job_start porto_pedra_sal
kind: radio
note: start
Zé Agulha: O disco tá na vitrola, rapaziada! Quatro esquinas, ordem tua.

=== porto_pedra_sal_r_hurry
on: job_event porto_pedra_sal hurry
kind: radio
note: hurry
Zé Agulha: Último refrão, ouvinte! Corre!

=== porto_pedra_sal_r_win
on: job_event porto_pedra_sal win
kind: radio
note: win
Zé Agulha: Fechou antes do disco! É uma brasa, mora! A Pedra do Sal te saúda!

=== porto_pedra_sal_r_lose
on: job_event porto_pedra_sal lose
kind: radio
note: lose
Zé Agulha: O disco acabou primeiro. Fica pra próxima, ouvinte.

# ---------------------------------------------------------------- Caça ao Rabecão (lapa_brasa)
# Boss: Sargento Brasa, o Rabecão (sub-chefe, Mission Builder Manual 2026-12-08). PLACEHOLDER lines.

=== lapa_brasa_intro
on: job_accept lapa_brasa
kind: scene
title: Sargento Brasa, o Rabecão
note: Cartão do chefe (padrão freeze-frame dos rivais). O braço armado do Major: não tem sirene, não tem placa, não tem pressa.
Narrador: Sargento Brasa. Vinte anos de polícia, nenhuma foto. Dirige o Rabecão Preto, um camburão sem placa que anda de farol apagado.
Narrador: Na Lapa dizem que, quando o Rabecão para na tua porta, ninguém te vê sair.
Ademar: Ele tá rodando a Lapa atrás do teu carro. Hoje tu escolhe: ou caça, ou é caçado.

=== lapa_brasa_r_start
on: job_start lapa_brasa
kind: radio
note: start
Ademar: Ele tá nessas ruas, de farol apagado. Escuta o motor, olha as travessas.

=== lapa_brasa_r_boss_strike
on: job_event lapa_brasa boss_strike
kind: radio
note: boss_strike
Ademar: Rabecão na tua cola! Ele saiu da travessa!

=== lapa_brasa_r_boss_hidden
on: job_event lapa_brasa boss_hidden
kind: radio
note: boss_hidden
Ademar: Sumiu de novo. Ele conhece essas ruas melhor que tu.

=== lapa_brasa_r_boss_weak
on: job_event lapa_brasa boss_weak
kind: radio
note: boss_weak
Seu Dito: Na traseira! O estepe e o tanque ficam ali atrás. Bate ali!

=== lapa_brasa_r_boss_phase2
on: job_event lapa_brasa boss_phase2
kind: radio
note: boss_phase2
Ademar: Brasa chamou os amigos. Carro preto chegando!

=== lapa_brasa_r_boss_phase3
on: job_event lapa_brasa boss_phase3
kind: radio
note: boss_phase3
Ademar: Ele tá fugindo pra barreira! Não deixa sair!

=== lapa_brasa_r_boss_escape
on: job_event lapa_brasa boss_escape
kind: radio
note: boss_escape
Ademar: Passou a barreira. Amanhã ele volta, e mais bravo.

=== lapa_brasa_r_hurry
on: job_event lapa_brasa hurry
kind: radio
note: hurry
Ademar: O dia tá clareando. Acaba logo com isso.

=== lapa_brasa_r_win
on: job_event lapa_brasa win
kind: radio
note: win
Ademar: O Rabecão foi pro ferro-velho. O Brasa vai ter que explicar isso pro Major.

=== lapa_brasa_r_lose
on: job_event lapa_brasa lose
kind: radio
note: lose
Ademar: O Brasa ganhou essa. Vai pra casa e dá um jeito nessa lata-velha.


# ---------------------------------------------------------------- Motor Ligado (lapa_piloto)
# Assalto family: Piloto de fuga (Mission Builder Manual 2026-12-08). Feel refs Bullitt, Vanishing
# Point, Drive, Baby Driver (mechanics and mood only). The crew (Estela) is a PLACEHOLDER: who they
# are and why Juca drives for them waits for Daniel's script.

=== lapa_piloto_intro
on: job_accept lapa_piloto
kind: scene
title: Motor Ligado
note: PLACEHOLDER. Primeiro serviço de piloto de fuga. Juca não sabe pra quem está dirigindo; o jogador também não.
Ademar: Uma turma da pesada precisa de piloto bom de braço. Não é contrabando, Juca. É banco.
Ademar: Tu para, espera, eles entram, eles saem. Tu não pergunta nada e não olha pra cara de ninguém.
Juca: E se a polícia aparecer?
Ademar: Aí tu mete o pé. É o que tu sabe fazer.

=== lapa_piloto_r_start
on: job_start lapa_piloto
kind: radio
note: start
Ademar: Para na porta do banco e espera. Não buzina, não desliga, não olha pra dentro.

=== lapa_piloto_r_wait
on: job_event lapa_piloto wait
kind: radio
note: wait
Estela: Fica frio, motorista. Três minutos.

=== lapa_piloto_r_wait_half
on: job_event lapa_piloto wait_half
kind: radio
note: wait_half
Estela: Metade. Se a patrulha passar, tu tá esperando a namorada.

=== lapa_piloto_r_alarm
on: job_event lapa_piloto alarm
kind: radio
note: alarm
Estela: Abre a porta! Abre a porta! Vai, vai!

=== lapa_piloto_r_alarm_early
on: job_event lapa_piloto alarm_early
kind: radio
note: alarm_early
Estela: A patrulha! Tu chamou a patrulha! Sai daqui, a gente pula no movimento!

=== lapa_piloto_r_escape
on: job_event lapa_piloto escape
kind: radio
note: escape
Estela: Todo mundo dentro. Pisa!

=== lapa_piloto_r_crew_hit
on: job_event lapa_piloto crew_hit
kind: radio
note: crew_hit
Estela: Pegaram um! Dirige direito, porra!

=== lapa_piloto_r_backup
on: job_event lapa_piloto backup
kind: radio
note: backup
Rádio PX: Atenção todas as viaturas: assalto a banco na Mem de Sá, fastback laranja em fuga.

=== lapa_piloto_r_heat_down
on: job_event lapa_piloto heat_down
kind: radio
note: heat_down
Estela: Perderam a gente. Calma agora, devagar até a troca.

=== lapa_piloto_r_hurry
on: job_event lapa_piloto hurry
kind: radio
note: hurry
Ademar: A cidade inteira tá na rua atrás de vocês. Acaba logo.
