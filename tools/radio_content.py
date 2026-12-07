"""Everything on Brasil Blast's dial and in the tape box (2026-12-05). Read by tools/make_radio.py,
which renders the audio and writes data/radio/manifest.json for core/car_radio.gd.

All of it is invented: bands, songs, stations, DJs, sponsors and news. No real songs, station
names or brands. Rio places (Madureira, Méier, Aterro, Arpoador) are real streets and bairros.

Song fields: id, title, artist, tape, style (soul / samba / bossa) and the arranger's knobs."""

SOUL_FORM = ["intro", "A", "A", "B", "A", "C", "B", "outro"]
SAMBA_FORM = ["intro", "A", "A", "B", "A", "B", "C", "outro"]
BOSSA_FORM = ["intro", "A", "B", "A", "C", "outro"]

SONGS = [
    # --- Banda Ferrugem: "Baile da Pedreira" (1976), Black Rio soul.
    dict(id="baile_da_pedreira", title="Baile da Pedreira", artist="Banda Ferrugem", tape="ferrugem", style="soul",
         bpm=108, seed=101, key="A", prog=["Am9", "D9", "Am9", "D9"], prog_b=["Fmaj7", "E7#9", "Dm9", "E7#9"],
         kick="x.....x.x..x....", snare="....X..g.g..X..g", hat="xxxxxxxxxxxxxxxx",
         bass="R..R.-o.R.5.b.R.", bass_b="R.-R..5.o.R.b..5", clav="..x.x..x..x.x..x", gtr="....x.......x...",
         lead=66, conga=True, form=SOUL_FORM),
    dict(id="cabelo_black", title="Cabelo Black", artist="Banda Ferrugem", tape="ferrugem", style="soul",
         bpm=100, seed=102, key="E", prog=["Em9", "Em9", "A13", "A13"], prog_b=["Cmaj7", "B7#9", "Em9", "B7#9"],
         kick="x..x..x.x.x...x.", snare="....X..g.g..X.gg", hat="xXxxxXxxxXxxxXxx",
         bass="R.-R.oR.-.R.boR.", bass_b="R.oR-.5.R.oR.b5o", clav="x.xx.x.xx.x.x.xx", gtr="..x...x...x...x.",
         lead=56, slap=True, form=SOUL_FORM),
    dict(id="domingo_no_asfalto", title="Domingo no Asfalto", artist="Banda Ferrugem", tape="ferrugem", style="soul",
         bpm=94, seed=103, key="D", minor=False, prog=["Dmaj9", "Bm7", "Em9", "A13"], prog_b=["Gmaj7", "F#m7", "Em9", "A7sus"],
         kick="x......xx.......", snare="....X..g..g.X...", hat="x.x.x.x.x.x.x.xx",
         bass="R...-.5.R..o..b.", bass_b="R..5..o.R..3.5..", clav="", gtr="..x...x...x...x.",
         lead=73, strings=True, legato=True, lead_base=72, form=SOUL_FORM),
    # --- Toninho Veludo & Os Metais: "Veludo" (1978).
    dict(id="passo_do_leao", title="Passo do Leão", artist="Toninho Veludo & Os Metais", tape="veludo", style="soul",
         bpm=116, seed=104, key="G", prog=["Gm7", "Gm7", "Cm7", "D7#9"], prog_b=["Ebmaj7", "D7#9", "Gm7", "D7#9"],
         kick="x.x...x.x.x..x..", snare="....X..g....X.gX", hat="xoxxxoxxxoxxxoxx",
         bass="R.oR.-R.5.oR-.Ro", bass_b="R.-.o.R.b.5.R.o.", clav="x.x.x.xxx.x.x.xx", gtr="x.x.x.x.x.x.x.x.",
         lead=17, slap=True, form=SOUL_FORM),
    dict(id="noite_no_viaduto", title="Noite no Viaduto", artist="Toninho Veludo & Os Metais", tape="veludo", style="soul",
         bpm=86, seed=105, key="C", prog=["Cm9", "F13", "Cm9", "F13"], prog_b=["Abmaj7", "G7#9", "Cm9", "G7#9"],
         kick="x.......x.x.....", snare="....X.......X..g", hat="x.x.x.x.x.x.x.x.",
         bass="R.....5...R..b..", bass_b="R..........o.5..", clav="", gtr="....x.......x...",
         lead=65, strings=True, legato=True, kit=8, form=SOUL_FORM),
    dict(id="suingue_do_meier", title="Suingue do Méier", artist="Toninho Veludo & Os Metais", tape="veludo", style="soul",
         bpm=112, seed=106, key="F", prog=["Fm9", "Bb9", "Fm9", "Bb9"], prog_b=["Dbmaj7", "C7#9", "Fm9", "C7#9"],
         kick="x.....x.x..x..x.", snare="....X..g.g..X..g", hat="xxxXxxxXxxxXxxxX",
         bass="R..Ro-5.R.-R.bo.", bass_b="R.o.R-5.R.oR-b.5", clav="..xx..x...xx..x.", gtr="x...x...x...x...",
         lead=56, conga=True, form=SOUL_FORM),
    # --- G.R. Unidos do Cimento: "Batuque no Cimento" (1974), samba.
    dict(id="surdo_de_primeira", title="Surdo de Primeira", artist="Unidos do Cimento", tape="cimento", style="samba",
         bpm=100, seed=201, key="C", prog=["C6", "A7", "Dm7", "G7", "C6", "C7", "F6", "Fm6"],
         prog_b=["Em7", "A7", "Dm7", "G7", "C6", "A7", "D7", "G7"], lead=57, lead2=71, cuica=True, form=SAMBA_FORM),
    dict(id="amanhecer_em_madureira", title="Amanhecer em Madureira", artist="Unidos do Cimento", tape="cimento", style="samba",
         bpm=96, seed=202, key="G", prog=["G6", "E7", "Am7", "D7", "Bm7", "E7", "Am7", "D7"],
         prog_b=["Cmaj7", "Cm6", "Bm7", "E7", "Am7", "D7", "G6", "D7"], lead=73, lead2=56, lead_base=72, pad=True, form=SAMBA_FORM),
    dict(id="pandeiro_de_prata", title="Pandeiro de Prata", artist="Unidos do Cimento", tape="cimento", style="samba",
         bpm=104, seed=203, key="D", minor=True, prog=["Dm6", "Dm6", "A7", "A7", "A7", "A7", "Dm6", "D7"],
         prog_b=["Gm6", "Gm6", "Dm6", "Dm6", "E7", "E7", "A7", "A7"], lead=71, lead2=57, low2=True, cuica=True, form=SAMBA_FORM),
    # --- Conjunto Gafieira Estrela: "Salão Estrela" (1972).
    dict(id="gafieira_das_tres", title="Gafieira das Três", artist="Conjunto Gafieira Estrela", tape="estrela", style="samba",
         bpm=98, seed=204, key="F", prog=["F6", "D7", "Gm7", "C7", "Am7", "D7", "Gm7", "C7"],
         prog_b=["Bbmaj7", "Bbm6", "Am7", "D7", "Gm7", "C7", "F6", "C7"], lead=66, lead2=57, low2=True,
         cav="x..x.x.xx..x.x.x", form=SAMBA_FORM),
    dict(id="trombone_malandro", title="Trombone Malandro", artist="Conjunto Gafieira Estrela", tape="estrela", style="samba",
         bpm=102, seed=205, key="Bb", prog=["Bb6", "G7", "Cm7", "F7", "Dm7", "G7", "Cm7", "F7"],
         prog_b=["Ebmaj7", "Ebm6", "Dm7", "G7", "Cm7", "F7", "Bb6", "F7"], lead=57, lead2=56, lead_base=55, form=SAMBA_FORM),
    dict(id="chorinho_da_madrugada", title="Chorinho da Madrugada", artist="Conjunto Gafieira Estrela", tape="estrela", style="samba",
         bpm=92, seed=206, key="A", minor=True, prog=["Am6", "E7", "Am6", "A7", "Dm6", "Am6", "B7", "E7"],
         prog_b=["C6", "G7", "C6", "E7", "Am6", "F7", "E7", "E7"], lead=73, lead2=71, lead_base=72, cav_prog=105,
         tamb="x...x.x.x...x.x.", form=SAMBA_FORM),
    # --- Lúcia Mar: "Mar de Dentro" (1977), MPB.
    dict(id="arpoador_as_seis", title="Arpoador às Seis", artist="Lúcia Mar", tape="lucia", style="bossa",
         bpm=66, seed=301, key="F", prog=["Fmaj7", "Gm7", "C9", "Fmaj7", "Bbmaj7", "Bbm6", "Am7", "D7b9"],
         prog_b=["Gm7", "C9", "Am7", "D7b9", "Gm7", "C9", "Fmaj7", "C9"], lead=73, lead2=11, keys=True, form=BOSSA_FORM),
    dict(id="brisa_de_marco", title="Brisa de Março", artist="Lúcia Mar", tape="lucia", style="bossa",
         bpm=70, seed=302, key="D", minor=True, prog=["Dm9", "G13", "Dm9", "G13", "Em7b5", "A7b9", "Dm9", "A7b9"],
         prog_b=["Bbmaj7", "A7b9", "Dm9", "Dm9", "Gm7", "C9", "Fmaj7", "A7b9"], lead=11, lead2=24, keys=True, form=BOSSA_FORM),
    dict(id="cafe_sem_pressa", title="Café sem Pressa", artist="Lúcia Mar", tape="lucia", style="bossa",
         bpm=64, seed=303, key="Eb", prog=["Ebmaj7", "Cm7", "Fm7", "Bb9", "Gm7", "C7b9", "Fm7", "Bb9"],
         prog_b=["Abmaj7", "Abm6", "Gm7", "C7b9", "Fm7", "Bb9", "Ebmaj7", "Bb9"], lead=59, lead2=73, lead_base=60, form=BOSSA_FORM),
    # --- Trio Cais: "Bossa do Cais" (1969).
    dict(id="ladeira_lenta", title="Ladeira Lenta", artist="Trio Cais", tape="trio_cais", style="bossa",
         bpm=68, seed=304, key="A", minor=True, prog=["Am9", "D9", "Am9", "D9", "Bm7b5", "E7b9", "Am9", "E7b9"],
         prog_b=["Fmaj7", "E7b9", "Am9", "A7", "Dm9", "G13", "Cmaj7", "E7b9"], lead=0, lead2=73, keys=False, form=BOSSA_FORM),
    dict(id="sambinha_de_bolso", title="Sambinha de Bolso", artist="Trio Cais", tape="trio_cais", style="bossa",
         bpm=74, seed=305, key="G", prog=["Gmaj7", "Em7", "Am7", "D9", "Bm7", "E7b9", "Am7", "D9"],
         prog_b=["Cmaj7", "Cm6", "Bm7", "E7b9", "Am7", "D9", "Gmaj7", "D9"], lead=11, lead2=65, keys=True, form=BOSSA_FORM),
]

