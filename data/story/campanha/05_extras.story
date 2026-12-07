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

=== porto_maua_r_crane
on: job_event porto_maua crane
kind: radio
note: o guindaste larga uma pilha
Ademar: Olha pra cima! O guindasteiro largou uma pilha no corredor!

=== porto_maua_r_win
on: job_event porto_maua win
kind: radio
note: venceu
Ademar: Nenhum uísque chegou. O pessoal do cais vai brindar com água.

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
Ademar: A Kombi saiu. Fica perto, que esse povo não respeita nem fantasia.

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
Ademar: Chegou! O mestre-sala vai brilhar.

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
Rádio PX: Viaturas do estádio, fastback suspeito na avenida!

=== porto_maracana_r_heat_down
on: job_event porto_maracana heat_down
kind: radio
note: calor baixou
Ademar: Sumiu do rádio. Segue.

=== porto_maracana_r_half
on: job_event porto_maracana half
kind: radio
note: metade do caminho
Ademar: Gol! Ouviu? É o estádio. Metade do caminho.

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
Ademar: Achei que tu era melhor que isso.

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
Dona Zezé: Já tô vendo o túnel. Não me traz rabo.

=== aterro_fuga_r_win
on: job_event aterro_fuga win
kind: radio
note: venceu
Dona Zezé: Limpinho. Tu tá ficando famoso, menino.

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
Bigode: Que festa! Passa aqui pra pegar o teu.

=== aterro_pancadaria_r_lose
on: job_event aterro_pancadaria lose
kind: radio
note: perdeu
Bigode: Fraquinho hoje, hein.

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
Bigode: Na próxima, mais pé.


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
Bigode: Parecia descarga de navio. Passa aqui pra pegar o teu.

=== porto_pancadaria_r_lose
on: job_event porto_pancadaria lose
kind: radio
note: perdeu
Bigode: Os contêineres ganharam de ti, hein.
