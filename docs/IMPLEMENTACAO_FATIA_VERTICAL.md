# ASTRAL FRONT — Implementação da Fatia Vertical

> Registro da primeira implementação executável. Descreve o que existe em código, como está organizado e quais decisões foram tomadas durante a implementação onde os documentos deixavam espaço. **Status: fatia vertical jogável no desktop e na web, com vista 3D em ¾, seleção de arquétipo e arsenal construível; verificada por 64 testes headless; ainda não testada em aparelho Android real.**

## 1. O que foi implementado

| Área | Implementação | Arquivos principais |
|---|---|---|
| Projeto | Godot **4.5.1-stable**, renderer Mobile, paisagem (`sensor_landscape`), viewport base 1280×720 com stretch `canvas_items/expand` | `project.godot`, `export_presets.cfg` |
| Conteúdo | Resources tipados com `definition_id` namespaced, manifest explícito, catálogo indexado, validação com códigos estáveis e hash SHA-256 do conteúdo | `scripts/domain/content/`, `data/` |
| Estado | Classes de estado RefCounted separadas das definições (estrela, sistema, órbita, planeta com componentes de combate/carteira/pesquisa, estruturas, armas, facções, participantes, projéteis) | `scripts/domain/world/`, `scripts/domain/match/` |
| Órbitas | Circulares, coplanares, analíticas; fase calculada por ticks inteiros módulo período (sem deriva) | `scripts/domain/orbital/orbital_model.gd` |
| Física | RK4 com passo fixo de 1/60 s; gravidade somada da estrela e dos dois planetas avaliada nos subinstantes; colisão contínua segmento × corpo em movimento; limites de vida e região | `scripts/domain/physics/projectile_simulator.gd` |
| Turnos | Máquina de fases, envelope de comando, validação estrutural/operacional/de domínio, transação atômica, idempotência por `command_id`, revisão de estado, eventos com sequência, T_turn em ticks inteiros, fechamento de rodada na ordem do contrato | `scripts/app/session/match_session.gd` |
| Combate | 5 armas (canhão cinético, canhão pesado, foguete, míssil guiado, laser de pulso) instaladas por estruturas; defesa automática (antiaéreo) que intercepta foguetes e mísseis; escudo antes do núcleo, recarga após rodada completa sem dano consumindo Energia, reparo manual com custo/limite/intervalo, vitória por núcleo, empate simultâneo, desempate no limite de rodadas | `scripts/domain/combat/`, `match_session.gd` |
| Economia | Energia, Metal, Cristal e Dados (inteiros, com capacidade); 20 estruturas instantâneas em 6 slots (econômicas, pesquisa, suporte, defesa, armas e uma exclusiva por arquétipo); reciclagem; 8 tecnologias em 4 ramos e 2 níveis | `scripts/domain/economy/`, `data/definitions/` |
| IA | Utilidade + busca limitada de mira com a mesma prévia do jogador; passa pelo mesmo validador; determinística; registra motivo da escolha | `scripts/domain/ai/simple_ai.gd` |
| Persistência | Snapshot versionado, payload JSON canônico com SHA-256, floats exatos, gravação via temporário + revalidação + backup + substituição, carregamento em sessão temporária com validação de invariantes, migrações sequenciais | `scripts/infrastructure/persistence/` |
| Apresentação | Menu, seleção de arquétipo, vista 3D em perspectiva ¾ (câmera fixa com arraste e zoom), HUD de toque em abas (Ações, Construir, Pesquisa, Planeta), prévia pontilhada, playback do intervalo T_turn com opção de pular, resultado, salvamento automático no início do turno do jogador | `scripts/presentation/`, `scenes/` |
| Arquétipos | 6 especializações planetárias (Industrial, Energética, Bélica, Fortificada, Científica, Logística) com modificadores aditivos limitados, estruturas iniciais, estrutura exclusiva com habilidade e vieses de IA | `faction_archetype.gd`, `data/definitions/factions/` |
| Eventos | Eventos dinâmicos com aviso prévio (erupção solar, tempestade iônica, chuva de meteoros), sorteados por fluxo RNG salvo e sempre simétricos | `dynamic_event_definition.gd`, `match_session.gd` |
| Testes | 64 testes headless (conteúdo, órbitas, física, turnos, combate, economia, save, IA, determinismo, arquétipos, arsenal, interceptação, eventos, rendição) | `tests/` |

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
2. **Apresentação 3D em ¾ sobre física coplanar:** a simulação continua 2D (plano orbital). A vista mapeia (x, y) do domínio para o plano XZ do mundo 3D, com 1 UW = 0,01 unidade e câmera inclinada a 52°. Os planetas são desenhados no raio físico real, para que o visual corresponda à colisão. A primeira versão usava vista superior 2D.
3. **Horizonte da prévia (parâmetro `preview_horizon_ticks`, inicial 150 = 2,5 s):** com a prévia completa e determinística, todo tiro acertaria. A prévia mostra o caminho exato apenas até o horizonte; depois disso, a pessoa vê somente a direção. A IA recebe exatamente a mesma prévia e, além do horizonte, só pode estimar em linha reta usando a órbita pública do alvo. Isso preserva "prévia = resolução real" (dentro do horizonte, o resultado é idêntico bit a bit) e "IA sem informação extra". O Conceito Base já previa "limite de pontos e duração" para a prévia.
4. **Simultaneidade:** colisões detectadas no mesmo passo físico de 1/60 s formam um lote. O dano do lote é aplicado e só depois se verifica vitória/empate, de modo que a ordem dos arrays não altera o resultado (há teste com a ordem invertida).
5. **Recursos inteiros:** saldos são inteiros com uma capacidade única para todos os recursos (`storage_capacity` + Reator/Depósito + modificador). Cristal começa em 10 e vem da Refinaria (+2 por rodada).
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
| G interno / massa da estrela / raio | 1,0 / 5 400 000 UM / 110 UW (anã vermelha 4 000 000 / 85; branca 6 900 000 / 125) |
| Terra Nova: órbita, período, massa, raio | 600 UW, 90 s, 30 000 UM, 26 UW |
| Kharon: órbita, período, massa, raio | 1 065 UW, 150 s, 40 000 UM, 32 UW |
| Região de combate | raio de 2 600 UW |
| T_turn | 120 ticks (2 s) |
| Canhão cinético | 25 de dano, 8 Energia + 4 Metal, 70–240 UW/s, vida útil de 15 s, até 3 projéteis ativos por lado, dispersão ±1,0° |
| Slots / Cristal inicial | 6 por planeta / 10 |
| Eventos dinâmicos | a partir da rodada 3, 45% de chance por rodada, intervalo mínimo de 4 rodadas |
| Núcleo / escudo | 200 / 60; recarga de 15 por rodada por 5 Energia |
| Reparo | +20 núcleo, 25 Metal + 10 Energia, intervalo de 3 rodadas |
| Economia inicial | 30 Energia (+15/rodada), 60 Metal (+5/rodada), capacidade de 200 |
| Limite de rodadas | 40 |

Medição atual: ver a seção 10 (simulações em lote IA × IA).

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

## 7. Segunda iteração: ¾, arquétipos e esqueletos de gameplay

![Seleção de arquétipo](img/selecao_arquetipo.png)

**Arquétipo antes da partida.** A tela de seleção (`scenes/menus/archetype_select.tscn`) mostra os dados pedidos em CONCEITO_BASE §7.6.3: bônus, limitação, estrutura exclusiva com custo, tecnologias características, estilo e contrajogo. O arquétipo da IA pode ser escolhido ou sorteado pela seed, de forma reproduzível. Os dez arquétipos estão disponíveis (§10.19). Industrial, Bélica e Fortificada são o núcleo do protótipo; os outros sete aparecem como "experimental".

**Nem todos começam armados.** Armas deixaram de ser automáticas: cada `WeaponState` nasce de uma estrutura de arma (`grants_weapon_id`) e some se ela for reciclada.

| Arquétipo | Começa com | Modificadores (pontos percentuais, aditivos) | Exclusiva (habilidade) |
|---|---|---|---|
| Industrial | Mina (sem arma) | Metal das minas +20; reciclar +10; armas avançadas +10 de Metal | Complexo de Manufatura: −20% de Metal na próxima construção, a cada 3 rodadas |
| Energética | Reator (sem arma) | Energia dos reatores +15; escudo e armas de energia −5 de Energia | Banco de Capacitores: +25 Energia a cada 3 rodadas |
| Bélica | Bateria cinética | munição −15 de Metal; dispersão −20; minas −10; estruturas econômicas +5 | Arsenal de Campanha: um disparo sem Metal a cada 2 rodadas |
| Fortificada | Antiaéreo (sem arma) | escudo absorve +5; reparo +5; armas +10 de Metal | Bastião de Defesa: −15% no dano de núcleo de um impacto a cada 3 rodadas |
| Científica | Laboratório (sem arma) | Dados +20; tecnologias de nível I −10; laboratório +10 e defesas +5 de Metal | Observatório Tático: revela recursos e pesquisa do adversário; prévia +0,5 s |
| Logística | Bateria cinética | capacidade +20; reciclar +5 | Centro de Logística: reciclagem com 100% do Metal a cada 2 rodadas |

Regras gerais dos modificadores:

- Cada modificador é limitado a ±25 pontos e validado no catálogo.
- Todos os modificadores são aplicados em `EconomyRules` com uma única regra de arredondamento inteiro ("meio para cima").
- A limitação da Energética ligada a dano em reatores depende de dano localizado em estruturas, que ainda não existe.

**Arsenal (CONCEITO_BASE §8.8, primeira versão de combate).** Os parâmetros de cada arma são independentes:

- `gravity_scale`
- propulsão inicial (`thrust_accel_uw_s2`/`thrust_ticks`)
- guiagem limitada por passo (`guidance_turn_rate_rad_s`, em direção ao `target_hint_id`)
- interceptabilidade
- recarga em rodadas

Esses parâmetros são copiados para o projétil no disparo. Assim, o simulador continua sem depender do catálogo, e a prévia segue idêntica à resolução real.

| Arma | Instalada por | Exige |
|---|---|---|
| Canhão pesado | Bateria pesada | Oficina |
| Foguete | Lançador de foguetes | — |
| Míssil guiado | Silo de mísseis | Guiagem I e Radar |
| Laser de pulso | Matriz de laser | Laser de pulso I e Cristal |

O laser usa `gravity_scale = 0`: o feixe é rápido, viaja em linha reta e é bloqueado pela estrela e pelos planetas.

**Defesa automática.** O Antiaéreo tem uma carga por rodada, recarregada no fechamento da rodada. Ele destrói foguetes e mísseis inimigos que entram a 90 UW do planeta e custa 4 de Energia por interceptação. Projéteis cinéticos e o laser não são interceptáveis. A prévia do atacante não considera a interceptação e mostra "interceptável".

**Outros sistemas em esqueleto:**

- **Suporte:** Radar e Rastreamento I aumentam o horizonte da prévia. A regra vale igualmente para a IA, porque ela usa `session.preview_fire`.
- **Estruturas:** Oficina (+10 no reparo), Gerador de escudo, Depósito e Refinaria.
- **Ações:** `construction.recycle` devolve 50% do Metal (Cristal e Dados não são devolvidos, §7.4). `match.surrender` dá a vitória ao adversário.
- **Eventos dinâmicos (EVENTOS_DINAMICOS P0/P1):** todo evento é anunciado uma rodada antes, tem duração em rodadas e é simétrico. O sorteio usa o fluxo `rng_states.events`, salvo no save (formato v2).
- **IA:** usa `ai_build_bias`/`ai_research_bias` do arquétipo. Sem arma, prioriza construir uma. Avalia no máximo duas armas prontas por decisão.

**Ainda não implementado nesta iteração** (resolvido na §8): dano localizado, luas/asteroides, campanha, geração procedural, outros modos de vitória, munições especiais e diplomacia. Frotas completas, EMP e armas gravitacionais continuam fora.

**Formato de save:** passou para a versão 2. Saves da versão 1 são recusados com `ERR_MIGRATION_MISSING`, porque o conteúdo mudou e o hash não confere.

## 8. Terceira iteração: protótipo completo (fases P0/P1 dos documentos)

![Partida no Cinturão de ferro](img/prototipo_cinturao.png)

Esta iteração aplica as fases P0/P1 de cada documento de sistema que se encaixa num duelo. Versões: jogo 0.3.0, regras 3, simulação 2, save 3, conteúdo 3 (98 definições geradas por `tools/gen_content.py`).

**Física planetária (FISICA_PLANETARIA).** `PlanetDefinition` ganhou uma ficha física:

- composição principal e secundária
- pressão atmosférica, temperatura, campo magnético, água, inclinação e período de rotação
- gravidade e densidade relativas, derivadas de massa e raio (validadas entre 0,5 e 1,8)

A composição dá bônus inteiros a minas, reatores, laboratórios e à resistência do núcleo, limitados a ±15. O campo magnético reduz a penalidade de tempestades iônicas (fraco 25%, moderado 50%, forte 75%).

A atmosfera tem altura de 0,35 × raio. Dentro dela, o projétil sofre arrasto quadrático relativo à velocidade do planeta: `a = −k · fator_da_arma · densidade · |v| · v`, com k = 0,006. A densidade cai linearmente até o topo. O fator de arrasto é 1,0 no canhão cinético, 1,2 no pesado, 0,6 no foguete, 0,5 no míssil e 0 no laser. O arrasto roda dentro do RK4, então a prévia continua idêntica ao resultado real (há teste para isso).

Os seis planetas são Terra Nova, Kharon, Ferrum, Glacies, Thalassa e Umbra. A aba **Planeta** mostra a ficha.

**Corpos menores e órbitas hierárquicas (DINAMICA_ORBITAL).**

- Luas orbitam o planeta, cuja posição já é analítica. A posição é resolvida recursivamente e tem massa, então desvia disparos.
- Asteroides (massa 0, só colisão) formam um cinturão.
- Um planetoide errante fica na órbita externa.
- Todo corpo menor pode ser atingido e bloqueia trajetórias.
- O raio orbital das luas fica entre o topo da atmosfera e 95% da esfera de Hill.

**Dano localizado (SISTEMA_DE_COMBATE).** Os slots ficam distribuídos no equador e giram com o planeta (`PlanetSurface`). O ponto de impacto escolhe o slot atingido e deixa uma cratera.

Ordem do dano:

1. Escudo (a munição perfurante ignora parte dele).
2. A estrutura do slot recebe uma parte do dano: cinético 50%, explosivo 60% (mais 25% aos slots vizinhos), energia 35%.
3. O restante vai ao núcleo.

Condições da estrutura:

| Condição | Integridade | Produção |
|---|---|---|
| Operacional | acima de 50% | 100% |
| Danificada | até 50% | 50% |
| Crítica | até 25% | 25% |
| Destroços | 0 | não opera; ocupa o slot até ser limpo (devolve 25% do Metal) |

Destruir uma estrutura de arma remove a arma. Estruturas podem ser reparadas por 40% do Metal da construção.

**Obras com tempo e cancelamento.** Algumas estruturas levam 1–2 rodadas para ficar prontas:

- 1 rodada: refinaria, gerador de escudo, bateria pesada, lançador de foguetes e exclusivas
- 2 rodadas: silo de mísseis e matriz de laser

Durante a obra, a estrutura tem metade da integridade e não funciona. Cancelar devolve 75% do Metal.

**Munições.** O canhão cinético e o pesado aceitam três munições:

