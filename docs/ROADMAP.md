# Roadmap — Sprints (ponteiros)

Trabalho em sprints curtos `S0, S1, ...`, um jogo de cada vez.
Foundation + Tom's primeiro (Tom's é o molde onde o LUMINARY é provado);
depois AlefStar (carro-chefe) herda o motor pronto; Mastermind por último.

Documento interno em PT-BR. Detalhe de cada sprint entra aqui quando começa.

---

## Trilha 1 — Fundação + Tom's

### S0 — Fundação  ✅ (hoje)
Scaffold do monorepo, higiene de repo (README/LICENSE/.gitignore/CHANGELOG),
docs (plano geral, este roadmap, audio brief), esqueletos do LUMINARY,
stub do pipeline de build, baselines pré-refatoração importados.
**Saída:** repo inicializável e empurrável; ponteiros prontos.

### S1 — Tom's no monorepo + pipeline real
Buildar `games/toms/toms.p8` via `#include` + shrinko8 -> `.p8` e `.p8.png`.
Tom's roda idêntico, só relocado e buildando da fonte.
**Saída:** pipeline fonte->build provado. `toms v0.1.0-alpha`.

### S2 — Extrair LUMINARY core
Mover máquina de estados + `delay` + loop do Tom's para `luminary/core.lua`;
Tom's passa a consumir via include.
**Saída:** core compartilhado provado num jogo real.

### S3 — LUMINARY fx + save + debug
`fx.lua` (partículas/popups/shake), `save.lua` (cartdata + schema + fail-safe),
`debug.lua` (konami + overlay). Tom's consome tudo.

### S4 — Interface de áudio + brief
Nomear slots de SFX, reservar tracks de música por estado, preencher
`docs/AUDIO-BRIEF.md`. Tom's chama som por nome.
**Saída:** estrutura de som pronta (o músico pode compor).

### S5 — Padrões + minificação + RC
Passada de estilo único, constantes nomeadas, orçamento de token/char,
build minificado. `toms v1.0.0-rc` -> `v1.0.0` no lançamento público.

---

## Trilha 2 — AlefStar (carro-chefe)
Série própria (`SA0...`) sobre o LUMINARY já provado: onboard no motor,
revisão do SRS (SM-2), áudio de feedback (crítico num jogo de aprendizado),
i18n, polimento, RC -> `1.0.0`.

## Trilha 3 — Mastermind (futuro)
Greenfield sobre o motor maduro. Conceito: deduzir uma regra oculta
(engenharia reversa), não um código fixo. Cresce por profundidade de regra.
