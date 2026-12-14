# ASTRAL FRONT

Jogo original de estratégia espacial e artilharia orbital, planejado para Android em orientação horizontal. O repositório contém a documentação de design e a **primeira fatia vertical jogável** em Godot 4.5.1: duelo entre dois planetas contra uma IA local, em vista 3D ¾, com escolha do arquétipo planetário antes da partida.

![Fatia vertical](docs/img/fatia_vertical_partida.png)

## Estado atual

- **Implementado (fatia vertical):** projeto Godot executável (renderer Mobile, paisagem); conteúdo em Resources validados; estrela e dois planetas em órbitas circulares analíticas; RK4 de passo fixo com gravidade somada e colisão contínua; projéteis persistentes entre turnos; vista 3D em perspectiva ¾ com câmera orbitável; seleção entre 6 arquétipos planetários (bônus/limitação aditivos, estrutura exclusiva com habilidade, estruturas iniciais — nem todos começam com arma); 5 armas instaladas por estruturas (canhão cinético, canhão pesado, foguete, míssil guiado, laser de pulso); antiaéreo que intercepta foguetes/mísseis; 20 estruturas e reciclagem; Energia/Metal/Cristal/Dados; 8 tecnologias em 4 ramos; eventos dinâmicos com aviso; escudo/núcleo, reparo, rendição, vitória/empate/limite de rodadas; IA por utilidade guiada pelo arquétipo; save local versionado com SHA-256 e backup; 64 testes automatizados headless. Detalhes e decisões em [Implementação da Fatia Vertical](docs/IMPLEMENTACAO_FATIA_VERTICAL.md).
- **Ainda não validado:** execução em aparelho Android real (a exportação exige SDK e templates instalados localmente) e balanceamento por partidas de teste.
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
5. Android: instale os export templates e o Android SDK no editor e use o preset **Android** em `export_presets.cfg`.

**Controles:** em *Nova partida*, escolha o arquétipo do seu planeta (e o da IA, ou deixe aleatório). Se começar sem arma, construa uma na aba **Construir**. Com uma arma selecionada na aba **Ações**, arraste a partir do seu planeta (anel verde) para definir direção e potência, ou use os controles deslizantes. A linha tracejada mostra a prévia até o horizonte do cenário; confirme com **DISPARAR**. Câmera: arraste em área vazia para mover, pinça ou roda do mouse para zoom, dois dedos girando (ou botão direito do mouse) para orbitar. Os botões *Gira/Alto/Baixo/¾* ficam na aba Ações.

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
2. Partidas de teste para calibrar os parâmetros provisórios do cenário (dano, núcleo, horizonte da prévia, velocidades).
3. Validar o equilíbrio das 6 especializações e das 5 armas; depois, dano localizado em estruturas e luas/asteroides com função tática.

## Princípio de escopo

O ASTRAL FRONT está sendo planejado como um jogo espacial complexo. A implementação será dividida em módulos por dependência e risco técnico, mas isso não significa abandonar ou remover exploração, colonização, economia sistêmica, frotas, diplomacia, campanha, geração procedural ou outros sistemas documentados. Roadmaps definem ordem de construção, não limites permanentes do jogo.