| Munição | Efeito | Custo extra | Exige |
|---|---|---|---|
| Padrão | — | — | — |
| Perfurante | 90% do dano; 40% ignora o escudo | +4 Metal | Metalurgia de precisão I |
| Explosiva | dano explosivo | +3 Metal, +1 Cristal | Artilharia cinética I |

**Naves P0 (NAVES_FROTAS).** A Doca orbital libera duas naves. Ambas viajam numa rota com ETA em rodadas e chegam no fechamento da rodada. A posição exibida é interpolada.

- **Sonda:** sobre o planeta inimigo, revela estruturas, recursos e pesquisa por 4 rodadas. Sobre um corpo, rende Dados. O antiaéreo inimigo a derruba se tiver carga.
- **Extrator:** instala um posto num corpo livre ou reforça o próprio. O posto rende recursos e pontos de controle a cada rodada.

Um impacto inimigo destrói o posto e devolve o corpo à neutralidade.

**Modos, pontuação e objetivos (CONDICOES_DE_VITORIA).**

- **Duelo clássico:** vence quem destruir o núcleo. No limite de rodadas, desempatam núcleo, escudo e pontuação.
- **Duelo por pontos:** 24 rodadas; vence a maior pontuação.
- **Controle do planetoide:** vence quem segurar o planetoide por 6 rodadas seguidas.

A pontuação é pública e tem seis categorias: militar, território, economia, pesquisa, exploração e objetivos. Os objetivos secundários do modo são concedidos ao primeiro que cumprir e rendem recurso e pontos. Os modos e objetivos ficam na aba **Placar**.

![Placar](img/prototipo_placar.png)

**Eventos P1 (EVENTOS_DINAMICOS).** Quatro eventos novos, todos anunciados uma rodada antes:

- **Chuva de meteoroides:** atinge o mesmo slot de todos os planetas, de forma simétrica.
- **Descoberta de depósito:** +3 de rendimento em um corpo menor.
- **Perturbação logística:** naves em trânsito atrasam 1 rodada.
- **Atividade vulcânica:** planetas vulcânicos ganham +6 Metal, mas o escudo não recarrega.

**Diplomacia P0 (DIPLOMACIA).** Propor, aceitar, recusar ou romper uma trégua são ações livres: não gastam o turno nem avançam o tempo.

- A trégua dura 3 rodadas e proíbe disparos (`ERR_TREATY_ACTIVE`). Economia, obras e naves continuam.
- Uma proposta sem resposta expira no fim do turno do destinatário.
- Depois de uma proposta, há 4 rodadas de intervalo antes da próxima.
- A IA aceita quando está desarmada ou em clara desvantagem, e propõe quando está perdendo muito.

**Arena procedural (GERACAO_PROCEDURAL).** `ArenaGenerator` gera o sistema a partir de cenário-base + seed, de forma determinística: estrela, dois planetas distintos, luas iguais para os dois lados, 2–4 asteroides e um planetoide. A validação recusa:

- planeta perto demais da estrela ou fora da região
- órbitas sobrepostas
- lua instável
- assimetria de slots ou de luas

São até 12 tentativas antes de voltar ao cenário-base. O save guarda só a seed, e a arena é reconstruída ao carregar.

**Campanha P0/P1 (CAMPANHA).** *Fronteira de Kharon* tem cinco missões num grafo de pré-requisitos; a 4 é opcional e ramifica da 2. Cada missão define:

- contexto, briefing e restrições
- cenário (ou seed de arena) e modo
- arquétipos permitidos ao jogador
- arquétipo e dificuldade da IA

A vitória concede Metal, Cristal ou tecnologia inicial para as missões seguintes, com teto de 60 Metal e 20 Cristal (anti-snowball). `CampaignState` grava em `user://campaign.json`, separado do save da partida, por escrita atômica. Ele guarda conclusões, tentativas, histórico e a missão ativa, o que permite continuar uma missão pelo save.

![Campanha](img/prototipo_campanha.png)

**IA (IA_E_FACOES fases 0/1).**

- Percebe ameaças: projéteis inimigos previstos com o mesmo horizonte de prévia do jogador.
- Escolhe munição pelo escudo do alvo.
- Repara estruturas, limpa destroços e constrói Doca orbital quando há corpos disputáveis.
- Lança extratores ponderando rendimento/ETA (planetoide no modo controle) e sondas contra adversários sem antiaéreo.
- Ataca postos nos modos de pontos e controle e respeita tréguas.
- Há três perfis: Recruta, Padrão e Veterana.

**Interface.**

- Menu principal: Campanha / Escaramuça / Continuar.
- Escaramuça: mapa (clássico, Cinturão, Tempestades, arena procedural com seed), modo e dificuldade.
- HUD: abas **Frota** e **Placar**, seletor de munição, condição e reparo de cada estrutura, diálogo de proposta de trégua e resultado com quadro de pontuação e relatório de missão.
- Vista 3D: luas e órbitas das luas, asteroides, planetoide, anel do dono nos postos, naves com rota, crateras, estado visual das estruturas e casca atmosférica. A rotação do planeta segue o relógio da simulação.

**Testes.** 89 testes headless. Os novos ficam em `tests/unit/test_prototype_systems.gd` e `tests/unit/test_campaign.gd`. Cobrem:

- arrasto e prévia igual ao real
- posição hierárquica das luas
- dano localizado, splash e destruição de arma
- obra, cancelamento e destroços
- munição
- extrator, posto e rendimento; sonda abatida
- trégua e expiração de proposta
- vitória por controle e por pontos; objetivo único
- eventos P1
- arena reproduzível e válida em 30 seeds
- save v3 de arena com diplomacia
- IA determinística no Cinturão
- desbloqueio, bônus com teto e persistência da campanha

**Formato de save 3.** Inclui corpos menores, naves, diplomacia, modo, seed da arena, objetivos e estatísticas. Saves 2 são recusados com `ERR_MIGRATION_MISSING`.

## 9. Quarta iteração: estrela maior, órbitas afastadas e balanceamento

**Geometria.** As estrelas têm o dobro do raio (amarela 110 UW) e massa proporcional. As órbitas foram afastadas cerca de 35%: Terra Nova a 430 UW e Kharon a 760 UW, com o mesmo período de jogo. Os corpos menores, os cenários de tempestade e cinturão e o gerador procedural (`REFERENCE_RADIUS_UW` 430) acompanham. A região de combate cresceu para 1 850 UW, e as naves ficaram mais rápidas (sonda 350, extrator 270 UW por rodada) para manter o ETA.

**Simulador de balanceamento.** `tests/tools/balance.gd` joga partidas IA × IA em lote e grava uma linha JSON por partida (disparos, acertos, perdas, interceptações, dano, reparos, obras, motivo e rodada do fim). Os conjuntos são:

- `matrix`: 6 × 6 arquétipos no duelo clássico. Seeds ímpares invertem os planetas, o que separa a vantagem de jogar primeiro da vantagem de órbita e de planeta.
- `modes`: mapas e modos.

```
godot --headless --path . -s res://tests/tools/balance.gd -- saida.jsonl <shard> <shards> <seeds> matrix
```

**O que as simulações mostraram e o que mudou:**

| Achado | Causa | Mudança |
|---|---|---|
| Lado 0 venceu 144/144; quem atirava de fora acertava 5% | A IA estimava o voo após o horizonte da prévia em linha reta, e a curva da estrela grande desviava os tiros | A estimativa segue a gravidade pública da estrela (`estimate_with_star_gravity`). O Recruta mantém a linha reta: a dificuldade melhora a estimativa, não dá bônus (IA_E_FACOES §13). Precisão do lado externo: 5% → 91% |
| Duelo decidido por um tiro em cerca de 6 rodadas, com 100% de acerto dos dois lados | Mira sem erro e núcleo baixo | **Dispersão conhecida** por arma (SISTEMA_DE_COMBATE §93, ESPECIFICACOES §117): canhão ±1,0°, pesado ±1,5°, foguete ±2,2°, míssil ±1,8°, laser ±0,2°. O desvio é triangular, vem do fluxo de RNG `dispersion` (salvo no snapshot, reproduzível) e é registrado em `projectile.spawned`. O HUD mostra a faixa e um cone na seta de mira. Bélica tem dispersão −20%. Núcleo/escudo passaram a 200/60, com recarga de 15 |
| A IA nunca reparava nem construía | O peso do disparo (≈85) superava reparo e obra | Reparo vale `peso × (1,2 − núcleo)` e entra perto de 25% do núcleo. Nas 3 primeiras rodadas, sem pressão, a IA faz uma abertura econômica (obra ×3) |
| O planeta interno vencia 65%, depois Kharon 70% | Assimetrias de planeta: Kharon é maior e menos protegido, mas tinha mais economia | Kharon passou de +2/+2 para +1/+1 (mina/reator). Terra Nova ganhou +1 laboratório e +1 reator |
| Industrial 33%, Fortificada 65–70% | Modificadores | Industrial passou a +20% de Metal; Fortificada a +5% de absorção e +5% de reparo |

O encerramento imediato por núcleo foi mantido. CONTRATOS_OPERACIONAIS §4 (passos 11 e 4.3) manda avaliar a vitória no mesmo instante; só impactos no mesmo passo viram empate. Adiar a vitória para o fim da rodada foi testado e descartado, porque contraria o contrato.

**Última medição** (matriz, 72 partidas, metade invertida):

- Rodadas: média 25, mediana 19 (antes: 8).
- Fim: 75% por núcleo, 25% no limite com desempate.
- Precisão: 87–92%.
- Ações: 597 reparos e 296 obras.
- Quem joga primeiro venceu 69%; Terra Nova venceu 36%.
- Arquétipos: 25–71%, com Logística mais fraca e Fortificada e Bélica mais fortes.

Com 72 partidas o erro é de cerca de ±6 pontos, e a vantagem de jogar primeiro oscilou entre 52% e 69% em três rodadas seguidas. Por isso esses números orientam ajustes, mas não encerram o balanceamento. Cada lote de 144 partidas leva 20–60 min em 4 núcleos.

**Próximos ajustes sugeridos (não aplicados):**

- Compensar quem joga em segundo (por exemplo, +escudo inicial ou recarga extra na primeira rodada), se a vantagem de iniciativa se confirmar acima de 55%.
- Dar à Logística um efeito que importe no duelo, já que naves quase não decidem.
- Fazer a IA considerar a dispersão ao escolher o tiro (preferir soluções robustas).
- Medir com pessoas: a IA ainda acerta cerca de 90%, bem mais que um jogador médio.

## 10. Partida customizada: quantidade de inimigos e de planetas

![Escaramuça customizada](img/escaramuca_customizada.png)

**Configuração.** Na tela de escaramuça há dois campos novos: **Inimigos** (1 a 4) e **Planetas no sistema** (do número de participantes até 7). Com mais de um inimigo a partida é todos contra todos. Os planetas além dos participantes são **neutros**. Qualquer configuração diferente de 1 inimigo e 2 planetas gera o sistema pela seed: o mapa fixo fica desativado e a seed aparece. No menu de adversários, "Aleatório" sorteia um arquétipo para cada IA (reproduzível pela seed); um arquétipo escolhido vale para todas.

**Geração (`ArenaGenerator._roll_custom`).**

- As órbitas começam em 380–440 UW e se espaçam de 175 a 215 UW.
- Quem fica em cada órbita é sorteado (Fisher–Yates com o RNG da arena), e as fases dos participantes se espalham em volta da estrela.
- Luas: a mesma quantidade para todos os participantes.
- Cinturão entre duas órbitas vizinhas, com mais asteroides quando há mais participantes.
- Planetoide além da última órbita.
- A região de combate cresce com o sistema.
- A validação exige órbitas separadas, mesmos slots e mesmas luas para todos os participantes; os neutros ficam fora dessa regra.
- Com 2 participantes e 0 neutros, a geração continua a mesma do duelo, então as arenas e o balanceamento da seção 9 não mudam.
- O save não ganhou campos: as contagens são deduzidas do próprio estado, e a arena é reconstruída pela seed.

**Regras com N participantes.**

- **Ordem de turnos:** é a ordem estável da partida, e eliminados saem dela (CONTRATOS_OPERACIONAIS §4.3).
- **Núcleo destruído:** elimina o participante; a partida segue até restar um. Destruições no mesmo passo que eliminam todos dão empate.
- **Rendição:** elimina quem se rendeu; com um único ativo restante, ele vence.
- **Limite de rodadas:** compara as chaves de desempate do modo entre os ativos e vence quem ficar sozinho no topo.
- **Diplomacia:** a trégua é bilateral e só existe no duelo. Com mais participantes, a proposta é recusada (`ERR_REQUIREMENT_NOT_MET`) e a interface explica.
- **Planetas neutros:** sem dono, escudo, estruturas nem economia, e fora dos eventos dinâmicos. São obstáculos com gravidade: um impacto deixa a cratera, mas não causa dano.
- **IA:** ordena os inimigos ativos por distância × integridade do núcleo (mais perto e mais avariado primeiro) e avalia a mira contra os 2 primeiros e contra postos inimigos. Usa só dados públicos.

**Interface.**

- Painel de status compacto, uma linha por planeta (♥ núcleo, ◈ escudo).
- Placar com uma linha por participante e legenda das categorias.
- Na vista, os neutros aparecem em cinza ("neutro"), sem barras, e os eliminados são marcados.
- O alvo das naves inclui todos os planetas inimigos.

![Todos contra todos](img/partida_todos_contra_todos.png)

**Testes** (`tests/unit/test_multi_arena.gd`, 8):

- arenas válidas e reproduzíveis de 2 a 5 participantes, com 0 a 2 neutros
- neutros sem dono e inertes
- save e load com 3 participantes e 1 neutro
- eliminação no meio da partida e rendição final
- desempate entre três
- diplomacia bloqueada
- partida IA × IA com 4 participantes sem comandos rejeitados, atingindo mais de um planeta

Ferramenta visual: `tests/tools/screenshot_custom.gd`.

**Limites conhecidos.**

- O balanceamento de todos contra todos não foi medido; o simulador da seção 9 cobre só o duelo.
- A campanha continua 1×1.
- Com 5 participantes, cada IA decide em sequência (cerca de 200–400 ms cada no desktop); o tempo no navegador e no Android ainda não foi medido.

### 10.1 Modo combate livre

![Combate livre](img/combate_livre.png)

Novo modo `mode.free_combat` ("Combate livre"), escolhido no campo **Modo** da escaramuça e combinável com qualquer mapa e com a quantidade de inimigos e de planetas.

- **Progressão natural (desde §10.4):** o combate livre não instala mais o arsenal completo. Cada planeta começa só com a estrutura inicial do arquétipo, e as armas e munições novas vêm da pesquisa e da construção, como nos outros modos. O campo `full_arsenal` continua no esquema, desligado.
- **Disparos sem custo:** a regra está em `EconomyRules.fire_costs_with_ammo`. Recargas das armas (`cooldown_rounds`) e o limite de projéteis ativos continuam valendo, assim como a dispersão.
- **Sem limite de rodadas:** `max_rounds` 999, e a interface mostra só "Rodada N". Vence quem destruir os núcleos inimigos.
- **Sem objetivos secundários.** Economia, obras, reparos, pesquisa e eventos seguem normais.

Campos novos em `MatchModeDefinition`: `free_fire` e `full_arsenal`. Os testes (3) verificam as cinco armas e todas as munições, o disparo sem gasto e uma partida IA × IA com 3 participantes.

