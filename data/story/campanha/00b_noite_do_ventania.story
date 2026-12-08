# A noite do Ventania (cold open)
# Convertido de data/missions/*.tres: intro (job_accept), outro (job_won) e rádio de cada trampo.
# Formato: docs/STORY_FORMAT.md. Valide com: godot --headless res://tools/story_check.tscn

# ---------------------------------------------------------------- A noite do Ventania (prologo_chico)

=== prologo_chico_r_start
on: job_start prologo_chico
kind: radio
note: início
Chico Ventania: Pé na tábua, Ventania. Túnel ou nada.

=== prologo_chico_r_backup
on: job_event prologo_chico backup
kind: radio
note: reforço chegou
Rádio PX: Mais carro do Major entrando no Aterro. Fecha esse fastback!

=== prologo_chico_r_half
on: job_event prologo_chico half
kind: radio
note: metade do caminho
Chico Ventania: Metade do Aterro. Foguete neles, mina na traseira. Vem!

=== prologo_chico_r_block
on: job_event prologo_chico block
kind: radio
note: barreira
Chico Ventania: Viatura sem placa na boca do túnel... Isso não é polícia. Irmão, se tu ouvir isso...

=== prologo_chico_r_lose
on: job_event prologo_chico lose
kind: radio
note: perdeu
Rádio PX: Fastback contido. O carro vai pro ferro-velho. O motorista vai com a gente.

