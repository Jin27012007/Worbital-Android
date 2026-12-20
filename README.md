# ASTRAL FRONT

Jogo original de estratégia espacial e artilharia orbital, planejado para Android em orientação horizontal. O repositório contém a documentação de design e um **protótipo jogável** em Godot 4.5.1: duelo orbital contra uma IA local em vista 3D de cima. Inclui escolha do arquétipo planetário, luas e asteroides disputáveis, naves, três modos de vitória, o modo **Incursão** (um planeta errante sai de uma fenda cósmica em rota de colisão: desvie-o com impactos ou destrua-o), arena procedural e uma campanha curta.

![Protótipo](docs/img/visual_planeta_voxel.png)

## Estado atual

- **Implementado (protótipo):**
  - Projeto Godot executável (renderer Mobile, paisagem) com conteúdo em Resources validados (165 definições).
  - RK4 de passo fixo com gravidade, arrasto atmosférico e colisão contínua; órbitas hierárquicas (luas orbitam planetas).
  - Visual cartoon com cores vivas: planetas, estrela, luas e asteroides em tons chapados com luz em bandas; projéteis 3D distintos por arma e explosões com volume; MSAA 4×.
  - Vista 3D de cima, aproximada nos planetas (desenhados 3,6× maiores que o raio físico, órbitas desenhadas 1,75× mais afastadas e estrela 3,2× maior; a física não muda); arraste para mover, pinça para zoom, **Ver sistema** alterna planetas ↔ sistema inteiro.
  - Planetas em voxel destrutíveis com superfície suave por Marching Cubes e aparência procedural por seed (bioma, cores, continentes, oceanos, gelo, faixas, crateras e nuvens variam a cada partida), crosta, manto e núcleo texturizados (crateras expõem o interior incandescente; o planeta destruído se estilhaça em destroços), céu procedural com nebulosas e faixa galáctica, estrelas com fotosfera e coroa animadas em 5 tipos (amarela, vermelha, branca, laranja e gigante azul).
  - Interface repaginada: botões em volume com variações (principal, perigo, discreto, aba), painéis em vidro, fundo estrelado animado nos menus preparação da partida em três colunas com seletores para o polegar e HUD com DISPARAR fixo no canto do polegar direito, mira no esquerdo, listas em cartões e janelas modais.
  - 10 arquétipos planetários (6 documentados + Gravitacional, Corsária, Cristalina e Sitiante) e 6 planetas com ficha física (composição, atmosfera, gravidade, campo magnético, rotação).
  - Armas instaladas por estruturas (17 armas, incluindo projetor de singularidade e canhão repulsor; 11 munições e ogivas, 6 tipos de dano, salvas, espoleta de proximidade e EMP; dispersão conhecida e reproduzível por seed); dano localizado por slot com estados de estrutura, crateras, obras com tempo e reparo de estruturas.
  - Luas, asteroides e planetoide com postos de extração; sondas e extratores com rota e ETA.
  - Duelo clássico, por pontos, de controle, domínio econômico, sobrevivência contra coalizão de IAs e combate livre (disparos sem custo, sem limite de rodadas, progressão natural), com pontuação pública e objetivos secundários.
  - Turno de ataque em câmera lenta (0,35×, alternável); a IA decide aos poucos, sem congelar a tela.
  - Relógio de 20 minutos em toda partida (menos na sobrevivência): ao zerar, a estrela entra em **fúria solar** (escudos, antiaéreo, iscas e reparo de núcleo desligados, alianças desfeitas, Energia abundante, disparos mais baratos e dano crescente) e força o mata-mata.
  - Contramedidas (iscas, blindagem reativa, campo de dispersão, reparador automático), plataforma de defesa orbital, satélite de reconhecimento, lente gravitacional, corveta, cargueiro, mina orbital, fragata em cerco e interceptador em patrulha.
  - Multijogador local no mesmo aparelho (2 jogadores).
  - 9 eventos dinâmicos (incluindo anomalia gravitacional e cometa que curvam os disparos), trégua, comércio, alianças com vitória conjunta (3+ participantes) e pesquisa pausável.
  - Escaramuça customizável: 1 a 10 inimigos (todos contra todos) e até 16 planetas, com planetas neutros; 12 tipos de planeta sorteáveis.
  - Estrela destrutível: bombardeada até zerar a integridade, vira um buraco negro e as órbitas viram um redemoinho que engole os planetas aos poucos.
  - Arena procedural determinística por seed e campanha de 6 missões com escolha de rota e finais alternativos.
  - IA por utilidade com percepção de ameaças e 3 dificuldades.
  - Save versionado (v3) com SHA-256 e backup; 149 testes automatizados headless.
  - Simuladores de balanceamento IA × IA em lote (`tests/tools/balance.gd` para duelos, `tests/tools/balance_multi.gd` para 3–4 participantes, sobrevivência e combate livre).
  - Detalhes e decisões em [Implementação da Fatia Vertical](docs/IMPLEMENTACAO_FATIA_VERTICAL.md) (§9: balanceamento desta iteração; §10: partida customizada; §10.4: progressão, câmera lenta e sistemas novos; §10.5: fragatas, interceptadores, alianças e armas gravitacionais; §10.6: balanceamento por simulação; §10.7: relógio e fúria solar; §10.8: repaginada visual; §10.13: partidas com até 10 IAs; §10.14: estrela destrutível e buraco negro; §10.15: otimização de desempenho; §10.16: menu por modos, nome do governo e tela de carregamento; §10.17: armas novas de combate e de desvio para a Incursão; §10.18: estilhaços, captura, propulsores, fenda aleatória e Incursão tripla; §10.19: arquétipos Gravitacional, Corsária, Cristalina e Sitiante; §10.20: painel lateral para toque e sonoplastia (sons gerados por `python3 tools/gen_audio.py`); §10.21: moeda única (Energia), interface pelo planeta e qualidade gráfica; §11.1: o que falta do planejamento).