## 10.2 Câmera fixa, HUD de toque e órbitas maiores

![Partida com câmera fixa](img/camera_fixa.png)

- **Câmera fixa em ¾ (56°).** Não gira nem inclina mais: saíram os botões *Gira/Alto/Baixo/¾*, o giro com dois dedos e o botão direito do mouse. Ao abrir a partida, a câmera enquadra o sistema inteiro, descontando os painéis da HUD.
- **Mover e aproximar.** Um dedo arrastado em área vazia move a vista pelo sistema. A pinça (ou a roda do mouse) aproxima até 30% do enquadramento total e não afasta além dele. Quanto mais longe, menos a vista se desloca, para nunca sair do sistema. O botão **Ver sistema**, na barra superior, volta ao enquadramento total. Arrastar a partir do próprio planeta continua sendo a mira.
- **Sem caixas de texto no sistema.** Nomes de planetas e arquétipos, "neutro", nomes de corpos menores e postos, e ETA das naves saíram da vista 3D (continuam nas abas **Frota**, **Planeta** e **Placar**). Cada planeta tem agora um anel na cor do participante (você em verde, cada inimigo num tom próprio, as mesmas cores dos nomes no painel) e duas barras finas: núcleo e escudo. O seu planeta tem anel mais grosso e um triângulo acima. Os planetas neutros têm anel cinza, e os eliminados, anel cinza riscado. Só os números de dano e o aviso de interceptação aparecem por um instante.
- **HUD para o polegar.** O painel direito ficou mais largo (378 px). As abas medem 52 px de altura; DISPARAR, 78; armas, munições, construções, pesquisas e naves, 52 a 62. Os sliders de ângulo e potência têm trilho grosso, alça de 34 px e botões **−** e **+** de 50 px (segurar repete o passo de 1° ou 1%). A barra de rolagem do painel ficou larga.
- **Órbitas cerca de 40% mais afastadas da estrela,** com o mesmo período de jogo: Terra Nova a 600 UW e Kharon a 1 065 UW. Cinturão a ~835 UW, planetoide a 1 435, tempestade com Thalassa a 625 e Glacies a 1 100, região de 2 600 UW. O gerador procedural (`REFERENCE_RADIUS_UW` 600) passa a sortear a órbita interna em 530–680 e a externa a +355–565. A customizada começa em 530–615, com intervalos de 245–300. As naves ficaram mais rápidas (sonda 490, extrator 380 UW por rodada), e a IA estima tiros longos até 900 ticks. Numa amostra de 17 partidas IA × IA na matriz de arquétipos, a IA acertou 86% dos disparos (antes ~91%) e as partidas duraram em média 27 rodadas (13 por destruição do núcleo e 4 no limite de rodadas), o mesmo ritmo da iteração anterior.

## 10.3 Arsenal ampliado: 10 armas, 8 munições e ogivas

![Arsenal no combate livre](img/arsenal_ampliado.png)

Segue SISTEMA_DE_COMBATE §7 e CONCEITO_BASE §8. Cada arma troca uma vantagem por um limite (alcance, precisão, custo, área, recarga ou risco), em vez de simplesmente superar as básicas. Todas estão no catálogo de dados (`tools/gen_content.py`), são concedidas por uma estrutura e liberadas por pesquisa.

**Mecânicas novas (gerais, por dados):**
- **Tipos de dano** (§5.4): além de cinético, explosivo e energia, agora há **térmico** (70% à estrutura atingida), **eletromagnético** (drena o escudo em dobro, metade ao núcleo, 20% à estrutura) e **sísmico** (75% à estrutura, 35% às vizinhas, metade ao núcleo; sozinho não zera o núcleo).
- **Perfil de impacto por arma/munição:** parte que ignora o escudo, parte que vai à estrutura e estilhaços com alcance de 1 a 3 slots de cada lado.
- **Salva:** vários projéteis por disparo, em leque fixo, cada um com desvio próprio.
- **Espoleta de proximidade:** detona a uma distância da superfície de qualquer planeta que não o de origem, com dano reduzido até 60% na borda. A prévia e a resolução usam o mesmo simulador.
- **EMP** (§13): por 1 rodada o planeta atingido fica sem recarga de escudo e sem antiaéreo, e com dispersão +50%. O efeito renova, não acumula. É salvo no estado do planeta só quando ocorre (saves antigos não mudam).
- **Munição** pode mudar velocidade de saída, dispersão, tipo de dano, perfil de estrutura e estilhaços.
- **Torpedo gravitacional:** fator de gravidade até 2,5 (curva perto de corpos grandes).

| Arma | Estrutura (custo) | Pesquisa | Dano | Por tiro | Perfil |
|---|---|---|---|---|---|
| Canhão de fragmentação | Bateria de fragmentação (45 M, 5 E; Oficina) | Fragmentação I | 26 explosivo | 8 E, 7 M | Espoleta a 30 UW; 45% em 2 slots de cada lado |
| Morteiro orbital | Posto de morteiro (35 M) | Artilharia cinética I | 34 cinético | 6 E, 6 M | 25 s de voo, dispersão ±3°; aceita munições de canhão |
| Perfurador de núcleo | Bateria perfuradora (70 M, 15 E, 10 C; Oficina; 1/planeta) | Perfuração de núcleo I (nível IV) | 60 cinético | 14 E, 16 M | 30% ignora o escudo, 20% à estrutura; recarga de 2 rodadas |
| Enxame de micro mísseis | Casulo de enxame (50 M, 10 E, 4 C) | Micro mísseis I | 5 × 9 explosivo | 6 E, 10 M | Leque de ±5°, interceptáveis um a um (satura o antiaéreo) |
| Míssil perfurante | Silo perfurante (55 M, 10 E, 6 C; Radar) | Artilharia avançada I | 28 explosivo | 8 E, 10 M | Guiado com pouca manobra; 35% ignora o escudo, 80% à estrutura |
| Torpedo gravitacional | Baia de torpedos (65 M, 15 E, 12 C; 1/planeta) | Gravítica I (nível IV) | 70 explosivo | 14 E, 14 M | 2× gravidade, 30–120 UW/s, estilhaços 35%; recarga de 2 rodadas |
| Canhão de plasma | Projetor de plasma (50 M, 20 E, 10 C) | Contenção de plasma I | 38 térmico | 20 E | Meia gravidade, estilhaços 30%, interceptável; recarga de 1 rodada |
| Lança de partículas | Matriz de partículas (55 M, 20 E, 12 C) | Lança de partículas I | 30 energia | 26 E | Feixe reto; 25% ignora o escudo, 55% à estrutura; recarga de 1 rodada |
| Pulso EMP | Projetor EMP (45 M, 15 E, 8 C; 1/planeta) | EMP I | 14 eletromagnético | 18 E, 2 M | Efeito EMP de 1 rodada; recarga de 3 rodadas |
| Carga sísmica | Lançador sísmico (55 M, 10 E, 5 C; Oficina) | Sismologia aplicada I | 45 sísmico | 10 E, 12 M | Não letal sozinha; recarga de 1 rodada |

| Munição / ogiva | Armas | Efeito | Custo extra | Pesquisa |
|---|---|---|---|---|
| Alta velocidade | canhões e morteiro | +25% de velocidade, 85% do dano | +2 M | Metalurgia de precisão I |
| Calibrada | canhões e morteiro | −60% de dispersão | +2 M | Rastreamento I |
| Fragmentação | canhões e morteiro | 85% do dano, 40% às vizinhas | +3 M | Fragmentação I |
| Incendiária | canhões e morteiro | dano térmico | +2 M, +1 C | Contenção de plasma I |
| Ogiva padrão / perfurante / de fragmentação / térmica | foguete, míssil guiado, enxame | perfurante: 90% do dano, 30% ignora o escudo; fragmentação: 85%, 45% às vizinhas; térmica: dano térmico | 0 / +3 M / +3 M / +2 M +1 C | — / Metalurgia I / Fragmentação I / Contenção de plasma I |

**IA.** Ordena as armas pelo dano da salva inteira e escolhe a munição pelo perfil: a que mais ignora o escudo contra escudo alto e a de estilhaços contra planeta sem escudo e cheio de estruturas. Cada arquétipo ganhou uma arma nova no fim das suas listas de construção e pesquisa: Industrial e Logística, o morteiro; Energética, o plasma; Bélica, o enxame; Fortificada, a fragmentação; Científica, o EMP. Numa amostra de 23 partidas IA × IA no duelo clássico, o acerto (85%), a duração e as vitórias por núcleo ficaram iguais às da iteração anterior, sem nenhum comando rejeitado. Nesse formato a IA ainda não chega às armas novas antes da rodada 40 (como já acontecia com míssil e laser): só canhão cinético e foguete aparecem. No combate livre, onde todas estão instaladas, ela as usa. Fazer a IA investir em pesquisa mais cedo fica como próximo ajuste de balanceamento.

**Combate livre.** Instala as 15 armas comuns e ganha um slot extra por arma, para não tomar os slots livres. Na aba Ações, DISPARAR, Reparar e Passar ficaram no topo, seguidos da munição (grade de 3 colunas) e do arsenal.

Testes novos (`tests/unit/test_new_arsenal.gd`, 9): catálogo e pesquisas, salva de 5, espoleta antes do contato (prévia), estilhaços em 2 slots, EMP (escudo, antiaéreo, dispersão e save), eletromagnético e sísmico, perfurador e munições, arsenal do combate livre e partida IA × IA usando várias armas.

## 10.4 Progressão natural, câmera lenta e sistemas que faltavam

![Câmera lenta no turno de ataque](img/camera_lenta.png)

**Turno de ataque em câmera lenta, sem congelar.** A animação do turno roda a 0,35× por padrão, com os projéteis também em câmera lenta. O botão **Velocidade** alterna entre lenta e normal, e **Pular animação** continua disponível. O travamento vinha da decisão da IA: centenas de simulações de trajetória feitas de uma vez na thread única da versão web. Agora a decisão é calculada aos poucos (`AIPlanner`):

- A busca de mira (`SimpleAI.ShotSearch`) é retomável e avança por fatias de 6 a 12 ms por quadro.
- O planejamento já começa durante a animação do turno anterior, porque o estado final do turno é conhecido assim que o comando é resolvido.
- O resultado é idêntico ao da decisão síncrona: as mesmas buscas, só guardadas num cache por turno/tick. Um teste compara os dois caminhos em duas seeds.
- Enquanto a IA termina, a tela mostra "IA planejando o disparo…" sem parar de desenhar.

**Progressão natural.** O combate livre deixou de instalar as 15 armas. A IA agora sobe a escada de armas:

- Toda arma já liberada pela pesquisa entra na lista de construção, da mais forte para a mais fraca.
- Uma arma nova e melhor que as instaladas ganha prioridade depois da abertura, até 3 estruturas de arma.
- Tecnologias que liberam armas valem 30% a mais depois da abertura.
- Em duelo há dano quase toda rodada, então a IA decide pesquisar pela saúde do núcleo (≥ 45%), não pela ausência de dano. O laboratório entra cedo quando ela já está armada.
- Uma arma de classe que ela ainda não tem (energia, míssil…) também conta como arma nova. Com uma arma liberada à espera de recursos, a IA não abre outro projeto, para poupar cristal.

Na amostra de 36 duelos clássicos (6×6 arquétipos), as pesquisas iniciadas subiram de 2 para 120. As armas usadas passaram de canhão e foguete para canhão (527 disparos), foguete (518) e morteiro orbital (55). O energético, que dependia da pesquisa, foi de 1 para 4 vitórias em 12. Os duelos duram cerca de 21 rodadas, e as armas de tier 2 mais caras em cristal (laser, plasma) ainda aparecem pouco nesse tempo. Partidas maiores e o combate livre dão mais espaço para elas.

![Anomalia, cometa, mina orbital e proposta de comércio](img/anomalia_cometa_troca.png)

**Sistemas dos documentos adicionados nesta iteração:**

| Documento | O que entrou |
|---|---|
| SISTEMA_DE_COMBATE P2 | **Plataforma de defesa orbital**: interceptor de 170 UW e 2 cargas; o antiaéreo de maior alcance é o que vale. **Satélite de reconhecimento**: +45 ticks de prévia e informação contínua do inimigo. Contramedidas: **blindagem reativa** (−20% cinético, explosivo e sísmico), **campo de dispersão** (−30% energia, térmico e eletromagnético; soma limitada a 50%), **lançador de iscas** (desvia 1 míssil ou foguete por rodada antes do impacto) e **reparador automático** (+8 de integridade por rodada à estrutura mais avariada) |
| NAVES_FROTAS P1 | **Corveta**: ataque cinético de 22 ao chegar, com escudo primeiro e possibilidade de ser abatida pelo antiaéreo. **Cargueiro**: traz 3 rodadas de rendimento de um posto próprio. **Mina orbital**: fica num corpo menor e destrói a próxima nave inimiga que chegar. Tecnologias novas: Casco de corveta I e Minas orbitais I |
| ECONOMIA P2 | **Pesquisa pausável** (ação livre): pausada não gasta Dados. Ao começar outra, o progresso fica guardado e volta sem novo custo de início |
| EVENTOS P2 | **Anomalia gravitacional** (ponto de massa parado por 3 rodadas) e **cometa** (massa que cruza o sistema em 2 rodadas). Os dois entram no simulador único, então a prévia, a IA e a resolução veem o mesmo desvio. São anunciados com posição e reconstruídos ao carregar o save |
| DIPLOMACIA P1 | **Comércio**: quatro ofertas prontas na aba Placar, como ação livre. O destinatário aceita ou recusa, e os dois lados precisam ter os recursos no momento da resposta. A IA aceita trocas que valem pelo menos 10% a mais pelo valor relativo (Cristal 3, Dados 2, Metal e Energia 1) e oferece Metal excedente por Cristal. Funciona também com vários participantes, e a oferta vai para o inimigo mais próximo |
| CONDIÇÕES DE VITÓRIA P3/P4 | **Sobrevivência**: as IAs formam uma coalizão, não se atacam e só você é alvo; vence quem resistir 18 rodadas ou destruir a coalizão. **Domínio econômico**: vence quem chegar primeiro a 45 pontos de Economia; núcleo destruído ainda decide antes |
| CAMPANHA P2 | **Ramificação com escolha e finais alternativos**: depois da Lua sentinela, a rota militar (O planetoide errante) ou a comercial (Rota do cristal, em domínio econômico). Vencer uma fecha a outra, e cada uma tem um epílogo próprio. O grafo é validado: pré-requisitos dentro da campanha, sem ciclos, toda missão alcançável e grupos de escolha com pelo menos duas opções |
| Plataforma | **Multijogador local (hotseat)**: 2 jogadores humanos no mesmo aparelho, com tela de passagem entre os turnos |

![Pesquisa pausada](img/pesquisa_pausada.png) ![Campanha com escolha](img/campanha_escolha.png)

Os saves antigos continuam válidos, porque os campos novos (pausa, prateleira de pesquisa, iscas, mina, massa de evento, termos de comércio, coalizão) têm valor padrão ao carregar. Testes novos: `tests/unit/test_doc_systems.gd` (14), mais planejamento incremental, escada de armas e ramificação da campanha.

## 10.5 Fragatas, interceptadores, alianças e armas gravitacionais avançadas

![Fragata em cerco, interceptador em patrulha, lente gravitacional e poço de singularidade](img/cerco_patrulha_lente_poco.png)