JINGLES = [
    dict(id="j_suingue", style="soul", bpm=108, seed=401, key="A", prog=["Am9", "D9", "E7#9"], bars=3, lead=56),
    dict(id="j_mare", style="bossa_j", bpm=80, seed=402, key="F", prog=["Fmaj7", "Bbmaj7", "Fmaj7"], bars=3, lead=11),
    dict(id="j_cuica", style="samba", bpm=100, seed=403, key="C", prog=["C6", "G7", "C6"], bars=3, lead=57),
    dict(id="j_tagarela", style="news", bpm=120, seed=404, key="D", prog=["D", "A7", "D"], bars=3, lead=56),
    dict(id="j_plantao", style="news", bpm=132, seed=405, key="Bb", prog=["Bbm", "F7", "Bbm"], bars=2, lead=61),
    dict(id="j_ad_soul", style="soul", bpm=112, seed=406, key="G", prog=["G6", "C9", "D9", "G6"], bars=4, lead=66),
    dict(id="j_ad_samba", style="samba", bpm=100, seed=407, key="F", prog=["F6", "C7", "C7", "F6"], bars=4, lead=71),
]

## Voice lines: id -> (band, text). "fm" voices keep more top end, "am" voices are band-limited.
VOICES = {
    # Suingue 94 FM: Dom Pantera, the night DJ.
    "s_id1": ("fm", "Suingue, noventa e quatro FM. A pista é sua, a noite é nossa."),
    "s_id2": ("fm", "Aqui é o Dom Pantera, e você está ligado na Suingue. Só som pesado, do Méier ao Leblon."),
    "s_dj1": ("fm", "Essa foi pra galera do baile de sábado. Quem tem cabelo black, levanta a mão!"),
    "s_dj2": ("fm", "Recado pro Juca, lá de Madureira: a rua inteira já ouviu falar do fastback laranja."),
    "s_dj3": ("fm", "Atenção, motorista: o Aterro hoje parece pista de corrida. Vai com calma, irmão, que a polícia tá de olho."),
    "s_dj4": ("fm", "Dez da noite, e o calor não passa. Segura essa, que vem mais suingue."),
    "s_ad5": ("fm", "Toca-fitas Jangada. Auto-reverse, som estéreo e um ano de garantia. Jangada: o som que vai com você."),
    # Maré Mansa 101 FM.
    "m_id1": ("fm", "Maré Mansa, cento e um FM. Música pra quem não tem pressa."),
    "m_dj1": ("fm", "Boa tarde. O sol se pondo no Arpoador, e a gente aqui com você, devagarinho."),
    "m_dj2": ("fm", "Se você está parado no trânsito da Rio Branco, respira fundo. A próxima é pra você."),
    "m_dj3": ("fm", "Maré Mansa informa: chuva fraca na Zona Sul e vento de sudoeste. Leve o guarda-chuva."),
    "m_ad1": ("fm", "Discos Vitrola de Ouro, na Rua da Carioca. As melhores fitas cassete, com preço de camelô."),
    # Rádio Cuíca 1180 AM: o locutor do samba.
    "c_id1": ("am", "Rádio Cuíca, mil cento e oitenta AM! A rádio do samba e da gafieira!"),
    "c_dj1": ("am", "Alô, alô, Madureira! Alô, Oswaldo Cruz! O samba não pode parar!"),
    "c_dj2": ("am", "Atenção, sambistas: ensaio da Unidos do Cimento hoje à noite, na quadra. Entrada franca pras moças."),
    "c_ad1": ("am", "Pneus Sucuri. O pneu que não larga o asfalto nem debaixo de temporal. Sucuri: agarra e não solta."),
    "c_ad2": ("am", "Café Morro Alto, torrado na serra. O cafezinho do sambista."),
    # Tagarela 860 AM: news, the time, talk.
    "t_id1": ("am", "Rádio Tagarela, oitocentos e sessenta AM. A notícia na hora certa."),
    "t_hora": ("am", "Tagarela, hora certa. Quem não tem relógio tem a Tagarela."),
    "t_n1": ("am", "Plantão Tagarela. Mais um pega clandestino no Aterro do Flamengo terminou com dois carros destruídos e nenhum preso. A polícia promete endurecer."),
    "t_n2": ("am", "Plantão Tagarela. Um caminhão blindado foi visto saindo do cais do porto de madrugada, escoltado por carros sem placa. As autoridades não comentam."),
    "t_n3": ("am", "Economia. O quilo do feijão subiu de novo na feira. As donas de casa reclamam, e o governo pede paciência."),
    "t_n4": ("am", "Esporte. No clássico de domingo, o Sacopã venceu o Unidos da Penha por dois a um, com gol no último minuto."),
    "t_n5": ("am", "Trânsito. Fila no pedágio da ponte para Niterói. Na Avenida Brasil, um caminhão de laranjas tombou na altura da Penha."),
    "t_n6": ("am", "Tempo. Previsão de temporal no fim da tarde para toda a cidade. A Defesa Civil pede cuidado no Aterro e nas ladeiras de Santa Teresa."),
    "t_n7": ("am", "Polícia. O homem conhecido como Coronel, dono de oficinas na Zona Norte, nega qualquer ligação com as corridas clandestinas."),
    "t_n8": ("am", "Cidade. As obras do metrô fecharam mais uma faixa no centro. O carioca, como sempre, dá um jeito."),
    "t_ad1": ("am", "Guaraná Jatobá. Gelado, é outra coisa. Peça o seu no boteco mais perto."),
    "t_ad2": ("am", "Cera Lustra-Rei. O seu carro brilhando como no dia em que saiu da fábrica."),
    "t_ad3": ("am", "Oficina do Seu Dito, em Madureira. Lanternagem, pintura, motor, e aquele jeitinho. Fala com o Seu Dito."),
}

