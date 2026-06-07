# Plano Geral — Projetos de Jogos PICO-8

**Autor:** Yosef Ben Abraham
**Escopo:** fundação compartilhada pelos três jogos — Tom's Long Night, AlefStar e o futuro Mastermind-like.
**Status:** TRAVADO (v1 do plano).
**Idioma:** este documento de planejamento interno fica em PT-BR. Artefatos públicos (README, LICENSE, comentários de código, mensagens de commit e strings em tela) ficam em **inglês** — padrão internacional.

---

## 1. Modelo de dois níveis

Os três jogos são produtos separados, mas compartilham fundação. A organização vive em dois níveis:

- **Plano geral (este documento):** o que é comum aos três — motor, contrato de áudio, padrões de código, processo de projeto, segurança. Definido uma vez, reaproveitado sempre.
- **Plano individual (um por jogo):** o que é único — conceito, loop, *pitch*, conteúdo (currículo/fases/regras), trilha sonora específica, roadmap e backlog daquele jogo.

Regra de ouro: nada que seja comum aos três vive dentro de um jogo. Sobe pro motor.

---

## 2. Versionamento (DECISÃO TRAVADA)

Duas linhas de versão independentes, ambas em SemVer com os mesmos sufixos de pré-release que já usamos na frequencia (`-alpha`, `-beta`, `-rc`).

| Artefato | Início | Significado de 1.0.0 |
|---|---|---|
| **Motor (LUMINARY)** | `0.1.0` | API estável: um jogo pode depender sem quebrar |
| **Cada jogo** | `0.1.0-alpha` | Primeiro lançamento público (motor integrado, som, git, polido) |

Princípios:

- **Não resetamos pra 0.0.1.** Os jogos já rodam; SemVer versiona o produto do ponto de vista do jogador, não o esforço de refatoração. Resetar mentiria sobre a maturidade.
- O `v1` em `cartdata("..._v1")` **não é versão** — é o *namespace do save*. Como nunca houve linha SemVer pública, não estamos regredindo: estamos **estabelecendo a base agora**.
- **Versão do save é independente da versão do jogo.** Guardar um campo de schema no save; se o layout mudar, descartar/migrar de forma *fail-safe* (nunca carregar save corrompido).
- Tags no git prefixadas por projeto (monorepo): `luminary-v0.1.0`, `toms-v0.1.0-alpha`, etc.

Trajetória típica de um jogo: `0.1.0-alpha` (refatoração) → `0.x.0` (marcos: motor integrado, áudio estruturado) → `0.x.0-beta` (feature-complete + trilha composta) → `-rc` → `1.0.0` (lançamento público).

---

## 3. Estrutura de repositório (monorepo)

Um único repositório, porque o motor é compartilhado e mudanças motor+jogo devem ser atômicas.

```
/luminary/            # motor compartilhado (a "lib")
  core.lua            # máquina de estados, _init/_update/_draw, delays
  fx.lua              # particles, popups, screen shake, fx sprites
  audio.lua           # camada de som (ver §5)
  save.lua            # cartdata com versionamento de schema + fail-safe
  debug.lua           # konami code + telemetria
/games/
  toms/               # Tom's Long Night
  alefstar/           # AlefStar
  mastermind/         # (futuro)
/tools/               # build, minificação, empacotamento
/docs/                # este plano + planos individuais
.gitignore
README.md             # inglês
LICENSE               # inglês
CHANGELOG.md
```

Cada jogo importa o motor no build (concatenação de tabs) — o `.p8` final junta LUMINARY + código do jogo.

---

## 4. Motor compartilhado — LUMINARY