**Naves que ficam em posição.** Fragata e interceptador não somem ao chegar: ficam presos ao planeta-alvo e aparecem na vista como setas girando em volta dele. Os dois saem da Doca orbital.

| Nave | Papel | Números | Contrajogo |
|---|---|---|---|
| **Fragata** (Casco de fragata I, depois da corveta) | Cerco: ataca o planeta inimigo ao chegar e no fechamento das 2 rodadas seguintes, 18 de dano por ataque (escudo primeiro) | 80 Metal, 25 Energia, 6 Cristal · casco 4 · 1 ativa | Cada carga de antiaéreo tira 1 do casco, e cada interceptador tira 2 (e se perde na troca). As cargas gastas em mísseis durante o turno não sobram para a fragata |
| **Interceptador** (Ala de interceptadores I, depois de Interceptação I) | Patrulha o próprio planeta ou o de um aliado por 4 rodadas: +1 carga de interceptação (alcance de 110 UW mesmo sem antiaéreo) e combate as naves hostis que chegam | 30 Metal, 10 Energia, 1 Cristal · até 3 ativos | Uma corveta ou sonda morre no primeiro choque; a fragata aguenta dois |

**Alianças** (DIPLOMACIA P2, só com 3 ou mais participantes e fora da sobrevivência):

- Na aba Placar, escolha o participante e toque em **Propor aliança**. Proposta e resposta não gastam o turno, e o destinatário responde na própria vez.
- Aliados não entram em `enemies_of`: a IA não os mira, não lança corveta ou fragata contra eles e o antiaéreo de um não abate os mísseis do outro. O interceptador pode patrulhar o planeta aliado.
- **Vitória conjunta**: se só restarem aliados, todos vencem. O resultado mostra "Vitória da aliança", o de maior pontuação fica como vencedor nominal e os outros como covencedores (o save guarda os dois).
- A aliança que deixaria todos os vivos aliados entre si é recusada: a vitória vem de vencer os outros, não de assinar um papel.
- **Romper** é imediato e bloqueia nova aliança por 3 rodadas.
- A IA aceita aliança de quem não lidera o placar e, a partir da rodada 4, propõe a mais forte contra o líder.

![Alianças no Placar](img/aliancas.png) ![Proposta de aliança](img/proposta_alianca.png)

**Armas gravitacionais avançadas** (todas depois de Gravítica I; a classe nova "gravitacional" conta para a IA diversificar o arsenal):

| Arma | Tecnologia | Efeito |
|---|---|---|
| **Projetor de singularidade** | Singularidades I | Onde o projétil termina (impacto ou fim do voo, ~10 s) abre um **poço gravitacional** de 45 000 UM que curva os tiros das 2 rodadas seguintes. O poço só entra no simulador na rodada seguinte, então a prévia da rodada atual continua exata. 16 de dano, recarga de 2 rodadas |
| **Canhão repulsor** | Repulsão gravitacional I | Gravidade sentida −1: a estrela e os planetas empurram o projétil em vez de puxar. Serve para contornar a estrela. 34 de dano e munições cinéticas |
| **Lente gravitacional** (defesa) | Lente gravitacional I | Massa negativa (−36 000 UM) presa ao planeta, que acompanha a órbita e empurra para longe os projéteis que passam perto. Lasers e lança de partículas não sentem gravidade e ignoram a lente |

As massas novas (poços e lentes) passam pelo mesmo simulador das anomalias, então prévia, IA e resolução enxergam o mesmo desvio, e um save carregado reconstrói tudo. Testes novos: `tests/unit/test_fleet_alliance_gravity.gd` (9).

## 10.6 Balanceamento por simulação (IA × IA, 2 a 4 participantes)

Duas ferramentas headless, ambas com resultado determinístico por semente:

- `tests/tools/balance.gd`: duelos clássicos arquétipo × arquétipo (matriz 6×6, 36 partidas).
- `tests/tools/balance_multi.gd`: FFA de 3 e 4 participantes (arena procedural, 40 rodadas), sobrevivência (3, 18 rodadas) e combate livre (duelo, limite técnico de 60 rodadas). Grava por participante disparos, acertos, dano, armas, naves, estruturas, tecnologias e eliminação, e por partida alianças, rupturas e motivo do fim. O resumo sai com `python3 tools/analyze_balance_multi.py saida*.jsonl`.

Uso: `godot --headless --path . -s res://tests/tools/balance_multi.gd -- saida.jsonl <shard> <shards> <sementes> [ffa|survival|free|all]`. Com 4 processos em paralelo, 24 partidas levam cerca de 25 min.

**O que as simulações mostraram e o que foi corrigido**

| Problema encontrado | Causa | Correção |
|---|---|---|
| Rodadas congeladas no FFA de 4 (161 turnos em 16 rodadas) | Eliminado o último da ordem de turno, a vez voltava ao primeiro sem fechar a rodada | `_end_turn` pula os eliminados e fecha a rodada ao passar do fim (teste de regressão) |
| Pesquisa parada: 1 a 2 tecnologias por partida | Com uma arma pronta, "disparar" sempre valia mais que "iniciar pesquisa"; os Dados batiam no teto de 200 sem uso | Laboratório parado com 16+ Dados acumulados passa a valer mais que um disparo comum; segundo laboratório entre as rodadas 8 e 22 se o núcleo estiver saudável |
| Pesquisa sem fim por falta de Cristal (laser e plasma travados) | A IA não tinha renda de Cristal | Mina e depois refinaria ganham prioridade sem renda de Cristal; troca de Energia excedente por Cristal; pesquisa sem custo de Cristal não espera a arma pendente |
| Pesquisa que não vira poder | Os 6 slots enchiam (laboratório ×2, mina, refinaria e duas armas básicas) | **Renovação**: com slots cheios, a IA recicla a arma mais fraca, o laboratório extra (depois da rodada 20) ou um reator sobrando, mas só se a substituta passar no validador e estiver paga. Sem essa checagem havia um laço de reciclar e reconstruir (teste de regressão) |
| 0 fragatas, corvetas e interceptadores | Cascos fora da ordem de pesquisa dos arquétipos; sem doca; lançamento valia menos que um disparo | Industrial e logístico pesquisam corveta e fragata, o energético segue para Gravítica e Singularidades, o fortificado para os interceptadores; a doca é priorizada com o casco pesquisado; fragata, corveta e interceptador competem com o disparo |
| Arma nova pior que a velha | A comparação usava o dano bruto: o morteiro (34 de dano, 3° de dispersão) substituía o canhão (25, 1°) | Comparação por **dano esperado** = salva ÷ (0,75 + 0,25 × dispersão) |
| Fortificado com 92% de vitórias no duelo | O antiaéreo inicial derrubava quase todo foguete; a IA seguia disparando foguetes | Contra alvo com antiaéreo ou patrulha, foguetes e mísseis valem 60%: a IA prefere balístico ou laser |
| Energético com 8% de vitórias | Sem Metal para disparar e sem Cristal para o laser (8; sobravam 6 depois da pesquisa) | **Conjunto de laser pulsado: 8 → 5 de Cristal**. O laser não gasta Metal por disparo, que é a identidade do arquétipo |
| Vitória por aliança em 8 de 8 FFAs de 3 | Toda proposta era aceita, e ninguém rompia | A IA só propõe aliança se o líder tiver 20% + 15 pontos de vantagem, e rompe quando o aliado passa a liderar por 35% + 30 |
| Árvore funda demais para ~30 rodadas | — | Teto de Dados por rodada por tier: 6, 8, 10 e 12 |
| Sobrevivência fácil demais depois das mudanças (humano sobreviveu 6 de 6) | A coalizão também passou a investir em pesquisa e renovação | Na sobrevivência, a coalizão não renova slots, não faz o segundo laboratório e não prioriza pesquisa sobre o disparo |

**Antes e depois** (mesmas sementes):

| Métrica | Antes | Depois |
|---|---|---|
| FFA 3p: fim por aliança | 8/8 | 4/6 a 6/6 conforme o lote (com 3 participantes, dois contra um é o desfecho natural; o terceiro só escapa quando a aliança se rompe) |
| Tecnologias por participante e partida (FFA) | 1,6–2,2 | 4–7 |
| Fragatas lançadas (FFA 3p, 6 partidas) | 0 | 14, com 34 ataques de cerco |
| Armas além de canhão e foguete | quase nenhuma | morteiro, enxame, plasma, PEM e torpedo gravitacional |
| FFA 4p sem fim | 2/8 | 0 |
| Duelo clássico: faixa de vitórias por arquétipo | 33–75% | 33–67% (fortificado e beligerante a 50%, energético a 33%, industrial a 67%) |
| Duelo clássico: interceptações | 82 | 14 |
| Duelo clássico: duração média | 21 rodadas | 33 (a progressão traz escudo, reparo e armas melhores; 13 de 36 vão ao desempate no limite de 40) |
| Sobrevivência: humano sobrevive | 3/8 | 3/6 |

Testes novos: `tests/unit/test_ai_balance.gd` (renovação válida, sem laço, laboratório ocioso) e o fechamento de rodada em `test_fleet_alliance_gravity.gd`.

**O que continua desequilibrado ou sem uso** (próximas rodadas de ajuste):

- Interceptadores quase não aparecem: a IA só os lança contra naves hostis e o caminho Rastreamento → Interceptação → Ala é longo.
- Poço de singularidade, canhão repulsor e lente gravitacional raramente chegam a ser construídos em partidas de 30 a 40 rodadas (são o topo da árvore). Torpedo gravitacional aparece.
- No combate livre, sem limite de rodadas, 2 a 3 de 6 duelos passam de 60 rodadas com os dois núcleos de pé. O enxame de micromísseis (muitos projéteis, interceptável) é escolhido como "melhor" arma e rende pouco contra antiaéreo.
- FFA: a vitória por aliança ainda domina. Uma regra de jogo, como um limite de rodadas de aliança ou vitória conjunta só com pontuação próxima, resolveria melhor que mais ajuste na IA.
- Duelo clássico: o segundo a jogar venceu 23 de 36 neste lote (no anterior, 16 de 36). Pode ser ruído de amostra; vale repetir com mais sementes.
- As simulações medem IA contra IA. Os números de dificuldade para pessoas ainda precisam de testes com jogadores.

## 10.7 Relógio de 20 minutos e fúria solar (mata-mata)

![Relógio no topo](img/relogio.png) ![Fúria solar](img/furia_solar.png)

Toda partida tem um **relógio de 20 minutos de jogo**. Ele conta o tempo real com a partida aberta: mira, animação em câmera lenta e turno da IA. No topo aparece "Tempo mm:ss", em laranja nos 2 minutos finais. O relógio fica no save e continua de onde parou ao carregar.

Quando o relógio zera, no fim do turno em curso, a estrela entra em **fúria solar** pelo resto da partida:

| Efeito | Valor |
|---|---|
| Escudos | zerados e sem recarga |
| Antiaéreo, plataformas, patrulhas e iscas | sem cargas |
| Reparo de núcleo | bloqueado (`ERR_SOLAR_FURY`) |
| Alianças, trégua e propostas | desfeitas; novas são recusadas |
| Energia | +60 por rodada para cada planeta |
| Custo do disparo | sem Metal (só Energia) |
| Dano dos projéteis | ×1,5 na primeira rodada, +0,5 por rodada, até ×4 |

A vista 3D mostra a estrela pulsando em vermelho-alaranjado, com anéis de plasma que se expandem até as órbitas. O registro e um aviso explicam as regras.

**Determinismo.** O relógio só decide *quando* a fúria começa, sempre num fim de turno; a rodada de início fica gravada em `solar_fury_round`, e o resto é regra pura. `clock_limit_ms` vem das opções da partida (0 desliga, usado em testes).

**IA na fúria.** Não pesquisa, não renova slots e só constrói armas (escudo e reparo não pagam mais). Prioriza o inimigo mais avariado para fechar o mata-mata.

**Simulação.** Os simuladores avançam 25 s de relógio por turno, uma estimativa de mira mais animação. A fúria chega por volta da rodada 24 no duelo, 16 com 3 participantes e 12 com 4.

| Conjunto | Sem relógio (§10.6) | Com relógio e fúria |
|---|---|---|
| Combate livre (duelo) | 2–3 de 6 passavam de 60 rodadas | todos terminam por núcleo destruído, cerca de 4 rodadas depois da fúria |
| FFA 3 participantes | 4–6 de 6 por vitória de aliança | 4 de 5 por núcleo destruído (a fúria desfaz as alianças); fim ~10 rodadas depois |
| FFA 4 participantes | 1–3 de 6 no desempate do limite | 3 de 3 por núcleo destruído; fim ~15 rodadas depois |
| Duelo clássico (matriz 6×6, 36 partidas) | 23 de 36 por núcleo destruído, 13 no desempate; arquétipos de 33 a 67% | **36 de 36 por núcleo destruído** (30 chegaram à fúria e acabaram ~3,5 rodadas depois); arquétipos de 33 a 58%; lado 0/1: 20/16 |
| Sobrevivência (18 rodadas) | humano sobrevive 3 de 6 | 2 de 6: quando o relógio estoura antes da rodada 18, a fúria também tira as defesas do humano |

Testes: `tests/unit/test_solar_fury.gd` (6): relógio padrão e início no fim do turno, defesas, reparo e Energia, alianças, save, relógio desligado e escalada do dano.

**Ajuste junto:** na escolha do arsenal, foguetes e mísseis contra quem tem antiaéreo valem 60% do dano esperado, para o enxame de micromísseis não parecer a melhor arma.

**Em aberto:** com 3 ou 4 participantes, a rodada é longa (75 a 100 s), então o mata-mata ainda leva 10 a 15 rodadas (cerca de 12 a 25 min a mais). Se ficar longo demais com pessoas, dá para escalar o dano mais rápido ou contar o relógio por participante.

**Sobrevivência sem relógio:** no modo sobrevivência o relógio fica desligado (`clock_limit_ms = 0`), então não há fúria solar. O desafio do modo é resistir à coalizão até a última rodada, e um mata-mata forçado anularia isso. Teste: `test_survival_mode_has_no_clock_or_fury`.

## 10.8 Repaginada visual: planetas em voxel, céu vivo e telas novas

![Planeta ferido em voxels](img/visual_planeta_voxel.png)

**Planetas em voxel destrutíveis** (`scripts/presentation/match/voxel_planet.gd`, `shaders/voxel_planet.gdshader`):

- Cada planeta é um campo de densidade numa grade de 33³ pontos (16 por raio; antes eram 12), com relevo leve, em quatro camadas:
  - crosta (raio > 0,78);
  - manto (0,42–0,78);
  - núcleo externo (0,2–0,42);
  - núcleo interno.
- A superfície sai por **Marching Cubes**: malha suave e indexada, com normais por vértice e sem o aspecto de blocos.
  - A tabela de 256 casos é gerada por algoritmo em `tools/gen_marching_cubes.py`: contornos por face, com a ambiguidade resolvida separando os cantos internos.
  - O script verifica em grades aleatórias que a malha fecha sem buracos e mantém a orientação.
  - Uma reconstrução leva cerca de 30 ms no desktop.
- A camada de cada ponto sai da profundidade do fragmento, com transição suave entre crosta, manto e núcleo.
- As crateras do estado (`planet.craters`) escavam esferas na superfície com borda suave (mínimo entre densidade e distância). Quanto mais ferido o núcleo (`core / core_max`), mais fundas elas ficam.
- Abaixo de 40% do núcleo, uma fenda parte da última cratera e expõe o manto e o núcleo incandescentes.
- Na destruição, o planeta se estilhaça: sobram fragmentos irregulares de crosta e manto.
- Os pontos removidos viram destroços (MultiMesh de cubos) que voam para fora e somem em 7 s.
- Tudo deriva do estado. O domínio segue determinístico e a vista refaz a malha só quando o estado muda.

