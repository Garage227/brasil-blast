# Abertura da carreira, o tunel e a conta do Seu Dito
# Convertido de mission_def.gd (COLD_OPEN, AFTER_PROLOGUE, DEBT_CALLS, DEBT_CLEARED).
# Formato: docs/STORY_FORMAT.md. Valide com: godot --headless res://tools/story_check.tscn

=== abertura_aterro
on: prologue
kind: scene
title: Aterro do Flamengo, 1974
> Meia-noite no Aterro do Flamengo. Chico Ventania acabou de ganhar o pega da vida dele, contra o fastback preto do Major.
> O Major não paga aposta. Manda buscar.
Chico Ventania: Motor feito, blindagem, foguete e mina. O Ventania tá no ponto. Até o túnel, ninguém me pega.

=== abertura_tres_semanas
on: new_career
kind: scene
title: Três semanas depois
> Na boca do túnel, uma viatura sem placa fechou a pista. Ninguém viu o Chico sair do carro. Ninguém viu ele de novo.
> Três semanas depois, o fastback laranja dele foi parar no ferro-velho do Seu Dito, em Madureira, todo furado de bala. Quem foi buscar foi o Juca, o irmão mais novo.
Juca: A polícia diz que o Chico fugiu. Ninguém nessa rua acredita. Eu também não.
Seu Dito: Voltou pelado, Juca: sem foguete, sem mina, motor de fábrica e a lataria uma peneira. O que prestava, os homens do Major arrancaram.
Seu Dito: E o teu irmão me deixou uma conta de três meses de oficina. Agora a conta é tua: parcela a cada três dias, que eu também tenho boca pra alimentar.
Seu Dito: O carro anda. Pra quem sabe dirigir, o telefone dessa oficina não para de tocar. Faz uns trampos, paga a conta e, quem sabe, descobre onde o Chico se meteu.

=== conta_atrasada_1
on: debt_missed 1
kind: phone
once: no
Seu Dito: Juca, a parcela venceu e eu não vi a cor do dinheiro. Juros de dez por cento, que é pra aprender a não dar mole.
Seu Dito: E eu mandei o Tonhão dar uma olhada em você no próximo serviço. Ele não é de papo.

=== conta_atrasada_2
on: debt_missed 2
kind: phone
once: no
Seu Dito: Outra parcela, garoto? O teu irmão pelo menos pagava atrasado. Tá na pindaíba de novo? Mais juros.
Seu Dito: O Tonhão vai de novo. E dessa vez leva o primo.

=== conta_atrasada_3
on: debt_missed 3
kind: phone
once: no
Seu Dito: Eu não tomo carro de ninguém, Juca. Mas não respondo pelo Tonhão. Paga essa conta.

=== conta_zerada
on: debt_paid
kind: phone
Seu Dito: Conta zerada. Quem diria, o caçula do Ventania honra o nome.
Seu Dito: Agora vai ver o que o Major fez com teu irmão. E não me traz o carro desse jeito de novo.