Extraído do que já existe (a base limpa do Tom's + a máquina de estados explícita do AlefStar). Módulos:

- **core** — `game = {state, update, draw}`, loop `_init/_update/_draw`, `set_state`, sistema de `delay(frames, cb)`.
- **fx** — `spawn_particle`, `spawn_popup`, `spawn_fx`, `shake_screen`; *pools* atualizados no loop.
- **audio** — ver §5.
- **save** — wrapper de `cartdata`/`dget`/`dset` com namespace, versão de schema e *defaults* fail-safe.
- **debug** — konami code, overlay de CPU/MEM/FPS/estado.

Convenção: o motor expõe funções com prefixo claro e não assume nada sobre o jogo. Estado global do jogo nunca mora no motor.

---

## 5. Contrato de áudio (pronto pro músico)

Os dois jogos hoje têm o banco de SFX praticamente vazio. O motor define a **interface**; o músico preenche os slots no editor do PICO-8 **sem tocar em código**.

- **IDs de SFX nomeados como constantes**, agrupados por jogo, num mapa único (`audio.lua`). Ex.: `SFX_CORRECT`, `SFX_WRONG`, `SFX_LEVELUP`, `SFX_HOOK`, `SFX_UI_MOVE`...
- **Slots reservados e documentados:** uma tabela neste repo lista cada slot (número, nome, gatilho, duração-alvo, sensação) — é o *brief* do compositor.
- **Música:** padrões de música reservados por estado (título, jogo, vitória, derrota). O motor só chama `music(track)`; qual pattern toca em cada estado é dado.
- O código chama sempre pelos nomes (`sfx(SFX_CORRECT)`), nunca por número cru. Assim o músico remaneja livremente sem quebrar nada.

Regra de jogo de SRS/feedback: o "ding" de acerto e o som de erro são metade do feedback de aprendizado — prioridade máxima no AlefStar.

---

## 6. Padrões de código

- **Estilo único** para os três (hoje Tom's é compacto, AlefStar é verboso — convergir). Decisão: indentação de 1 espaço idiomática do P8, nomes descritivos porém curtos.
- **Constantes nomeadas** para todo número mágico (ids de sprite, raios, contagem de lanes, durações). "Explicit units".
- **Locais em loops quentes** (mais rápido que global no P8); cachear globais/funções acessados em laço.
- **Micro-perf:** `x*x` em vez de `x^2` em laço; evitar alocação por frame.
- **Orçamento:** medir tokens (limite 8192) e chars (65535) a cada marco. Token é a moeda escassa.
- **Minificação no build** (shrinko8): fonte legível versionada, build minificado gerado — nunca o contrário.

---

## 7. Processo de projeto

- **Fonte de verdade = `.p8` (texto).** O `.p8.png` é *build*; nunca se edita o build. (Demonstrado: o código embutido no `.p8.png` é totalmente extraível — não é fonte canônica.)
- **Git:** branches por feature, `main` sempre buildável. `.gitignore` cobre builds intermediários.
- **Commits:** Conventional Commits em inglês (`feat:`, `fix:`, `refactor:`, `chore:`...).
- **CHANGELOG.md** mantido por release, formato Keep a Changelog.
- **Build reproduzível:** script em `/tools/` que concatena LUMINARY + jogo, minifica e exporta `.p8` e `.p8.png`.
- **Licença:** definir em inglês (sugestão: MIT para código; arte/áudio com licença própria).

---

## 8. Segurança e padrão internacional

- **Zero segredo no cartucho.** Todo `.p8`/`.p8.png` é aberto por definição (extraível em segundos). Nada sensível — chaves, tokens, dados pessoais — entra num cart. Se um jogo futuro usar rede/BBS, credenciais ficam fora.
- **Saves à prova de corrupção:** validar faixa de cada `dget`, defaults seguros, descartar schema incompatível. (O `dget(0) or 0` que você já usa é o embrião disso.)
- **Secrets fora do repo:** `.gitignore` + sem credenciais commitadas (mesma disciplina dos teus padrões SDB na frequencia).
- **Padrão internacional:** strings ASCII-only ou tabela de strings i18n-ready; código, README e licença em inglês; créditos e licença explícitos; metadados prontos pra itch/BBS.
- **Acessibilidade:** manter a escolha de fontes/contraste legíveis que você já pratica.

---

## 9. Próximos passos

Um jogo de cada vez, sobre esta fundação:

1. **Tom's Long Night** — primeiro, por ser o código mais limpo. Vira o molde onde provamos LUMINARY + processo sem o peso do SRS.
2. **AlefStar** — carro-chefe (SRS real = o diferencial "digno de nota"). Herda o motor já provado.
3. **Mastermind-like** — *greenfield*, já nasce maduro sobre LUMINARY.

Cada um ganha seu próprio plano individual em `/docs/` quando começarmos.