Texturas procedurais por camada (ruído 3D em `shaders/noise.gdshaderinc`, sem imagens). A iluminação é estilizada, não realista: base alta para as texturas ficarem sempre legíveis, o lado voltado para a estrela só um pouco mais claro e um contorno que realça o volume.

- **Crosta:** continentes por fbm, oceano abaixo do nível de água, picos, calotas polares e estratos nas paredes das crateras. A paleta vem da composição do planeta: rochoso, vulcânico (com rachaduras de lava), metálico, gelado, oceânico ou carbonáceo.
- **Manto:** rocha escura com veios de magma que pulsam.
- **Núcleo:** ferro fundido em convecção no núcleo externo e sólido incandescente no interno. O brilho cresce com o dano.
- **Escudo e atmosfera:** viraram cascas Fresnel, só com a borda luminosa, e não cobrem mais o planeta.

**Aparência procedural** (`VoxelPlanet.palette`): só a textura muda, nada da simulação nem da ficha do planeta.

![Galeria: cada linha é um planeta do catálogo e cada coluna uma seed](img/visual_galeria_planetas.png)

- A seed visual combina a entidade do planeta e a seed da partida. Cada partida tem planetas com outra cara, e o mesmo save mostra sempre o mesmo visual.
- A composição define a família visual. Rochoso, vulcânico, metálico, gelado, oceânico e carbonáceo têm de 3 a 5 biomas cada (terra baixa, terra alta, picos e água).
- Dentro da família, a seed sorteia:
  - bioma, matiz e saturação;
  - uma terceira cor de terreno puxada para a cor de destaque do catálogo, para Terra Nova continuar reconhecível;
  - escala dos continentes, escala do detalhe e distorção do ruído (litorais recortados e redemoinhos);
  - nível do mar dentro da faixa da cobertura de água da ficha;
  - calotas de gelo, respeitando temperatura e composição;
  - faixas por latitude, mais comuns em gelados e carbonáceos;
  - crateras antigas decorativas, fortes em planetas sem atmosfera;
  - nuvens que derivam, proporcionais à pressão atmosférica;
  - as cores do manto, do magma e do núcleo.
- O mesmo sorteio varia o relevo da malha, que também é só visual.
- A galeria sai de `tests/tools/screenshot_planets.gd`.
- Teste: `test_procedural_look_is_deterministic_and_varies_by_seed` verifica que a mesma seed dá a mesma aparência, que 12 seeds dão pelo menos 10 visuais distintos e que a composição se mantém (planeta oceânico continua com água, metálico continua metálico).

![Estrela e céu](img/visual_estrela.png)

**Céu e estrelas:**

- **Céu** (`shaders/space_sky.gdshader`): procedural, com três camadas de estrelas em cores de temperatura (azul a vermelho) que cintilam, faixa galáctica com poeira escura e nebulosas em duas cores. Paleta, orientação da faixa e intensidade variam por arena (seed), só na decoração.
- **Estrela** (`shaders/star_surface.gdshader`, `shaders/star_corona.gdshader`):
  - fotosfera com grânulos de alto contraste, supergrânulos, manchas solares com penumbra, fáculas e escurecimento de borda. A cor fica saturada e perto do limite do brilho, para não estourar em branco chapado;
  - coroa em billboard com halo, raios que giram e filamentos;
  - na fúria solar, a superfície ferve mais rápido, fica avermelhada e os raios se intensificam.
- **Novos tipos de estrela:**

| Estrela | Classe | Massa (UM) | Raio (UW) | Cor |
|---|---|---|---|---|
| Anã laranja Aurantia | K | 4,7 M | 100 | laranja |
| Gigante azul Caerula | B | 7,8 M | 135 | azul |

  Agora são 5 estrelas, sorteadas pela arena procedural. O catálogo passou de 163 para 165 definições. A massa muda a velocidade das órbitas: a gigante azul gira o sistema mais rápido.

![Tela de preparação](img/visual_setup.png)

**Telas e botões** (`scripts/presentation/common/ui_theme.gd`):

- **Botões em volume:** cantos de 14 px e borda inferior escura como sombra. Ao pressionar, o volume afunda.
- **Variações de botão:**

| Variação | Uso |
|---|---|
| `PrimaryButton` (azul) | ação principal: DISPARAR, Iniciar, Nova partida |
| `DangerButton` (vermelho) | Render-se, romper trégua ou aliança, reiniciar campanha |
| `GhostButton` | Voltar, Ver sistema, Salvar e sair |
| `TabButton` | abas do painel, com a aba ativa preenchida |

- **Painéis e textos:** painéis em vidro escuro com sombra suave; títulos com brilho; legendas em tom apagado; seções do painel em caixa alta com filete.
- **Fundo dos menus:** campo estelar em parallax com nebulosas que derivam (`shaders/menu_backdrop.gdshader`). Aparece no menu, na campanha, na preparação e na troca de jogador.
- **Menu principal:** cartão central com Campanha em destaque.
- **Preparação da partida:** três colunas (arquétipos, ficha, configuração). O SpinBox de inimigos e planetas virou um seletor [−] valor [+] do tamanho do polegar, e os campos da partida ficam alinhados num formulário.
- **Campanha:** a próxima missão disponível aparece em destaque.

**HUD da partida reorganizado** (`scripts/presentation/match/hud.gd`):

![HUD: mira à esquerda, painel com rodapé fixo à direita](img/hud_aba_acoes.png)

- **DISPARAR sempre à mão:** o botão saiu da aba Ações e virou um rodapé fixo do painel direito, junto com Reparar e Passar turno. Fica visível em todas as abas, perto do polegar direito. A mira fica embaixo à esquerda, no polegar esquerdo.
- **Mira:** o painel tem largura fixa de 640 px e só mostra ângulo, potência e prévia. O registro e a descrição do modo saíram dele.
- **Registro:** virou um painel discreto e translúcido no canto superior esquerdo. Não bloqueia o toque na vista e sempre mostra as últimas linhas.
- **Durante o ataque:** a mira some e "Pular animação" e "Velocidade" ocupam o mesmo lugar. "Está mirando…" aparece centralizado na área livre da vista.
- **Listas:** construir, pesquisar, lançar naves, comércio e arsenal usam um novo estilo `ListButton`. É um cartão alinhado à esquerda, com o nome na primeira linha e custo, efeito ou motivo do bloqueio na segunda. Tem uma faixa de destaque, e a arma selecionada fica com a borda acesa.
- **Status dos participantes:** os nomes por extenso ("Núcleo 160 · Escudo 60") substituem as abreviações N e E. No duelo, aparece em duas linhas com o arquétipo.
- **Abas:** ficaram mais baixas (44 px), para sobrar espaço à lista.
- **Proposta diplomática:** janela com título e borda acesa, centralizada na área livre e abaixo do registro.
- **Resultado:** janela modal com o fundo escurecido, e os botões "Menu principal" e "Nova partida" (ou "Voltar à campanha") lado a lado.

![Aba Construir](img/hud_aba_construir.png)

As capturas de cada aba e de cada janela saem de `tests/tools/screenshot_hud.gd`.

Testes: `tests/unit/test_voxel_planet.gd` (3) cobre escavação por Marching Cubes e camadas expostas, feridas mais fundas com o núcleo baixo, estilhaço e determinismo.

**Em aberto:**

- Medir em Android real o custo de refazer a malha por Marching Cubes (cerca de 30 ms no desktop); hoje ela só é refeita quando uma cratera nova surge.
- Medir o custo do céu animado em aparelhos fracos. Se pesar, dá para congelar a cintilação.

### Câmera de cima e planetas maiores

Os planetas ficavam minúsculos porque a câmera enquadrava o sistema inteiro. Agora:

- **Vista de cima (90°)**, no lugar do ¾. O plano orbital aparece sem distorção e a mira fica mais fácil de ler.
- **Planetas desenhados 3,6× maiores** (`PLANET_VIS_SCALE`) e corpos menores 2,4× (`MINOR_VIS_SCALE`). A física e a colisão não mudam.
  - Para o visual bater com a simulação, `_vis()` empurra para fora, com queda suave, os pontos desenhados perto de cada corpo: projéteis, rastros, prévia e clarões de impacto. Um acerto termina na superfície desenhada e um quase-acerto raspa o planeta.
  - As luas são desenhadas em órbitas aumentadas pelo mesmo tanto que o planeta cresceu (`draw_pos()`), para não ficarem dentro dele.
- **Órbitas afastadas e estrela grande no desenho** (`ORBIT_VIS_SPREAD` = 1,75 e `STAR_VIS_SCALE` = 3,2):
  - As distâncias até a estrela são desenhadas 1,75× maiores e a estrela 3,2× o raio físico. A simulação não muda: alcance das armas, tempos de voo, IA e balanceamento continuam iguais.
  - `_store_bodies()` guarda a posição da simulação (`_body_dom`) e a desenhada (`_body_pos`). As luas acompanham o planeta hospedeiro sem esticar a própria órbita.
  - `_vis()` aplica o afastamento a projéteis, rastros, prévia, naves e efeitos. Perto de cada corpo o ponto passa a acompanhar o corpo sem afastamento (de 1,5 a 3,5 raios desenhados, com transição suave), então lançamento, mira e impactos não se deformam. Perto da estrela, o ponto é empurrado para fora do disco desenhado: uma colisão com a estrela termina na borda dela.

  ![Órbitas afastadas e estrela maior](img/orbitas_afastadas.png)
- **Enquadramento inicial nos planetas**: a câmera mira a caixa que contém a estrela e os planetas nas posições atuais, não as órbitas inteiras nem os cinturões. **Ver sistema** volta a esse enquadramento; tocado de novo, mostra o sistema inteiro, que também é o limite da pinça para afastar.

### Estilo cartoon com cores vivas

As texturas trocaram o aspecto realista por um visual de desenho animado:

- **Planetas** (`voxel_planet.gdshader`):
  - **Regiões chapadas.** Biomas, relevo, faixas, gelo e lava usam bordas nítidas em vez de gradientes. Há um traço escuro entre os níveis de relevo e manchas de dois tons dentro de cada região.
  - **Água em dois tons.** Raso e fundo têm tons diferentes, com ondinhas claras e faixa de espuma branca na costa.
  - **Nuvens recortadas.** São brancas, com uma sombra deslocada na superfície.
  - **Luz em bandas (toon).** São três tons chapados e um brilho recortado do lado da estrela.
  - **Acabamento.** As cores ganham saturação extra, e a silhueta tem contorno escuro.
- **Paletas** (`VoxelPlanet.palette`): todas foram trocadas por cores saturadas e claras. Os vulcânicos ganham roxos e vermelhos com mares de lava, e os carbonáceos, violetas, turquesas e rosados. O manto também ficou mais vivo.
- **Estrela** (`star_surface.gdshader`): disco em tons chapados da cor da estrela, com redemoinhos claros, manchas e anel de borda mais escuro, sem granulação fina. A cor dela não estoura para branco.
- **Luas e asteroides**: novo shader `minor_toon.gdshader`, com dois tons, crateras recortadas, luz em bandas e contorno.
- **Atmosfera e fundo**: a atmosfera tem halo de borda nítida. O céu ficou azul-marinho em vez de preto, com nebulosas mais saturadas.

### Projéteis 3D, explosões com volume e antisserrilhado

- **Projéteis 3D por família de arma** (`_make_projectile`): o modelo aponta na direção do voo e usa luz em bandas (`projectile_toon.gdshader`), sem contorno.
  - **Projéteis de canhão** (cinético, pesado, fragmentação, morteiro): corpo, ogiva e cinta. O de fragmentação tem anel incandescente, e o de morteiro é mais curto e largo.
  - **Mísseis e foguetes:** corpo metálico, ogiva e cinta na cor da arma, aletas e chama tremulando. O enxame usa uma versão menor.
  - **Torpedo gravitacional:** corpo largo, ogiva redonda, anel pulsante e aletas.
  - **Laser e lança de partículas:** raio alongado incandescente com miolo branco.
  - **Plasma:** gota incandescente pulsando.
  - **EMP:** anel pulsante com núcleo.
  - **Carga sísmica:** broca girando.
  - **Perfurador de núcleo:** espeto longo.
- **Rastros** são tubos 3D de oito lados no mesh dinâmico (`_tube_taper`), na cor da arma, afinando para trás e com miolo claro; têm volume de qualquer ângulo de câmera. Projéteis de energia (laser, lança, plasma, EMP, torpedo) ganham um halo 3D de brilho (`glow_halo_depth.gdshader`); os de metal não brilham. Os mísseis deixam só uma chama curta de motor, sem fumaça (no vácuo ela não faria sentido).
- **Explosões no ar** (1,3 s, tamanho conforme o dano), sem contorno, em 3D (`_make_air_boom`, `shaders/fire_puff.gdshader`):
  - clarão branco (esfera desenhada por cima das bolhas);
  - bola de fogo de 7 a 13 esferas espalhadas em volume (também para cima e para baixo), com três faixas de luz chapadas vindas de uma luz fixa no mundo. Elas esfriam de branco para amarelo, laranja e vermelho escuro e encolhem até sumir, sem fumaça;
  - onda de choque como casca esférica que se expande (só a borda aparece);
  - faíscas em gotas alongadas na direção do voo, e brasas flutuando no fim;
  - sem números de dano nem rótulo de interceptação.
  - As interceptações usam a mesma explosão, menor.
- **Sem contornos:** saíram os traços dos planetas, das luas e dos efeitos. O volume vem só da luz em bandas e de uma borda levemente sombreada.
- **Antisserrilhado:**
  - MSAA 4× na vista 3D (`anti_aliasing/quality/msaa_3d`);
  - as bordas nítidas dos shaders (`hard()`) usam `fwidth`, com transição de cerca de 1 pixel em qualquer zoom;
  - todos os círculos, arcos e linhas do overlay 2D são desenhados com antialiasing.
- Captura de conferência: `tests/tools/screenshot_fx.gd` (15 armas e explosões em fases).

### Explosão de impacto em superfície e explosão no ar

![Explosão de impacto em superfície, em 6 fases](img/explosao_superficie.png)

Há duas variações de explosão:

- **No ar** (interceptações, ou impacto sem corpo atingido): a bola de fogo 3D de esferas, sempre na paleta de fogo.
- **Em superfície** (`_draw_surface_boom`, 1,7 s): usada quando o impacto traz o corpo atingido (`body_id`), seja planeta, lua, asteroide ou estrela. O estilo é de anime:
  1. **Esfera de explosão em 3D** (`shaders/boom_sphere.gdshader`): uma malha esférica centrada no ponto atingido, com miolo branco, corpo na cor da arma e franja cromática na borda. Abre rápido, segura pulsando e colapsa. Metade fica dentro do planeta e o teste de profundidade a esconde, então de qualquer ângulo de câmera ela aparece como uma cúpula saindo da superfície. A franja vem do ângulo entre a normal e a visão, e por isso não depende da câmera.
  2. **Brilho** em volta (halo 3D, `glow_halo.gdshader`: esfera translúcida sem teste de profundidade, porque luz espalhada não é tapada pela superfície), **coluna de luz** 3D saindo da superfície na direção da normal, em três camadas, e um **risco de lente** atravessado (esse fica em 2D, por ser um efeito da lente da câmera).
  3. **Onda de choque** na própria superfície do planeta, com alcance definido pela arma (ver abaixo).
  4. **Reação do planeta** (ver abaixo): cratera aberta no instante do impacto, calor, onda de choque na superfície e tranco.
  5. **Estilhaços e respingos** em 3D: gotas alongadas lançadas em todas as direções do hemisfério em volta da normal, que caem de volta de leve. Saem incandescentes e esfriam para a cor do solo.
  6. **Cratera em brasa** (halo e miolo 3D) depois do colapso.

