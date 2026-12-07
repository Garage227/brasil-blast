# Brasil Blast — roteiro de locução do rádio

As vozes no jogo hoje são provisórias (TTS). Este é o roteiro para gravar com locutores de verdade.
Gravar em WAV mono 44.1 kHz, um arquivo por fala, nome = id (ex.: `s_id1.wav`), seco (sem reverb), a 20-30 cm do microfone.
Depois: colocar os arquivos em `tools/vo_takes/` e rodar `python3 tools/make_radio.py` (as gravações substituem o TTS automaticamente) (ou pedir pro Claude trocar).

Estilo: Rio, 1974 a 1979. Nada de nomes reais de rádios, marcas ou músicas.


## Dom Pantera, DJ da Suingue 94,1 FM (noite, grave, sorriso na voz)

- `s_id1` (FM): Suingue, noventa e quatro FM. A pista é sua, a noite é nossa.
- `s_id2` (FM): Aqui é o Dom Pantera, e você está ligado na Suingue. Só som pesado, do Méier ao Leblon.
- `s_dj1` (FM): Essa foi pra galera do baile de sábado. Quem tem cabelo black, levanta a mão!
- `s_dj2` (FM): Recado pro Juca, lá de Madureira: a rua inteira já ouviu falar do fastback laranja.
- `s_dj3` (FM): Atenção, motorista: o Aterro hoje parece pista de corrida. Vai com calma, irmão, que a polícia tá de olho.
- `s_dj4` (FM): Dez da noite, e o calor não passa. Segura essa, que vem mais suingue.
- `s_ad5` (FM): Toca-fitas Jangada. Auto-reverse, som estéreo e um ano de garantia. Jangada: o som que vai com você.

## Locutora/locutor da Maré Mansa 101,3 FM (calmo, íntimo)

- `m_id1` (FM): Maré Mansa, cento e um FM. Música pra quem não tem pressa.
- `m_dj1` (FM): Boa tarde. O sol se pondo no Arpoador, e a gente aqui com você, devagarinho.
- `m_dj2` (FM): Se você está parado no trânsito da Rio Branco, respira fundo. A próxima é pra você.
- `m_dj3` (FM): Maré Mansa informa: chuva fraca na Zona Sul e vento de sudoeste. Leve o guarda-chuva.
- `m_ad1` (FM): Discos Vitrola de Ouro, na Rua da Carioca. As melhores fitas cassete, com preço de camelô.

## Locutor da Rádio Cuíca 1180 AM (animado, estilo locutor de escola de samba)

- `c_id1` (AM): Rádio Cuíca, mil cento e oitenta AM! A rádio do samba e da gafieira!
- `c_dj1` (AM): Alô, alô, Madureira! Alô, Oswaldo Cruz! O samba não pode parar!
- `c_dj2` (AM): Atenção, sambistas: ensaio da Unidos do Cimento hoje à noite, na quadra. Entrada franca pras moças.
- `c_ad1` (AM): Pneus Sucuri. O pneu que não larga o asfalto nem debaixo de temporal. Sucuri: agarra e não solta.
- `c_ad2` (AM): Café Morro Alto, torrado na serra. O cafezinho do sambista.

## Locutor da Tagarela 860 AM (noticiário, firme, rápido)

- `t_id1` (AM): Rádio Tagarela, oitocentos e sessenta AM. A notícia na hora certa.
- `t_hora` (AM): Tagarela, hora certa. Quem não tem relógio tem a Tagarela.
- `t_n1` (AM): Plantão Tagarela. Mais um pega clandestino no Aterro do Flamengo terminou com dois carros destruídos e nenhum preso. A polícia promete endurecer.
- `t_n2` (AM): Plantão Tagarela. Um caminhão blindado foi visto saindo do cais do porto de madrugada, escoltado por carros sem placa. As autoridades não comentam.
- `t_n3` (AM): Economia. O quilo do feijão subiu de novo na feira. As donas de casa reclamam, e o governo pede paciência.
- `t_n4` (AM): Esporte. No clássico de domingo, o Sacopã venceu o Unidos da Penha por dois a um, com gol no último minuto.
- `t_n5` (AM): Trânsito. Fila no pedágio da ponte para Niterói. Na Avenida Brasil, um caminhão de laranjas tombou na altura da Penha.
- `t_n6` (AM): Tempo. Previsão de temporal no fim da tarde para toda a cidade. A Defesa Civil pede cuidado no Aterro e nas ladeiras de Santa Teresa.
- `t_n7` (AM): Polícia. O homem conhecido como Major, dono de oficinas na Zona Norte, nega qualquer ligação com as corridas clandestinas.
- `t_n8` (AM): Cidade. As obras do metrô fecharam mais uma faixa no centro. O carioca, como sempre, dá um jeito.
- `t_ad1` (AM): Guaraná Jatobá. Gelado, é outra coisa. Peça o seu no boteco mais perto.
- `t_ad2` (AM): Cera Lustra-Rei. O seu carro brilhando como no dia em que saiu da fábrica.
- `t_ad3` (AM): Oficina do Seu Dito, em Madureira. Lanternagem, pintura, motor, e aquele jeitinho. Fala com o Seu Dito.