- **Ainda não validado:** execução em aparelho Android real (a exportação exige SDK e templates instalados localmente) e balanceamento com pessoas (as simulações IA × IA estão em §9).
- Visão do jogo e escopo conceitual documentados.
- Sistemas de física planetária, dinâmica orbital, combate, economia, frotas, IA, diplomacia, eventos, campanha e geração procedural especificados.
- Contratos técnicos centrais consolidados para escala física, trajetórias, colisões, defesa, vitória e IA.
- Arquitetura técnica, contratos operacionais, modelo de dados canônico e schemas formais para Resources/validação Godot documentados.
- Sistemas descritos nos documentos e não listados como implementados acima continuam apenas especificados.

## Como executar

1. Instale o [Godot 4.5.1-stable](https://godotengine.org/download/archive/4.5.1-stable/) (versão fixada do projeto).
2. Abra a pasta do repositório no editor e pressione F5, ou rode `godot --path .`.
3. Testes headless: `godot --headless --path . --import` (primeira vez) e depois `godot --headless --path . -s res://tests/run_tests.gd`.
4. Web (versão provisória): com os export templates do Godot 4.5.1 instalados, rode `GODOT=/caminho/godot tools/build_web.sh`. A saída fica em `export/web/` e pode ser servida por qualquer servidor estático. O build usa o preset **Web** (sem threads, renderer Compatibility), divide o `.wasm` em partes de até 20 MB e grava o `.pck` como JSON, para caber em hosts com limite de tamanho e de tipos de arquivo.
5. Android (APK): com os templates Android do Godot 4.5.1 instalados, um JDK e um SDK com `platform-tools/adb` e `build-tools/<versão>/apksigner` apontado em `export/android/android_sdk_path` nas Editor Settings, rode `GODOT=/caminho/godot tools/build_android.sh`. O APK sai em `export/android/astral_front.apk`. O preset **Android** não usa Gradle, inclui arm64-v8a e armeabi-v7a, roda em paisagem com o renderer Compatibility e não pede permissões. O APK é assinado com a chave do projeto em `keystore/astral_front_release.keystore` (alias e senha `astralfront`). A chave fica no repositório porque o projeto é pessoal; assim toda versão nova instala por cima da anterior sem perder o save. As variáveis `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` e `_PASSWORD` trocam a chave, se preciso.
5. Android: instale os export templates e o Android SDK no editor e use o preset **Android** em `export_presets.cfg`.

**Controles:** no menu principal, escolha a campanha ou um modo de jogo (combate, desafios ou jogo local). Na preparação, dê um nome ao seu governo (ou toque em *Sortear*). Depois, escolha o arquétipo do seu planeta, o das IAs, o mapa (inclusive a arena procedural com seed), o modo, a dificuldade, a quantidade de inimigos e de planetas. Em *Campanha*, escolha uma missão liberada, leia o briefing e escolha entre as doutrinas permitidas. Se começar sem arma, construa uma na aba **Construir**. Na aba **Frota**, com uma Doca orbital, lance sondas e extratores. Na aba **Placar**, acompanhe pontos e objetivos e proponha trégua (não gasta o turno). Na aba **Ações**, o minimapa do seu planeta é uma pizza de 8 setores, um por slot de estrutura. Toque num setor com arma para escolhê-la, depois em **MIRAR**. Com a mira ligada, toque ou arraste na vista para definir direção e potência, ou use os controles deslizantes. A linha tracejada mostra a prévia nominal até o horizonte do cenário, e o cone mostra a dispersão da arma. Dê um **toque duplo** na vista para disparar. A estrela também é alvo: bombardeada até zerar a integridade, ela vira um buraco negro que puxa todos os planetas em espiral. Os botões **−**/**+** ao lado dos sliders ajustam a mira em passos finos (segure para repetir). Câmera fixa de cima: arraste com um dedo em área vazia para mover a vista pelo sistema; use a pinça ou a roda do mouse para aproximar. **Ver sistema**, na barra superior, volta ao enquadramento dos planetas; tocado de novo, mostra o sistema inteiro. O seu planeta tem anel grosso e um triângulo; cada anel usa a cor do participante mostrada no painel (você em verde). Durante o turno de ataque, **Velocidade** alterna câmera lenta e normal, e **Pular animação** encerra a animação. Na aba **Pesquisa**, **Pausar/Retomar** não gasta o turno; na aba **Placar**, as ofertas de comércio também não. Para jogar a dois no mesmo aparelho, escolha **Jogadores: 2** no setup da escaramuça.

## Por onde começar

1. [Implementação da Fatia Vertical](docs/IMPLEMENTACAO_FATIA_VERTICAL.md) — o que existe em código, estrutura do projeto e decisões tomadas na implementação.
2. [Auditoria Geral](docs/AUDITORIA_GERAL.md) — estado real, riscos, inconsistências e roadmap recomendado.
3. [Conceito Base](docs/CONCEITO_BASE.md) — visão, pilares, loop de jogo e escopo.
4. [Especificações Técnicas Centrais](docs/ESPECIFICACOES_TECNICAS_CENTRAIS.md) — contratos aprovados para escala física, trajetória, colisão, escudos, reparo, vitória/empate e IA.
5. [Arquitetura Técnica](docs/ARQUITETURA_TECNICA.md) — organização dos módulos, camadas, dependências, dados, relógios, IA e estrutura Godot.
6. [Contratos Operacionais](docs/CONTRATOS_OPERACIONAIS.md) — ordem de turnos, fases, comandos, eventos, atomicidade, simultaneidade, saves e recuperação.
7. [Modelo de Dados Canônico](docs/MODELO_DE_DADOS_CANONICO.md) — IDs, entidades, relações, unidades, definições, instâncias e organização dos dados.
8. [Schemas Formais e Resources Godot](docs/SCHEMAS_E_RESOURCES.md) — tipos, campos obrigatórios, invariantes, Resources, classes de estado, validação e serialização.
9. [Sistema de Combate](docs/SISTEMA_DE_COMBATE.md) — turnos, mira, trajetória, dano e resolução.
10. [Física Planetária](docs/FISICA_PLANETARIA.md) — propriedades e efeitos dos planetas.
11. [Dinâmica Orbital e Corpos Menores](docs/DINAMICA_ORBITAL_E_CORPOS_MENORES.md) — órbitas, luas, asteroides e navegação.
12. [Economia e Progressão](docs/ECONOMIA_E_PROGRESSAO.md) — recursos, estruturas, pesquisa e logística.
13. [Naves, Frotas e Guerra Orbital](docs/NAVES_FROTAS_E_GUERRA_ORBITAL.md) — unidades, frotas e operações.
14. [IA e Facções](docs/IA_E_FACOES.md) — decisões estratégicas e personalidades.
15. [Condições de Vitória e Modos](docs/CONDICOES_DE_VITORIA_E_MODOS.md) — objetivos e encerramento de partidas.
16. [Diplomacia, Espionagem e Política](docs/DIPLOMACIA_ESPIONAGEM_E_POLITICA.md) — relações, tratados e operações clandestinas.
17. [Eventos Dinâmicos](docs/EVENTOS_DINAMICOS.md) — crises e acontecimentos sistêmicos.
18. [Campanha, Missões e Narrativa](docs/CAMPANHA_MISSOES_E_NARRATIVA.md) — estrutura narrativa e consequências.
19. [Geração Procedural e Simulação](docs/GERACAO_PROCEDURAL_E_SIMULACAO.md) — criação e evolução do universo.
20. [Regras Fundamentais e MVP](docs/REGRAS_FUNDAMENTAIS_E_MVP.md) — regras globais e esclarecimento de que MVP é apenas uma etapa de prototipagem, não corte definitivo de escopo.

## Direção técnica planejada

- Motor: Godot 4.5.1-stable (fixado).
- Linguagem: GDScript tipado.
- Plataforma prioritária: Android.
- Renderização: perfil Mobile como ponto de partida, sujeito a teste.
- Orientação: paisagem.
- Aparelho Android mínimo ainda será definido por teste em dispositivo real.

## Próximo marco

1. Exportar e testar em aparelho Android de referência (desempenho, toque, gravação de save com rename).
2. Partidas de teste para calibrar os parâmetros provisórios: dano, núcleo, horizonte da prévia, rendimento dos postos, ETA das naves, limites dos modos e tetos da campanha.
3. Validar o equilíbrio das 6 especializações, 15 armas, 11 munições e das contramedidas; depois, combate entre frotas, alianças e espionagem.

## Princípio de escopo

O ASTRAL FRONT está sendo planejado como um jogo espacial complexo. A implementação será dividida em módulos por dependência e risco técnico, mas isso não significa abandonar ou remover exploração, colonização, economia sistêmica, frotas, diplomacia, campanha, geração procedural ou outros sistemas documentados. Roadmaps definem ordem de construção, não limites permanentes do jogo.