A esfera fica com só um terço dentro do planeta: enterrada pela metade, vista de cima, ela virava um meio disco de corte reto. O brilho é misturado, não somado: somar estourava para branco nas regiões claras do planeta e mostrava as bordas duras das cores cartoon.

Os extras por arma também são 3D, montados em `_make_boom_sphere` e animados em `_update_quake3d`, `_update_emp3d` e `_update_implode3d`:

- **Tremor** (carga sísmica e perfurador de núcleo; morteiro com anel menor). Três cascas esféricas abertas na borda saem do ponto atingido em sequência. A parte que entra no planeta fica escondida pela própria superfície, então de qualquer ângulo se vê uma cúpula se expandindo.
- **Rachaduras sísmicas.** São desenhadas na superfície do planeta, no `voxel_planet.gdshader`, e não por cima da tela. Sete fendas saem do ponto atingido, cada uma com comprimento e desvio próprios e em zigue-zague, com borda escura e miolo de lava. Crescem nos primeiros 0,45 s, esfriam de amarelo para vermelho-brasa e somem em 3 s. Acompanham a rotação e o tranco do planeta. Liga-se pelo 4º campo de `imp_par`: o comprimento máximo em radianos (1,25 na carga sísmica; 0 nas outras armas).
- **EMP.** Quatro cascas elétricas alternando ciano e branco. Seis raios 3D, cada um com cinco segmentos, saem em todas as direções do hemisfério em volta da normal e são sorteados de novo 24 vezes por segundo, o que dá o tremular.
- **Implosão** (torpedo gravitacional). Três cascas violeta se fecham para o centro. Três anéis 3D (toros) inclinados giram e encolhem como um disco de acreção. No fim fica um núcleo escuro com borda brilhante que se fecha.

Em 2D continuam só o risco de lente (efeito da câmera) e a perfuração até o núcleo.

![Extras 3D por arma: morteiro, implosão, EMP e carga sísmica em quatro fases](img/extras_3d.png)

A captura `tests/tools/screenshot_fx.gd` gera `fx.png` (armas e explosões no ar) e `fx_s0..5.png` (as fases da explosão de superfície).

### Explosão por arma

![Explosões de superfície por arma, no auge](img/explosoes_por_arma.png)
![As mesmas explosões na metade da duração](img/explosoes_por_arma_fim.png)

A esfera de impacto foi reduzida para cerca de metade do tamanho anterior, para o planeta continuar visível. O raio vem do dano e é multiplicado pela escala de cada arma.

Cada arma tem um perfil (`_boom_profile`) com escala, cores da esfera e da franja, brilho, tranco no planeta, estilhaços, coluna de luz e efeito especial:

| Arma | Explosão |
|---|---|
| Canhão cinético | Pequena, em tons de fogo |
| Canhão pesado | Maior, com mais estilhaços e tranco mais forte |
| Fragmentação | Cacho de 6 explosões pequenas em sequência pela superfície |
| Morteiro orbital | **Imensa** (1,9×), com tranco forte e anéis de tremor |
| Míssil guiado e foguete | Fogo laranja |
| Míssil perfurante | Fogo laranja e lança de luz para dentro do planeta |
| Enxame de micromísseis | **Cacho de 5 explosões pequenas** em sequência |
| Torpedo gravitacional | **Implosão violeta**: anéis que se fecham, braços em espiral e núcleo escuro no fim |
| Laser e lança de partículas | **Brilho energético** (2,4×): halo largo, clarão branco e estrela de quatro pontas, em ciano ou verde |
| Plasma | Esfera rosa-alaranjada muito brilhante, com respingos derretidos |
| EMP | Anéis elétricos em sequência e raios em zigue-zague tremulando, sem tranco físico |
| Carga sísmica | Rachaduras incandescentes em zigue-zague, tremores em anéis e o maior tranco |
| Perfurador de núcleo | Lança de luz vermelha até o núcleo e coluna longa |

A explosão no ar (interceptação) também respeita a escala e o cacho da arma.

A captura `tests/tools/screenshot_fx.gd` gera `fx_w00..14.png`, um quadro por arma.


### Planeta reagindo ao impacto e sem fumaça

![Reação do planeta ao impacto, fase a fase](img/reacao_planeta.png)
![Onda de choque por arma, no meio da explosão](img/onda_por_arma.png)

A explosão de superfície agora mexe no próprio planeta, no instante em que o projétil chega:

- **Cratera na hora.** Antes as crateras só apareciam na sincronização do fim do turno. Agora `begin_playback` conta os impactos de cada planeta e esconde as crateras novas; cada impacto revela a sua (`_reveal_crater`), escava os voxels e solta os detritos naquele momento.
- **Calor e clarão no shader** (`voxel_planet.gdshader`, uniforms `imp_dir`/`imp_col`/`imp_par`, até 4 impactos ao mesmo tempo). O ponto atingido fica branco e esfria para a cor da arma e depois para brasa. Um clarão rápido cobre a região em volta, do tamanho da onda da arma.
- **Onda de choque na superfície, por arma.** Um anel sai do ponto de impacto, brilha e levanta os vértices de leve, enquanto o centro afunda. A idade da onda segue a da explosão (`link_impact_age`), então as duas andam juntas mesmo em câmera lenta. O campo `wave` do perfil define alcance (ângulo pela superfície), velocidade e quanto deforma a malha; a onda perde força e morre ao chegar no alcance:

  | Arma | Onda de choque |
  |---|---|
  | Enxame, fragmentação | Só em volta de cada cratera (7° a 9°) |
  | Canhão cinético, plasma, míssil perfurante | Pequena, em volta da cratera (16° a 18°) |
  | Míssil guiado, foguete, perfurador de núcleo | Média (23° a 26°) |
  | Canhão pesado, torpedo gravitacional | Maior (37° a 43°) |
  | Morteiro orbital | Grande, cerca de 77° |
  | EMP | Elétrica: corre longe (57°), mas só brilha, sem deformar o terreno |
  | Laser e lança de partículas | Nenhuma: só calor e clarão |
  | Carga sísmica | A única que **percorre o planeta inteiro** |
- **Tranco.** O planeta é empurrado na direção do golpe e volta oscilando em 0,8 s. A força vem da escala e do campo `jolt` do perfil da arma: morteiro e carga sísmica sacodem muito, EMP não sacode.

Toda a fumaça foi retirada: o anel de poeira da explosão de superfície, as bolhas de fumaça atrás dos mísseis e a fase cinza da bola de fogo no ar. No vácuo ela não se sustentaria e quebrava a leitura do impacto.

### Vista sem barras, números e textos flutuantes

![Vista limpa durante um disparo](img/orbitas_afastadas.png)

A vista do sistema não tem mais nenhum texto ou indicador expositivo por cima:

- saíram as barras de núcleo e escudo sob cada planeta (os valores ficam no painel da direita e nas abas **Planeta** e **Placar**);
- saíram os números de dano e o rótulo "INTERCEPTADO" das explosões: o impacto se lê pela explosão, pela cratera e pela reação do planeta;
- o registro do canto superior esquerdo ficou oculto (continua sendo preenchido) e os avisos flutuantes de eventos e objetivos saíram; eventos ficam em **Eventos do sistema** e objetivos na aba **Placar**.

Ficam o anel na cor de cada participante, o triângulo sobre o seu planeta e os avisos de erro de ação (por exemplo, ação recusada ou falha ao salvar).

## 10.9 Modo Incursão: o planeta errante da fenda

Modo novo na escaramuça (`mode.incursion`). No início da partida uma **fenda cósmica** se abre na borda do sistema e dela sai **Érebo**, um planeta errante vulcânico (`planet.rogue.erebus`, fora do sorteio das arenas). Ele vem em linha reta, em **rota de colisão com o seu planeta**, com chegada prevista em 12 rodadas. Há duas saídas:

- **Repelir.** Cada impacto em Érebo empurra a rota dele na direção do projétil. O escudo não segura o momento. Por ponto de dano, o empurrão vale 1,0 (cinético), 1,2 (explosivo), 1,5 (sísmico) e 0,35 (energia ou térmico); o EMP não empurra; o canhão repulsor (classe gravítica) triplica. A base é 0,09 UW/s por ponto de dano, dividida pela massa relativa do planeta. Poços gravitacionais do projetor de singularidade puxam o intruso, e a lente gravitacional do seu planeta o empurra para longe quando ele passa perto (a 15% da força que esses campos têm sobre projéteis). Quando a maior aproximação já ficou para trás sem contato, ele foi **repelido**: some pela borda do sistema, e você ganha a partida (e 120 pontos militares).
- **Guerra.** Érebo é uma IA com o arquétipo sorteado e núcleo 20% mais resistente (240). Destruir o núcleo dele também resolve: os destroços param onde ele caiu.

Se ele chegar, os dois planetas se despedaçam e você perde (`incursion_impact`). Desviado contra a estrela ou contra outro planeta (até um rival), quem se despedaça é ele. Se o seu planeta cair antes por outra mão, o intruso para onde está e segue como um planeta comum.

**Partida customizada.** Com mais inimigos, o último participante é sempre o intruso; os outros são rivais normais. Rodadas mais longas (mais participantes) deixam a chegada mais lenta em tempo de simulação, mas igual em rodadas.

**Física e determinismo.** A trajetória é analítica (`OrbitState.MODEL_INCURSION`): `p0 + v·t + Σ Δv·(t − tᵢ)`. Cada impulso fica gravado no estado com o tick em que aconteceu. Por isso a prévia de mira, a IA, o save e a reprodução seguem a mesma rota. O impulso de um impacto vale a partir do tick seguinte, sem salto de posição. A fenda é escolhida entre ângulos de entrada pela folga da rota nominal: ao menos 260 UW da estrela e longe dos outros planetas.

**Contato.** Dois planetas se tocam quando a distância entre os centros fica abaixo de 2× a soma dos raios. Esse fator acompanha o desenho: planetas 3,6× maiores e órbitas 1,75× mais afastadas, então o choque acontece quando eles se encostam na tela. Com a estrela, o limite é 1,8× o raio dela mais 2× o raio do intruso.

**IA.** Quando a IA é o alvo, ela prioriza Érebo e dá peso triplo aos disparos (cada acerto empurra a rota). O intruso prioriza o alvo. Numa amostra de 6 partidas IA × IA (arquétipos variados no alvo), Érebo foi repelido em 4, com 6 a 9 acertos. Nas outras 2 chegou com 4 acertos.

**Interface.** O painel mostra a linha da fenda, por exemplo "FENDA: Érebo em rota de colisão · impacto em 6 rodadas · falta desviar 112 UW". Quando a rota fica livre, passa a mostrar a folga. Na vista aparecem a **rota prevista** (tracejada, vermelha enquanto colide e verde depois de desviada), um anel onde o seu planeta estará no encontro e a fenda. A fenda é um rasgo de borda serrilhada e brilho violeta (`shaders/rift.gdshader`) que abre enquanto o planeta surge, crescendo de dentro dela, e se fecha quando a incursão termina. No choque, a câmera desliza bem perto do ponto de contato (cerca de 9 raios do intruso). Os dois planetas se achatam um contra o outro, tremem e brilham por meio segundo e então explodem juntos (veja 10.10). Os blocos não atravessam o outro planeta: espirram para os lados e para trás. O resultado espera 4,6 s para a explosão aparecer inteira.

![A fenda e Érebo no início](img/incursao_fenda.png)
![Rota de colisão prevista](img/incursao_rota.png)
![O choque planetário](img/incursao_choque.png)

Testes novos (`tests/unit/test_incursion.gd`, 9): rota nominal colide, impacto sem desvio dá derrota, impulso por tipo de dano e continuidade, desvio repele, núcleo destruído para o intruso, save mantém a rota, nunca conta como repelido ainda em rota, alvo perdido e partida IA com rival. Simulação de balanceamento: `tests/tools/incursion_sim.gd`.

## 10.10 Explosão planetária

Quando o núcleo de um planeta chega a zero, ele não vira casca de repente: toca uma sequência de cerca de 3 s, só na apresentação (`SystemView3D.start_planet_blast`).

1. **Carga (0,6 s):** o golpe final abre a cratera e o planeta incha, treme e brilha cada vez mais. No choque da incursão, os planetas se achatam na direção do contato.
2. **Detonação:** clarão branco, núcleo incandescente, onda de choque em anel no plano da órbita e uma casca esférica, todos em 3D, mais uma bola de fogo do tamanho do planeta.
3. **Fragmentação:** a casca que sobra do voxel é cortada em até 18 blocos (cada triângulo vai para o bloco da direção mais próxima) com as texturas de crosta, manto e núcleo. Os blocos voam para fora girando, desaceleram e ficam à deriva no lugar do planeta, junto de uma chuva de até 420 destroços. A atmosfera e o anel de dono do planeta somem na detonação, e as bolas de fogo planetárias ficam laranja, translúcidas e encolhem cedo, para não cobrirem os destroços.

O golpe final é detectado no `add_flash` do impacto que zera o núcleo: a última cratera pendente de um planeta com núcleo 0. Até a detonação, `_blast_hold` segura o estado de destruído. Captura: `tests/tools/screenshot_blast.gd`.

![Explosão planetária: carga, detonação, blocos voando e destroços à deriva](img/explosao_planeta.png)

## 10.11 Minimapa em pizza e mira por toque duplo

![Minimapa: setores, setor livre, mira ligada e disparo](img/minimapa_setores.png)

**Minimapa do planeta.** A lista de armas da aba Ações deu lugar a um minimapa do seu planeta em tempo real (`scripts/presentation/match/planet_minimap.gd`).
- Uma câmera ortográfica num `SubViewport` olha o planeta de cima, no mesmo mundo 3D da vista. Aparecem crateras, impactos, explosões e a seta de mira.
- A câmera gira junto com o planeta, então os setores ficam parados na tela.
- O disco é dividido em pizza, um setor por slot. Todos os planetas passaram de 6 para **8 slots**.
- Os setores não têm mais faixas coloridas: só as linhas da pizza e um anel neutro fino. A estrutura se reconhece pelo modelo 3D (10.12). Um setor livre mostra "+" e uma estrutura destruída, "×". Uma arma pronta ganha um ponto brilhante. O setor selecionado fica com uma cunha clara e contorno branco.
- O setor `i` cobre o ângulo local `TAU·i/8 ± 22,5°`, o mesmo que o impacto usa para escolher o slot atingido (`PlanetSurface.impact_slot`).

**Setor selecionado.**
- A ficha abaixo do minimapa mostra a estrutura, o estado, o dano e a recarga.
- **A arma do disparo é a do setor selecionado.** Um setor sem arma deixa MIRAR indisponível.
- **Construir** usa o setor selecionado quando está livre; senão, o primeiro livre.
- No início do turno, sem escolha anterior, fica selecionado o setor da primeira arma pronta.

