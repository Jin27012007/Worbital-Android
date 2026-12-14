# ASTRAL FRONT — Implementação da Fatia Vertical

> Registro da primeira implementação executável. Descreve o que existe em código, como está organizado e quais decisões foram tomadas durante a implementação onde os documentos deixavam espaço. **Status: fatia vertical jogável no desktop e verificada por testes headless; ainda não testada em aparelho Android real.**

## 1. O que foi implementado

| Área | Implementação | Arquivos principais |
|---|---|---|
| Projeto | Godot **4.5.1-stable**, renderer Mobile, paisagem (`sensor_landscape`), viewport base 1280×720 com stretch `canvas_items/expand` | `project.godot`, `export_presets.cfg` |
| Conteúdo | Resources tipados com `definition_id` namespaced, manifest explícito, catálogo indexado, validação com códigos estáveis e hash SHA-256 do conteúdo | `scripts/domain/content/`, `data/` |
| Estado | Classes de estado RefCounted separadas das definições (estrela, sistema, órbita, planeta com componentes de combate/carteira/pesquisa, estruturas, armas, facções, participantes, projéteis) | `scripts/domain/world/`, `scripts/domain/match/` |
| Órbitas | Circulares, coplanares, analíticas; fase calculada por ticks inteiros módulo período (sem deriva) | `scripts/domain/orbital/orbital_model.gd` |
| Física | RK4 com passo fixo de 1/60 s; gravidade somada da estrela e dos dois planetas avaliada nos subinstantes; colisão contínua segmento × corpo em movimento; limites de vida e região | `scripts/domain/physics/projectile_simulator.gd` |
| Turnos | Máquina de fases, envelope de comando, validação estrutural/operacional/de domínio, transação atômica, idempotência por `command_id`, revisão de estado, eventos com sequência, T_turn em ticks inteiros, fechamento de rodada na ordem do contrato | `scripts/app/session/match_session.gd` |
| Combate | Escudo antes do núcleo, recarga após rodada completa sem dano consumindo Energia, reparo manual com custo/limite/intervalo, vitória por núcleo, empate simultâneo, desempate no limite de rodadas | `scripts/domain/combat/`, `match_session.gd` |
| Economia | Energia, Metal e Dados (inteiros, com capacidade); Reator, Mina e Laboratório instantâneos; duas pesquisas (Artilharia cinética I, Harmônicos de escudo I) | `scripts/domain/economy/`, `data/definitions/` |
| IA | Utilidade + busca limitada de mira com a mesma prévia do jogador; passa pelo mesmo validador; determinística; registra motivo da escolha | `scripts/domain/ai/simple_ai.gd` |
| Persistência | Snapshot versionado, payload JSON canônico com SHA-256, floats exatos, gravação via temporário + revalidação + backup + substituição, carregamento em sessão temporária com validação de invariantes, migrações sequenciais | `scripts/infrastructure/persistence/` |
| Apresentação | Menu, vista 2D do sistema, HUD de toque, prévia pontilhada, playback do intervalo T_turn com opção de pular, resultado, salvamento automático no início do turno do jogador | `scripts/presentation/`, `scenes/` |
| Testes | 50 testes headless (conteúdo, órbitas, física, turnos, combate, economia, save, IA, determinismo de partida completa) | `tests/` |

## 2. Estrutura

```text
project.godot / export_presets.cfg / icon.svg
data/
  catalogs/content_manifest.tres      # lista explícita de definições
  definitions/{stars,planets,resources,weapons,structures,technologies,factions,ai}/
  scenarios/duel_two_planets.tres     # cenário + parâmetros provisórios de balanceamento
scenes/{boot,menus,match}/
scripts/
  core/                               # constantes de simulação, JSON canônico, validação
  domain/{content,world,orbital,physics,combat,economy,match,ai}/
  app/{commands,session}/ app_state.gd  # AppState é o único autoload
  infrastructure/persistence/
  presentation/{common,menus,match}/
tests/run_tests.gd, tests/unit/, tests/tools/screenshot_match.gd
```

A estrutura segue a Arquitetura Técnica, com pastas criadas apenas para módulos que já têm código.

## 3. Decisões tomadas na implementação

Estas decisões preenchem lacunas dos documentos. Todas são revisáveis; as marcadas como parâmetro estão no cenário e não exigem mudança de código.