## The dial, in order. pattern: I = station jingle + an ID line, S = next song, D = DJ line,
## A = ad (spot bed + ad line), N = news (plantão sting + a bulletin), H = time call.
STATIONS = [
    dict(id="suingue", name="Suingue", freq="94,1 FM", band="fm", jingle="j_suingue", ad_bed="j_ad_soul",
         style="soul", pattern="ISSDSASDSS", ids=["s_id1", "s_id2"], djs=["s_dj1", "s_dj2", "s_dj3", "s_dj4"], ads=["s_ad5", "t_ad1"]),
    dict(id="mare", name="Maré Mansa", freq="101,3 FM", band="fm", jingle="j_mare", ad_bed="j_ad_soul",
         style="bossa", pattern="ISDSSASD", ids=["m_id1"], djs=["m_dj1", "m_dj2", "m_dj3"], ads=["m_ad1", "t_ad2"]),
    dict(id="cuica", name="Rádio Cuíca", freq="1180 AM", band="am", jingle="j_cuica", ad_bed="j_ad_samba",
         style="samba", pattern="ISSDSAS", ids=["c_id1"], djs=["c_dj1", "c_dj2"], ads=["c_ad1", "c_ad2"]),
    dict(id="tagarela", name="Tagarela", freq="860 AM", band="am", jingle="j_tagarela", ad_bed="j_ad_samba",
         style="mixed", pattern="INNASHNNAS", ids=["t_id1"], djs=[], news=["t_n1", "t_n2", "t_n3", "t_n4", "t_n5", "t_n6", "t_n7", "t_n8"],
         ads=["t_ad1", "t_ad2", "t_ad3"], songs=["amanhecer_em_madureira", "cafe_sem_pressa", "gafieira_das_tres", "ladeira_lenta"]),
]