**Mira e disparo.**
- **MIRAR**, no rodapé fixo do painel, liga o modo de mira. Ele mostra a arma e o custo.
- Com a mira ligada, tocar ou arrastar em qualquer ponto da vista aponta a arma para lá. A direção vai do seu planeta ao ponto, e a potência vem da distância na tela.
- Os sliders de ângulo e potência só aparecem com a mira ligada, para ajuste fino.
- **Toque duplo** na vista (até 380 ms e 60 px entre os toques) dispara.
- O botão vira **CANCELAR MIRA** enquanto a mira está ligada.
- A mira desliga sozinha no turno de ataque e no começo de cada turno.
- Fora do modo de mira, um dedo move a câmera normalmente.

No **combate livre**, o planeta ganha um slot extra por arma do arsenal completo, então a pizza tem mais setores.

Captura: `tests/tools/screenshot_minimap.gd`. Ela testa o toque duplo injetando os toques; depois deles a partida entra na animação do disparo.

## 10.12 Estruturas em 3D no planeta

![Galeria: as 40 estruturas e, embaixo, os estados obra, avariada, crítica e destruída](img/estruturas_3d.png)
![No planeta e no minimapa](img/estruturas_planeta.png)

Cada arma e cada função tem um modelo 3D próprio (`scripts/presentation/match/structure_models.gd`), então o minimapa não precisa mais de nomes nos setores.
- Os modelos são montados com primitivas (cilindros, caixas, domos, anéis e prismas), no mesmo sombreado cartoon dos projéteis, com as partes incandescentes na cor da categoria.
- **Armas:** torre com um cano (cinético), torre com cano grosso (pesado), três canos (fragmentação), tubo vertical (morteiro), rack de foguetes, silo com dois mísseis, míssil perfurante com aletas, casulo do enxame, berço do torpedo, emissores de laser, lança de partículas com anéis, orbe de plasma, antena parabólica do EMP, perfuratriz sísmica, espigão perfurador de núcleo, anel repulsor e singularidade.
- **Economia:** torre de mineração com minério, reator, contêineres do depósito e tanques da refinaria.
- **Pesquisa:** domo do laboratório com antena.
- **Suporte:** guindaste de reparo, doca, radar, satélite, oficina e as exclusivas: bunker, banco de capacitores, centro logístico, complexo industrial e observatório.
- **Defesa:** gerador de escudo, defesa de ponto, lançador de iscas, campo de dispersão, lente gravitacional, plataforma orbital, blindagem reativa e bastião.

**Estados.**
- Em obra: holograma azul brilhante.
- Avariada: tom alaranjado.
- Crítica: vermelho e brilho fraco.
- Destruída: escombros com uma brasa.

**Posição.** Todas ficam na latitude 38°, na longitude do slot (`TAU·slot/N`), apontadas para o equador, com tamanho de 0,38 do raio do planeta. Assim aparecem na vista ¾ e dentro do setor certo do minimapa, que olha de cima.

**Minimapa.** Os setores perderam os textos e, depois, as faixas coloridas. Um "+" desenhado marca setor livre e um "×", estrutura destruída.

Galeria: `tests/tools/screenshot_structures.gd`.

## 10.13 Partidas cheias: até 10 IAs e 16 planetas

![Jogador e 10 IAs, 16 planetas](img/partida_10_ias.png)

- A escaramuça personalizada aceita de **1 a 10 inimigos** (`ScenarioDefinition.MAX_PARTICIPANTS = 11`) e **até 16 planetas** no total (`MAX_PLANETS = 16`). Os seletores do setup usam esses limites.
- **Seis planetas novos** (`data/definitions/planets/`): Pyros (vulcânico, reatores +2), Aurum (metálico, minas +2), Nivalis (gelado, laboratórios e minas +1), Pelagia (oceânico, reatores e laboratórios +1), Silvanus (rochoso, minas +1 e núcleo +5%) e Noctis (carbonáceo, laboratórios e reatores +1). Com 12 tipos sorteáveis, os nomes quase não se repetem.
- Com mais de 7 planetas, o gerador espaça as órbitas de 200 a 230 UW (em vez de 245 a 300), para a região não crescer demais; o cinturão continua longe das órbitas vizinhas.
- A paleta de adversários tem 10 cores. Com mais de 4 inimigos, a lista do painel vira fichas curtas (nome e núcleo), três por linha; "✕" marca eliminado e "♦", aliado.

## 10.14 Estrela destrutível e buraco negro

![Estrela ferida, colapso, buraco negro e o redemoinho puxando os planetas](img/buraco_negro.png)

A estrela agora é um alvo. Qualquer participante pode bombardeá-la.
- **Integridade:** 420 (`StarState.INTEGRITY_MAX`). Cada projétil que a atinge tira o próprio dano (`star.damaged`). A estrela ferida pulsa e avermelha conforme perde integridade, e o painel mostra a porcentagem.
- **Colapso:** ao chegar a zero, a estrela vira um **buraco negro** no mesmo tick (`star.collapsed`).
  - O raio passa a ser o do horizonte (30% da estrela) e a massa cresce 50%, então os projéteis curvam mais perto do centro. O que cai no horizonte some.
  - A fúria solar deixa de existir: com a estrela apagada, não há mais tempestades.
- **Redemoinho:** todas as órbitas da estrela (planetas, asteroides e o planetoide) viram espirais analíticas a partir do colapso (`OrbitalModel`, campos `decay_t0`/`decay_ticks` de `OrbitState`).
  - Raio: `a(t) = a0·(1−s)^0,4`, com `s` indo de 0 a 1 em `decay_ticks`. O ângulo segue a 3ª lei de Kepler (`ω = ω0·(1−s)^−0,6`), então o planeta começa devagar e acelera ao cair. Posição e velocidade são contínuas no instante do colapso.
  - Duração: a órbita mais interna (~500 UW) cai em cerca de 5 rodadas, e cada 270 UW a mais somam 3 rodadas (`StarCollapseRules`). O painel mostra em quantas rodadas o seu planeta cai.
  - Luas acompanham o planeta. O planeta errante da Incursão segue a própria rota.
- **Captura:** quando a borda do corpo chega a 1,5 horizonte, ele é engolido (`body.consumed`). Um planeta engolido perde o núcleo e o dono é eliminado; o motivo de fim é `black_hole`. Corpos engolidos ficam no centro, sem massa nem raio, no simulador.
- **Save:** integridade, tick do colapso, raio original e corpos engolidos vão no `StarState`; os campos da espiral vão na órbita só quando existem. O validador confere que só há espiral com buraco negro.

**Na vista.**
- Colapso: a estrela encolhe, esquenta até o branco e treme; depois some num clarão do anel de fótons e uma onda de choque corre pelo sistema. A câmera vem ver de perto.
- Buraco negro: horizonte preto, disco de acreção inclinado (braços em espiral que giram mais rápido perto do centro), anel de fótons com halo violeta e um redemoinho grande e tênue cobrindo as órbitas (`shaders/black_hole_disk.gdshader`, `black_hole_lens.gdshader`, `black_hole_shadow.gdshader`). As órbitas fixas desenhadas somem.
- Captura: o planeta encolhe no horizonte e desaparece, sem explosão.

Testes: `tests/unit/test_black_hole.gd` (dano, colapso, continuidade e velocidade da espiral, captura e eliminação, save). Capturas: `tests/tools/screenshot_black_hole.gd` e `tests/tools/screenshot_big_match.gd`.

### 10.15 Otimização de desempenho

Medido com `tests/tools/profile_match.gd` (renderizador de compatibilidade, 1280×720) e `tests/tools/bench_cpu.gd` (headless). O ambiente de medição usa renderização por software, então os tempos absolutos são altos; a proporção é o que conta.

- **Planeta voxel incremental:** a malha é dividida em 4×4×4 blocos. Um impacto escava só as crateras novas e reconstrói só os blocos tocados (antes: a grade inteira a cada tiro). As normais saem do gradiente do campo, sem dicionário de vértices. Dano por tiro: ~37 ms → ~9 ms. A latitude de cada cratera vem de um hash da própria cratera, não da posição na lista, então as crateras antigas não mudam de lugar.
- **Céu pré-renderizado:** o fundo estrelado (fbm em tela cheia) é desenhado uma vez numa SubViewport do tamanho da tela e só é refeito quando muda o tamanho da janela ou o campo de visão. A câmera só translada, então o céu não muda.
- **Minimapa:** 320 px sem MSAA, atualizado a 30 quadros/s e desligado quando o painel está oculto.
- **Prévia da mira:** os eventos de arrasto são agrupados, com no máximo uma prévia a cada 45 ms. O HUD completo só é refeito quando a arma ou o modo muda.
- **Simulador:** os quadros orbitais (posições dos corpos por tick) ficam em cache entre a prévia e o disparo. O cache é invalidado quando uma órbita muda (impulso, colapso da estrela).
- **Shaders:** o planeta calcula só a camada visível em cada fragmento (a superfície intacta não paga manto e núcleo). As distorções de ruído usam fbm de 3 oitavas no planeta, na estrela, na coroa e no disco do buraco negro. As esferas de escudo e atmosfera e a esfera da estrela têm menos segmentos.

Resultado (2 jogadores, software): quadro ocioso ~170 ms → ~97 ms; mirando ~160 ms → ~100 ms; turno da IA ~157 ms → ~96 ms.

### 10.16 Menu por modos, nome do governo e tela de carregamento

- **Menu principal:** a campanha e a partida salva ficam à esquerda; à direita, os modos da escaramuça vêm em cartões agrupados: *Combate* (duelo clássico, pontos, combate livre, controle do planetoide), *Desafios* (incursão, sobrevivência, domínio econômico) e *Local* (2 jogadores no aparelho). O cartão abre a preparação com o modo já escolhido (`AppState.go_to_skirmish`). Controle abre no mapa com cinturão, porque exige planetoide.
- **Nome do governo:** na preparação (escaramuça e briefing de missão), com botão *Sortear* (`GovernmentNames.suggest`). No jogo local há um segundo campo para o 2º jogador. Os nomes ficam em `user://profile.cfg` e entram na partida por `options.government_names` (ordem → nome; IAs não recebem). `ParticipantState.government_name` vai para o save só quando preenchido, então saves antigos seguem válidos. A HUD mostra o nome no painel do planeta, no placar, na troca de vez e no resultado. `GovernmentNames.clean` corta em 28 caracteres e troca colchetes por parênteses (o texto entra em BBCode).
- **Tela de carregamento** (`scenes/menus/loading_screen.tscn`): escaramuça, missão e *Continuar* passam por ela. Ela monta a sessão, carrega a cena da partida e a instancia por baixo de uma CanvasLayer alta, enquanto os planetas voxel são esculpidos. Depois troca a cena atual e some num fade. Mostra o modo, o nome do governo, uma barra por etapa e dicas que se alternam.
- Verificação visual: `tests/tools/screenshot_menu_flow.gd` (menu → preparação da Incursão → carregamento → partida).

### 10.17 Armas novas: combate e Incursão

Oito armas, cada uma com estrutura, tecnologia, modelo 3D, projétil e explosão próprios (`system_view_3d._boom_profile`).

| Arma | Estrutura · tecnologia | Papel |
|---|---|---|
| Canhão de trilho | Plataforma de trilho · Aceleradores de massa I (artilharia, tier 3) | Balístico mais rápido do jogo (260–520 UW/s), gravidade 0,35, 20% ignora o escudo; 36 de dano, recarga 1 |
| Foguete termobárico | Lançador termobárico · Ogivas termobáricas I (tier 3) | Espoleta a 28 UW; 40% nas estruturas a até 2 setores; 32 de dano |
| Míssil de cruzeiro | Silo de cruzeiro · Mísseis de cruzeiro I (tier 4) | Guiado pesado (guiagem 1,3 rad/s, voo longo), 58 de dano, interceptável, recarga 2 |
| Canhão de antimatéria | Reator de antimatéria · Contenção de antimatéria I (energia, tier 4) | Maior salva do jogo: 90 de dano em linha reta, 30% ignora o escudo; 45 de Energia, recarga 3 |
| Aríete cinético | Catapulta de aríetes · Impactadores cinéticos I (indústria, tier 1) | Desvio 4×, 22 de dano, sem recarga |
| Carga de empuxo | Rampa de cargas de empuxo · Cargas de empuxo I (tier 2) | Detona a 45 UW da superfície; desvio 4,5×; 24 de dano em área |
| Laser de ablação | Matriz de ablação · Ablação a laser I (energia, tier 2) | Feixe sem Metal; desvio 3,2×; 14 de dano |
| Âncora gravitacional | Lançador de âncoras · Reboque gravitacional I (tier 3, depois da ablação) | Gravítica; desvio 5× (o maior); 16 de dano |

- **Fator de desvio** (`WeaponDefinition.deflection_factor`): multiplica o empurrão no planeta errante por ponto de dano. Com -1 (padrão), vale o comportamento anterior: o fator vem do tipo de dano do projétil e é triplicado nas armas gravíticas. As armas de desvio causam pouco dano, então no combate padrão são secundárias.
- **Incursão:** o alvo começa com *Impactadores cinéticos I* (`MatchModeDefinition.target_starting_technology_ids`) e pode construir o aríete desde a 1ª rodada.
- **IA:** como alvo da Incursão, avalia armas pelo dano × fator de desvio (ordem de disparo, construção e troca). Também prioriza pesquisar as tecnologias de desvio, e construir a primeira arma de desvio vale tanto quanto atirar.
- Simulação de 12 partidas IA × IA (`tests/tools/incursion_sim.gd`): planeta errante repelido em 5 → 7; desvio médio de 17,6 → 27 UW/s.
- Testes: `tests/unit/test_new_weapons.gd`. Capturas: `tests/tools/screenshot_fx.gd -- <dir> novas`.

### 10.18 Corpos errantes: estilhaços, captura, propulsores, fenda aleatória e Incursão tripla

