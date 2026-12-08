# ROTEIRO DE TRABALHO v0.2 — as últimas falas que ainda diziam "Coronel" (rádio e freeze-frame)
# Com este arquivo, nenhum beat ativo fala do Coronel. Os ids de trampo (final_coronel) ficam iguais.

=== rival_marcao_major
on: job_accept aterro_pega_marcao
replaces: rival_marcao
priority: 10
note: Cidade de Deus: freeze-frame com cartão de apresentação.
[shot: stage district=copacabana tod=night at=400 cam=front move=pull cars=furacao_v8 people=marcao]
[music: alquimistas]
[freeze]
[card: Este é o Marcão Turbo. | Furacão V8, oito cilindros e nenhum neurônio de reserva. Dirige pro Major e nunca recusou um pega. | who=marcao]

=== porto_maua_r_lose_major
on: job_event porto_maua lose
kind: radio
replaces: porto_maua_r_lose
Ademar: Chegou no galpão. Amanhã esse uísque tá carimbado e na mesa do Major.

=== ponte_comboio_r_lose_major
on: job_event ponte_comboio lose
kind: radio
replaces: ponte_comboio_r_lose
Sônia Faísca: Chegaram em Niterói. O Major agora tem arma pra uma guerra.

=== lapa_blindados_r_target_down_major
on: job_event lapa_blindados target_down
kind: radio
replaces: lapa_blindados_r_target_down
Ademar: Um blindado a menos! Dançou. O Major vai ter que preencher formulário.

=== lapa_blindados_r_lose_major
on: job_event lapa_blindados lose
kind: radio
replaces: lapa_blindados_r_lose
Ademar: Os blindados passaram. O Major nem precisou olhar pra trás.