## Tapes: how you get each one. "start" = in the deck of the Ventania from day one (Chico's own
## mix); "shop" = Discos do Largo stall in the hub, from tier `tier`; "found" = only in wrecks.
TAPES = [
    dict(id="fita_do_chico", title="Fita do Chico", artist="gravada do rádio, letra do Chico na etiqueta", year=1974,
         songs=["baile_da_pedreira", "amanhecer_em_madureira", "noite_no_viaduto", "arpoador_as_seis"], how="start", price=0,
         colour="#d8c8a0"),
    dict(id="ferrugem", title="Baile da Pedreira", artist="Banda Ferrugem", year=1976,
         songs=["baile_da_pedreira", "cabelo_black", "domingo_no_asfalto"], how="shop", tier=1, price=220, colour="#c4501c"),
    dict(id="cimento", title="Batuque no Cimento", artist="Unidos do Cimento", year=1974,
         songs=["surdo_de_primeira", "amanhecer_em_madureira", "pandeiro_de_prata"], how="shop", tier=1, price=180, colour="#2f7a3a"),
    dict(id="lucia", title="Mar de Dentro", artist="Lúcia Mar", year=1977,
         songs=["arpoador_as_seis", "brisa_de_marco", "cafe_sem_pressa"], how="shop", tier=1, price=260, colour="#2c6fa8"),
    dict(id="veludo", title="Veludo", artist="Toninho Veludo & Os Metais", year=1978,
         songs=["passo_do_leao", "noite_no_viaduto", "suingue_do_meier"], how="shop", tier=2, price=320, colour="#6a2a6e"),
    dict(id="estrela", title="Salão Estrela", artist="Conjunto Gafieira Estrela", year=1972,
         songs=["gafieira_das_tres", "trombone_malandro", "chorinho_da_madrugada"], how="shop", tier=2, price=280, colour="#d9a520"),
    dict(id="trio_cais", title="Bossa do Cais", artist="Trio Cais", year=1969,
         songs=["ladeira_lenta", "sambinha_de_bolso"], how="found", price=0, colour="#8a8a86"),
]