1. **Versão do motor:** Godot 4.5.1-stable. Resolve a pendência "Engine e versão" das Regras Fundamentais.
2. **Apresentação 2D:** a fatia desenha o sistema em 2D (vista superior), pois o modelo é coplanar. A física não depende disso; a troca para esferas 3D é uma mudança só de apresentação.
3. **Horizonte da prévia (parâmetro `preview_horizon_ticks`, inicial 150 = 2,5 s):** com a prévia completa e determinística, todo tiro acertaria. A prévia mostra o caminho exato apenas até o horizonte; depois disso, a pessoa vê somente a direção. A IA recebe exatamente a mesma prévia e, além do horizonte, só pode estimar em linha reta usando a órbita pública do alvo. Isso preserva "prévia = resolução real" (dentro do horizonte, o resultado é idêntico bit a bit) e "IA sem informação extra". O Conceito Base já previa "limite de pontos e duração" para a prévia.
4. **Simultaneidade:** colisões detectadas no mesmo passo físico de 1/60 s formam um lote. O dano do lote é aplicado e só depois se verifica vitória/empate, de modo que a ordem dos arrays não altera o resultado (há teste com a ordem invertida).
5. **Recursos inteiros:** saldos são inteiros com capacidade (`storage_capacity`). Cristal está no catálogo, mas não é usado nesta fatia.
6. **Escudo sem Energia suficiente:** a recarga não ocorre (regra única, sem redução proporcional).
7. **Perfis planetários** (composição, atmosfera, superfície) ainda não existem como Resources; `PlanetDefinition` tem somente propriedades físicas e visuais. Ficam para a etapa de Física Planetária.
8. **Projétil herda a velocidade orbital** do planeta de origem e nasce na superfície, mais `spawn_offset_uw`, na direção da mira. O ângulo é medido no referencial do sistema (0° = +X).
9. **Floats no save:** o parser JSON do Godot não faz ida e volta exata de decimais longos. O payload grava cada float como `f64:<hex IEEE-754>`. O arquivo continua sendo JSON inspecionável, e o carregamento reproduz o estado bit a bit (há teste disso, com um projétil em voo).
10. **Payload de eventos** é normalizado pela forma JSON no momento da emissão, para que o estado em memória e o carregado sejam idênticos.
11. **Fase orbital inicial:** a seed aplica um deslocamento de até ±0,35 rad na fase de cada planeta (`initial_phase_jitter_rad`); o estado do RNG é salvo.
12. **Pontos de save:** autosave ao abrir o turno do jogador e ao sair pelo botão; o save só é aceito em `AWAITING_COMMAND` ou `MATCH_FINISHED`.

## 4. Parâmetros provisórios do cenário

Todos ficam em `data/scenarios/duel_two_planets.tres` e nas definições de conteúdo; nenhum está fixado em script.

| Parâmetro | Valor inicial |
|---|---|
| G interno / massa da estrela / raio | 1,0 / 3 000 000 UM / 55 UW |
| Terra Nova: órbita, período, massa, raio | 320 UW, 90 s, 30 000 UM, 26 UW |
| Kharon: órbita, período, massa, raio | 560 UW, 150 s, 40 000 UM, 32 UW |
| T_turn | 120 ticks (2 s) |
| Canhão cinético | 25 de dano, 10 Energia, 70–240 UW/s, vida útil de 15 s, até 3 projéteis ativos por lado |
| Núcleo / escudo | 100 / 40; recarga de 10 por rodada por 5 Energia |
| Reparo | +20 núcleo, 25 Metal + 10 Energia, intervalo de 3 rodadas |
| Economia inicial | 30 Energia (+15/rodada), 60 Metal (+5/rodada), capacidade de 200 |
| Limite de rodadas | 40 |

Medição atual: uma partida IA × IA (seed 99) termina na rodada 8 por destruição de núcleo. É uma partida curta, e o balanceamento precisa ser ajustado em partidas com pessoas.

## 5. Desempenho medido (desktop, headless)

- Decisão completa da IA (busca de mira de 16×4 com 2 refinamentos): cerca de 200 ms.
- Prévia de mira do jogador (até 150 passos RK4): poucos milissegundos.
- Partida IA × IA completa: cerca de 3 s.

Esses números ainda precisam ser medidos em aparelho Android de referência. Se a IA ficar lenta, há duas opções: reduzir `aim_angle_samples`/`aim_power_samples` no perfil da IA, ou mover a busca para uma thread. A busca é uma consulta sem efeitos, permitida pelo contrato.

## 6. Versão web provisória

- Preset **Web** em `export_presets.cfg`: sem threads (dispensa os cabeçalhos COOP/COEP e o SharedArrayBuffer) e renderer `gl_compatibility` no web (`rendering_method.web`). As outras plataformas continuam com o renderer Mobile.
- `tools/build_web.sh` exporta, divide o `index.wasm` (cerca de 38 MB) em partes e converte o `index.pck` em `index.pck.json` (base64). Um pequeno script no `index.html` intercepta o `fetch` do carregador do Godot e remonta os dois arquivos.
- Testada no Chromium headless (WebGL por software): o menu, uma nova partida, um disparo e a resposta da IA funcionam. A decisão da IA leva cerca de 240 ms em WebAssembly.
- No navegador, o save usa o armazenamento local (IndexedDB). Ele pode não persistir em visualizadores com armazenamento restrito.

## 7. Pendências conhecidas

- Exportar e testar em Android real (desempenho, toque, `rename` do save).
- Validar se o horizonte da prévia de 2,5 s deixa a mira legível e desafiadora.
- Modo local de dois jogadores (a sessão já suporta; falta a interface).
- Interpolação visual de trilhas de projétil após pular a animação (é cosmético).
- Localização por arquivos de tradução (hoje há uma tabela pt-BR em `scripts/presentation/common/loc.gd`).