- **Lista de errantes.** `MatchState.incursions` guarda uma entrada por corpo errante (`kind`: `main` = intruso do modo Incursão, `escort` = errantes extras da Incursão tripla, `event` = fenda aleatória, `fragment` = estilhaço). A propriedade `incursion` continua devolvendo a entrada principal (compatível com o código e os saves antigos: o codec lê `incursion` e grava `incursions`). Errantes neutros são planetas criados durante a partida (`IncursionRules.spawn_rogue`): o simulador é refeito (`MatchSession._rebuild_simulator`) e a contagem de neutros da arena desconta os planetas criados (`spawned_count`), então save/carregar reconstrói a mesma arena. O ponto da fenda é arredondado para 1 UW (o JSON do Godot perde precisão em floats longos).
- **Estilhaçamento.** Núcleo zerado (armas, eventos ou buraco negro) parte o errante em 3 estilhaços (massa ×0,15, raio ×0,45, abrindo em leque a 9 UW/s) que seguem a rota. Cada estilhaço arranca só 22% do núcleo máximo de quem atingir e é ~7× mais fácil de desviar. No modo Incursão, destruir o intruso não encerra a partida: a vitória espera os errantes que **seguram o fim** (`blocking`) se resolverem (`_defer_end` / `_resume_deferred_end`).
- **Captura.** Se o errante chega ao alvo com velocidade relativa abaixo de 50% da nominal na chegada (`rel_speed0`), vira lua do alvo (órbita circular de 3 rodadas por volta). O alvo ganha 160 Metal, 45 Cristal e 200 pontos militares; o intruso principal capturado é eliminado.
- **Propulsores.** `structure.rogue_thruster` (não construível: `buildable = false`, 70 de integridade) vem instalado nos errantes: 2 no intruso e 1 nas escoltas e na fenda aleatória, em slots opostos. A cada 3 rodadas cada propulsor operante corrige até 1 UW/s da rota de volta para o alvo, exceto na última rodada antes do choque. Destruir o slot do propulsor é o contrajogo.
- **Eficiência do empurrão.** `IncursionRules.push_efficiency` testa 1 UW/s lateral e de frenagem no próprio estado e desfaz o impulso. A HUD mostra "empurrão lateral rende N× a frenagem", os propulsores e a próxima correção, e a velocidade para captura.
- **Fenda cósmica aleatória.** Novo evento dinâmico `event.orbital.cosmic_rift` (peso 2, a partir da rodada 5), no fim das listas dos cenários. Anuncia o alvo (um planeta vivo sorteado) e, no início, cria um errante menor (massa ×0,55, raio ×0,75, núcleo ×0,6, choque de 50% do núcleo) com chegada em 8 rodadas. É no máximo um por partida e nunca no modo Incursão. A IA do alvo passa a mirar o errante e valoriza armas de desvio (`threats_to`).
- **Incursão tripla.** `mode.incursion_triple`: o intruso (chegada em 12 rodadas) mais 2 escoltas neutras de outras fendas, com chegada em 9 e 15 rodadas e choque de 60%. O alvo começa com aríete cinético e carga de afastamento. A partida termina quando os três (e os estilhaços) se resolverem.
- **Vista.** Planetas criados no meio da partida ganham nó na hora (`_refresh_dynamic_bodies`), surgem crescendo da fenda e ficam ocultos nos quadros da animação anteriores ao nascimento. Há uma fenda por errante, rota prevista para cada um (mais fina nos menores) e anel roxo nos errantes neutros. A captura dá um clarão frio, e quem sai da região some.
- Testes: `tests/unit/test_rogue_bodies.gd` (propulsores, captura, eficiência, fenda aleatória com save, dano e estilhaços de errante neutro, Incursão tripla). Capturas: `tests/tools/screenshot_rogues.gd`. Sonda: `tests/tools/rogue_probe.gd`.

### 10.19 Arquétipos novos: Gravitacional, Corsária, Cristalina e Sitiante

Quatro especializações somam-se às seis documentadas (10 no total; todas marcadas "exp.", fora do núcleo do protótipo). Cada uma tem modificadores (|valor| ≤ 25), uma estrutura exclusiva (1 por planeta, obra de 1 rodada), tecnologias características e vieses de IA.

| Arquétipo | Bônus | Limitação | Começa com | Exclusiva |
|---|---|---|---|---|
| Gravitacional | Armas gravíticas e lentes −20% Metal; Energia +5% | Dispersão +10% | Reator (sem arma) | **Lente de maré**: lente gravitacional mais forte (−48 000 contra −36 000) |
| Corsária | Naves −20% Metal; naves +10% velocidade | Escudo absorve −5% | Canhão cinético | **Doca de pilhagem**: +24 Metal a cada 3 rodadas |
| Cristalina | Cristal +25%; escudo absorve +5% | Reparo do núcleo −10% | Refinaria (sem arma) | **Ressonador cristalino**: +30 de escudo de uma vez a cada 3 rodadas (não atua na fúria solar) |
| Sitiante | Dano de todo projétil +10% | Munição +15% Metal; dispersão +5% | Canhão cinético | **Paiol de cerco**: a cada 3 rodadas o próximo disparo (toda a salva) sai com +35% de dano |

- Modificadores novos em `FactionArchetype`: `production.crystal_pct`, `cost.ship_metal_pct`, `cost.gravitic_metal_pct` (estruturas com `gravity_lens_um < 0` ou que concedem arma de classe `gravitic`) e `combat.damage_pct`.
- Habilidades novas em `StructureDefinition`: `ability.metal_release`, `ability.shield_burst` (manutenção da rodada, eventos `economy.metal_released` e `planet.shield_burst`) e `ability.overcharge_pct` (aplicada em `_make_projectile` e consumida uma vez por comando de disparo).
- `EconomyRules.ship_costs` recebe catálogo, estado e planeta para aplicar o desconto corsário.
- O Cristal da refinaria é 2 por rodada; com +20% o arredondamento devolvia 2, então o bônus ficou em +25% (2 → 3).
- A tela de arquétipo passou a rolar a coluna de cartões e usa cartões mais baixos quando há mais de seis.
- Modelos 3D próprios para as quatro exclusivas em `StructureModels`.
- Testes: `tests/unit/test_new_archetypes.gd` (registro e partida válida, os quatro modificadores, as três habilidades e a recarga).
- Balanceamento (`tests/tools/balance.gd`, conjunto `new`: cada novo × os seis originais, nas duas ordens, 2 sementes; 96 partidas, IA padrão): Corsária 58%, Sitiante 58%, Gravitacional 54%, Cristalina 50%; nenhum confronto acima de 3/4; média de 23,6 rodadas, todas por destruição do núcleo.

### 10.20 Painel lateral pensado para toque e sonoplastia

**Causa do problema no toque.** No `ScrollContainer` do Godot 4.5, cada `Button` usa `MOUSE_FILTER_STOP`: o dedo que pousa num botão nunca arrasta a lista, e o evento para ali. Como quase toda a aba era feita de botões, a lista não rolava no celular. As dicas (tooltips) com custo e requisitos também não aparecem por toque.

**`TouchScroll`** (`scripts/presentation/common/touch_scroll.gd`) substitui o `ScrollContainer` no painel lateral, no resultado da partida, na escolha de arquétipo e na campanha:
- O próprio contêiner recebe todos os eventos. Os descendentes ficam com `MOUSE_FILTER_IGNORE`; campos de texto, sliders e barras de rolagem continuam com a sua entrada.
- O arrasto começa depois de 12 px e tem inércia. Um toque sem arrasto procura o botão mais interno sob o dedo e aciona-o (OptionButton abre o menu; toggles invertem).
- O Godot entrega o mesmo gesto duas vezes (toque real e mouse emulado). A primeira fonte a pressionar ganha, então cada toque dispara uma vez.
- O minimapa do planeta aceita toques através de `touch_tap()`.

**Painel de ações.**
- Construções, pesquisas e lançamentos viraram cartões grandes (`ActionCard`) em duas colunas. Cada cartão mostra o custo ou, quando não dá para usar, o motivo (requisito, setor ocupado, "espere o seu turno"). Abas de 50 px de altura em grade 3×2.
- Tocar num cartão abre uma ficha de detalhes ao lado do painel, com descrição completa e um botão de confirmar. Assim o toque nunca constrói por engano e a informação das tooltips fica legível.
- O painel recolhe com o botão "»/«" e recolhe sozinho no modo de mira. MIRAR, Reparar e Passar turno ficam numa doca fixa no canto inferior.

**Sonoplastia.** `tools/gen_audio.py` sintetiza (numpy) 47 sons em `assets/audio/` (22 050 Hz mono, importados em QOA):
- interface;
- disparos por classe de arma;
- impactos por tipo e tamanho;
- eventos (obra, pesquisa, fúria solar, colapso, colisão, fenda, vitória e derrota);
- duas músicas em laço (ambiente e fúria).

Para gerar de novo: `python3 tools/gen_audio.py`.

O autoload `Sfx` (`scripts/app/sfx.gd`) faz o seguinte:
- mantém um pool de 14 vozes;
- dá a cada botão um clique automático, que pode ser trocado pela meta `sfx`;
- faz crossfade das músicas;
- guarda o modo de som (tudo, só efeitos, mudo) em `user://settings.cfg`, alternado pelo botão "Som" do menu principal.

**Testes.**
- `test_touch_scroll.gd` envia eventos reais de toque e arrasto pela viewport.
- `test_audio.gd` confere que todo som referenciado existe e carrega.
- O executor de testes agora roda no primeiro quadro, com a árvore pronta.

### 10.21 Uma moeda só, interface pelo planeta e qualidade gráfica

**Economia de moeda única (Energia).** Energia, Metal e Cristal ao mesmo tempo deixavam a partida complexa demais. Agora tudo custa Energia: construir, atirar, munição, reparar e lançar naves.
- A unificação está na carteira (`ResourceWalletState.UNIFIED`). Regras e conteúdo continuam declarando Metal e Cristal, mas a carteira converte tudo em Energia: Metal vale 1 e Cristal vale 3 (`FOLD_WEIGHT`). Não foi preciso duplicar regras nem reescrever o conteúdo.
- Débitos, créditos e checagens de saldo passam pela conversão.
- Saves antigos e saldos iniciais de cenário são convertidos por `normalize()`.
- A capacidade de armazenamento dobrou, porque uma reserva guarda o que antes eram três (`EconomyRules.base_capacity`).
- Minas, refinarias e postos de extração passam a gerar Energia.
- Os Dados deixaram de ser moeda: são os pontos de pesquisa que os laboratórios geram e que avançam a tecnologia ativa a cada rodada. A pesquisa só custa Energia para começar.
- Com uma moeda só não há o que trocar: propostas de comércio são recusadas e a IA não as faz mais.
- Textos de conteúdo, campanha e registro foram reescritos em Energia.

**Interface pelo planeta (sem abas).** O painel lateral de abas saiu. O minimapa em pizza, grande no canto inferior esquerdo, passou a ser o menu:
- tocar num **setor livre** abre ao lado a lista do que dá para construir ali, filtrada por categoria. Tocar num cartão mostra custo e efeito na ficha; o botão da ficha constrói naquele setor;
- tocar num **setor ocupado** mostra a estrutura com dano e recarga (armas), munição, Reparar e Reciclar;
- tocar de novo no mesmo setor, ou no X, fecha o painel;
- a doca à direita tem MIRAR, Passar turno e Reparar núcleo. Acima dela ficam quatro botões que abrem janelas por cima da vista: Pesquisa, Frota, Placar (com diplomacia e eventos) e Planeta (ficha, doutrina, todas as estruturas e o adversário);
- Menu (no topo) reúne Continuar, Som, Gráficos, Salvar e sair e Render-se;
- a mira esconde o painel do setor e mostra o ajuste fino. Abrir um setor sem arma não troca a arma da mira.

**Qualidade gráfica.** As medições (`tests/tools/perf_probe.gd`) mostraram que a CPU está folgada (cerca de 7 ms por quadro sem renderizar) e que o custo é por pixel na GPU. No celular, com `stretch=canvas_items`, o 3D era desenhado na resolução nativa da tela.

O autoload `Graphics` (`scripts/app/graphics.gd`) define três níveis:

| Nível | Altura do 3D | MSAA | Brilho (glow) |
|---|---|---|---|
| Alta | até 1080 px | 4× | ligado |
| Equilibrada | até 720 px | 2× | desligado |
| Leve | até 540 px | desligado | desligado |

- A HUD continua na resolução nativa.
- O minimapa redesenha com menos frequência e com textura menor nos níveis mais baixos.
- O jogo fica limitado a 60 quadros por segundo.
- O padrão é Equilibrada no celular e na web; o nível fica em `user://settings.cfg`.
- Numa tela 1080p simulada (renderização por software), o quadro médio foi de 113 ms (Alta) para 70 ms (Equilibrada) e 48 ms (Leve), sem diferença visível entre Alta e Equilibrada.

**Testes.**
- Os testes de economia agora medem a moeda única.
- As trocas passam a ser recusadas.
- O teste da HUD cobre o setor que abre e fecha pelo minimapa, a mira escondendo o painel e as janelas bloqueando a vista.
- As capturas ficam em `tests/tools/screenshot_hud.gd`.

## 11. Pendências conhecidas

- Exportar e testar em Android real (desempenho, toque, `rename` do save).
- Continuar o balanceamento (seção 9) com mais partidas e com pessoas: dano às estruturas, rendimento dos postos, ETA das naves, limites de rodadas dos modos e tetos da campanha.
- Validar se o horizonte da prévia de 2,5 s, com a dispersão, deixa a mira legível e desafiadora.
- Interpolação visual de trilhas de projétil após pular a animação (é cosmético).
- Localização por arquivos de tradução (hoje há uma tabela pt-BR em `scripts/presentation/common/loc.gd`).

### 11.1 O que ainda falta do planejamento (por documento e fase)

| Documento | Feito | Falta |
|---|---|---|
| SISTEMA_DE_COMBATE | P0, P1, dispersão, arsenal ampliado (§10.3) e P2 (§10.4: satélite de reconhecimento, plataforma de defesa orbital, minas, iscas, blindagem reativa, campo de dispersão e reparador automático) e gravitacionais avançadas (§10.5: poço de singularidade, canhão repulsor e lente gravitacional) | P3: frotas e escoltas. Raio contínuo, canhão ricochete, carga nuclear, bomba de proximidade autônoma, âncora e maré gravitacionais e escudo direcional |
| NAVES_FROTAS_E_GUERRA_ORBITAL | P0 (sonda e extrator), P1 (corveta, cargueiro e mina orbital, §10.4) e fragata e interceptador em posição (§10.5) | Ordens de frota (escolta, retirada). P2: combate de frota com detecção, salvas e relatório. P3: rotas, manutenção e bloqueio |
| FISICA_PLANETARIA | P0–P2; P3 parcial (slots e crateras) | Tipos de terreno por slot e compatibilidade de estruturas |
| DINAMICA_ORBITAL_E_CORPOS_MENORES | P0, P1, P2 parcial (extração e disputa), transporte de carga (cargueiro) e cometa como massa em trânsito | P3: órbitas elípticas, inclinações, aproximações e perturbações |
| ECONOMIA_E_PROGRESSAO | P0, P1 e P2 (25 tecnologias de nível 1–4 nos quatro ramos, pesquisa pausável com progresso guardado) | P3: logística, manutenção e abastecimento. P4: economia de sistemas |
| EVENTOS_DINAMICOS | P0, P1, atividade estelar e P2 parcial (anomalia gravitacional e cometa no simulador) | Perturbação orbital e cadeias de eventos. P3: crise de fronteira, piratas, mobilização e conferência de paz |
| DIPLOMACIA_ESPIONAGEM_E_POLITICA | P0 (trégua, guerra e histórico), P1 parcial (comércio de recursos, também com vários participantes) e P2 parcial (alianças com vitória conjunta, §10.5) | Contratos e passagem; memória diplomática. P3: espionagem (infiltração, sabotagem, contraespionagem) |
| CONDICOES_DE_VITORIA_E_MODOS | P0, P1, P2 (controle), todos contra todos com até 5 participantes, domínio econômico, sobrevivência contra coalizão e vitória de aliança | P3: guerra de sistemas (vários planetas por lado). P4: vitória diplomática |
| CAMPANHA_MISSOES_E_NARRATIVA | P0, P1 e P2 (6 missões, escolha exclusiva entre duas rotas finais com epílogos próprios e validação do grafo) | Território e frotas persistentes. P3: facções persistentes |
| GERACAO_PROCEDURAL_E_SIMULACAO | Arena de um sistema reproduzível | Mapa de vários sistemas com conectividade, distribuição territorial, simulação estratégica agregada, diretor de eventos e missões emergentes |
| IA_E_FACOES | 3 dificuldades e 10 arquétipos | Personalidades e memória diplomática, IA de frota e planejamento de longo prazo |
| Plataforma | **Multijogador local (hotseat)**: 2 jogadores humanos no mesmo aparelho, com tela de passagem entre os turnos |
