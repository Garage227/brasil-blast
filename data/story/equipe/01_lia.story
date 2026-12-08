# Equipe: falas da Lia como ala (mission/crew_wing.gd). RASCUNHO, texto provisório:
# o Daniel reescreve. Cada beat é uma variação; o jogo sorteia uma por vez.
# Gatilho: job_event * crew_lia_<fala> (vale em qualquer trampo; troque * pelo id do
# trampo para uma fala só daquele trampo). Falas: hello, attack, kill, trouble, saved, down,
# revived, grabbed, out, player_hurt, praise, win, bait, hurry.
# Flags que o jogo grava: preso_lia (capturada), morto_lia (morta), salvou_lia (Juca salvou ela).

=== equipe_lia_hello_1
on: job_event * crew_lia_hello
kind: radio
Lia: Seu Dito mandou eu vir com a caçamba. Tô na tua cola, Juca.

=== equipe_lia_hello_2
on: job_event * crew_lia_hello
kind: radio
Lia: Cheguei! A Neusa da caçamba tá carregada.

=== equipe_lia_attack_1
on: job_event * crew_lia_attack
kind: radio
Lia: Esse é meu!

=== equipe_lia_attack_2
on: job_event * crew_lia_attack
kind: radio
Lia: Vou pelo lado dele!

=== equipe_lia_attack_3
on: job_event * crew_lia_attack
kind: radio
Lia: Deixa esse comigo!

=== equipe_lia_kill_1
on: job_event * crew_lia_kill
kind: radio
Lia: Peguei um! Vai pro ferro-velho do Seu Dito.

=== equipe_lia_kill_2
on: job_event * crew_lia_kill
kind: radio
Lia: Esse não solda mais!

=== equipe_lia_kill_3
on: job_event * crew_lia_kill
kind: radio
Lia: Mais um!

=== equipe_lia_trouble_1
on: job_event * crew_lia_trouble
kind: radio
Lia: Juca! Tem um na minha cola!

=== equipe_lia_trouble_2
on: job_event * crew_lia_trouble
kind: radio
Lia: Tira esse cara de mim, Juca!

=== equipe_lia_trouble_3
on: job_event * crew_lia_trouble
kind: radio
Lia: Tão furando a caçamba!

=== equipe_lia_saved_1
on: job_event * crew_lia_saved
kind: radio
Lia: Valeu, Juca! Te devo uma cerveja.

=== equipe_lia_saved_2
on: job_event * crew_lia_saved
kind: radio
Lia: Ufa! O Chico não fazia melhor.

=== equipe_lia_down_1
on: job_event * crew_lia_down
kind: radio
Lia: Motor morreu! Juca, me cobre!

=== equipe_lia_down_2
on: job_event * crew_lia_down
kind: radio
Lia: Tô parada! Segura eles longe da caçamba!

=== equipe_lia_revived_1
on: job_event * crew_lia_revived
kind: radio
Lia: Pegou no tranco! Voltei!

=== equipe_lia_revived_2
on: job_event * crew_lia_revived
kind: radio
Lia: Tô de pé, bora!

=== equipe_lia_grabbed_1
on: job_event * crew_lia_grabbed
kind: radio
Lia: Juca! Me tiraram do carro! JUCA!

=== equipe_lia_out_1
on: job_event * crew_lia_out
kind: radio
Lia: Pulei antes do fogo. Tô inteira, mas a caçamba já era.

=== equipe_lia_player_hurt_1
on: job_event * crew_lia_player_hurt
kind: radio
Lia: Juca, tão te furando!

=== equipe_lia_player_hurt_2
on: job_event * crew_lia_player_hurt
kind: radio
Lia: Cuidado, tem um atrás de você!

=== equipe_lia_praise_1
on: job_event * crew_lia_praise
kind: radio
Lia: Isso, laranjinha!

=== equipe_lia_praise_2
on: job_event * crew_lia_praise
kind: radio
Lia: Belo tiro!

=== equipe_lia_praise_3
on: job_event * crew_lia_praise
kind: radio
Lia: A Neusa do capô tá cantando bonito.

=== equipe_lia_win_1
on: job_event * crew_lia_win
kind: radio
Lia: Acabou. Vamo embora antes que chegue mais.

=== equipe_lia_bait_1
on: job_event * crew_lia_bait
kind: radio
Lia: Ei, vocês! Aqui, ó! Vem pegar a caçamba!

=== equipe_lia_hurry_1
on: job_event * crew_lia_hurry
kind: radio
Lia: Aguenta, Juca! Tô ouvindo o motor do Ademar!

# ---------------------------------------------------------------- consequências (rascunho)

=== equipe_lia_presa_aviso
on: hub
kind: phone
if: preso_lia
once: yes
speaker: Seu Dito
note: a Lia foi capturada num trampo. Regra da Bíblia: presa até a grande fuga do capítulo 3.
Seu Dito: Juca. Os homens do Major levaram a Lia. Ninguém fala onde.
Seu Dito: A caçamba voltou no guincho, sem ninguém dentro. Eu vou descobrir pra onde levaram ela.

=== equipe_lia_salvou_cais
on: job_won porto_cais
kind: scene
if: salvou_lia !preso_lia
once: yes
[shot: stage district=porto tod=dusk cam=close move=push at=900 cars=hero_coupe people=lia,juca]
Lia: Lá no cais, quando aquele sedan grudou em mim... valeu. Não conta pro Seu Dito que eu gritei.
