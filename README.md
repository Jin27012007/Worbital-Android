# ASTRAL FRONT

Jogo original de estratégia espacial e artilharia orbital 3D, planejado para Android em orientação horizontal. O projeto está atualmente na fase de **design e planejamento**: ainda não contém uma implementação jogável em Godot.

## Estado atual

- Visão do jogo e escopo conceitual documentados.
- Sistemas de física planetária, dinâmica orbital, combate, economia, frotas, IA, diplomacia, eventos, campanha e geração procedural especificados.
- Contratos técnicos centrais consolidados para escala física, trajetórias, colisões, defesa, vitória e IA.
- Arquitetura técnica planejada e contratos operacionais consolidados para turnos, comandos, eventos, determinismo e saves.
- Nenhum sistema descrito nos documentos deve ser entendido como já implementado.

## Por onde começar

1. [Auditoria Geral](docs/AUDITORIA_GERAL.md) — estado real, riscos, inconsistências e roadmap recomendado.
2. [Conceito Base](docs/CONCEITO_BASE.md) — visão, pilares, loop de jogo e escopo.
3. [Especificações Técnicas Centrais](docs/ESPECIFICACOES_TECNICAS_CENTRAIS.md) — contratos aprovados para escala física, trajetória, colisão, escudos, reparo, vitória/empate e IA.
4. [Arquitetura Técnica](docs/ARQUITETURA_TECNICA.md) — organização dos módulos, camadas, dependências, dados, relógios, IA e estrutura Godot.
5. [Contratos Operacionais](docs/CONTRATOS_OPERACIONAIS.md) — ordem de turnos, fases, comandos, eventos, atomicidade, simultaneidade, saves e recuperação.
6. [Sistema de Combate](docs/SISTEMA_DE_COMBATE.md) — turnos, mira, trajetória, dano e resolução.
7. [Física Planetária](docs/FISICA_PLANETARIA.md) — propriedades e efeitos dos planetas.
8. [Dinâmica Orbital e Corpos Menores](docs/DINAMICA_ORBITAL_E_CORPOS_MENORES.md) — órbitas, luas, asteroides e navegação.
9. [Economia e Progressão](docs/ECONOMIA_E_PROGRESSAO.md) — recursos, estruturas, pesquisa e logística.
10. [Naves, Frotas e Guerra Orbital](docs/NAVES_FROTAS_E_GUERRA_ORBITAL.md) — unidades, frotas e operações.
11. [IA e Facções](docs/IA_E_FACOES.md) — decisões estratégicas e personalidades.
12. [Condições de Vitória e Modos](docs/CONDICOES_DE_VITORIA_E_MODOS.md) — objetivos e encerramento de partidas.
13. [Diplomacia, Espionagem e Política](docs/DIPLOMACIA_ESPIONAGEM_E_POLITICA.md) — relações, tratados e operações clandestinas.
14. [Eventos Dinâmicos](docs/EVENTOS_DINAMICOS.md) — crises e acontecimentos sistêmicos.
15. [Campanha, Missões e Narrativa](docs/CAMPANHA_MISSOES_E_NARRATIVA.md) — estrutura narrativa e consequências.
16. [Geração Procedural e Simulação](docs/GERACAO_PROCEDURAL_E_SIMULACAO.md) — criação e evolução do universo.
17. [Regras Fundamentais e MVP](docs/REGRAS_FUNDAMENTAIS_E_MVP.md) — regras globais e esclarecimento de que MVP é apenas uma etapa de prototipagem, não corte definitivo de escopo.

## Direção técnica planejada

- Motor: Godot 4.
- Linguagem: GDScript tipado.
- Plataforma prioritária: Android.
- Renderização: perfil Mobile como ponto de partida, sujeito a teste.
- Orientação: paisagem.
- Versão exata da engine e compatibilidade mínima serão definidas no início da implementação.

## Próximo marco

Definir o modelo de dados canônico das entidades e dos arquivos de conteúdo; em seguida, criar o projeto Godot executável para validar a primeira fatia integrada: sistema estelar, dois planetas, órbitas determinísticas, canhão cinético, prévia de trajetória, colisão, dano, turnos e condição de vitória.

## Princípio de escopo

O ASTRAL FRONT está sendo planejado como um jogo espacial complexo. A implementação será dividida em módulos por dependência e risco técnico, mas isso não significa abandonar ou remover exploração, colonização, economia sistêmica, frotas, diplomacia, campanha, geração procedural ou outros sistemas documentados. Roadmaps definem ordem de construção, não limites permanentes do jogo.
