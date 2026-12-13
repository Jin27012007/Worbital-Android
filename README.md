# ASTRAL FRONT

Jogo original de estratégia espacial e artilharia orbital 3D, planejado para Android em orientação horizontal. O projeto está atualmente na fase de **design e planejamento**: ainda não contém uma implementação jogável em Godot.

## Estado atual

- Visão do jogo e escopo conceitual documentados.
- Sistemas de física planetária, dinâmica orbital, combate, economia, frotas, IA, diplomacia, eventos, campanha e geração procedural especificados em documentos.
- Auditoria geral concluída; o próximo marco é consolidar o MVP e iniciar uma prova técnica em Godot 4.
- Nenhum sistema descrito nos documentos deve ser entendido como já implementado.

## Por onde começar

1. [Auditoria Geral](docs/AUDITORIA_GERAL.md) — estado real, riscos, inconsistências e roadmap recomendado.
2. [Conceito Base](docs/CONCEITO_BASE.md) — visão, pilares, loop de jogo e escopo inicial.
3. [Sistema de Combate](docs/SISTEMA_DE_COMBATE.md) — turnos, mira, trajetória, dano e resolução.
4. [Física Planetária](docs/FISICA_PLANETARIA.md) — propriedades e efeitos dos planetas.
5. [Dinâmica Orbital e Corpos Menores](docs/DINAMICA_ORBITAL_E_CORPOS_MENORES.md) — órbitas, luas, asteroides e navegação.
6. [Economia e Progressão](docs/ECONOMIA_E_PROGRESSAO.md) — recursos, estruturas, pesquisa e logística.
7. [Naves, Frotas e Guerra Orbital](docs/NAVES_FROTAS_E_GUERRA_ORBITAL.md) — unidades, frotas e operações.
8. [IA e Facções](docs/IA_E_FACOES.md) — decisões estratégicas e personalidades.
9. [Condições de Vitória e Modos](docs/CONDICOES_DE_VITORIA_E_MODOS.md) — objetivos e encerramento de partidas.
10. [Diplomacia, Espionagem e Política](docs/DIPLOMACIA_ESPIONAGEM_E_POLITICA.md) — relações, tratados e operações clandestinas.
11. [Eventos Dinâmicos](docs/EVENTOS_DINAMICOS.md) — crises e acontecimentos sistêmicos.
12. [Campanha, Missões e Narrativa](docs/CAMPANHA_MISSOES_E_NARRATIVA.md) — estrutura narrativa e consequências.
13. [Geração Procedural e Simulação](docs/GERACAO_PROCEDURAL_E_SIMULACAO.md) — criação e evolução do universo.

## Direção técnica planejada

- Motor: Godot 4.
- Linguagem: GDScript.
- Plataforma prioritária: Android.
- Renderização: perfil Mobile.
- Orientação: paisagem.
- Nome ASTRAL FRONT e decisões de escopo ainda são provisórios.

## Próximo marco

Fechar uma especificação única do MVP e construir uma fatia vertical: um sistema estelar, dois planetas, órbitas circulares determinísticas, um canhão cinético, prévia de trajetória, colisão, dano, turnos e condição de vitória. O objetivo é validar o núcleo no Android antes de implementar os sistemas estratégicos de maior escala.

## Princípio de escopo

Os documentos descrevem a visão de longo prazo. Roadmaps locais de módulos não significam que todos os sistemas devam ser implementados no primeiro protótipo. A [Auditoria Geral](docs/AUDITORIA_GERAL.md) define a ordem recomendada e as dependências.

- [Especificações Técnicas Centrais](docs/ESPECIFICACOES_TECNICAS_CENTRAIS.md) — escala física, trajetórias, colisões, escudos, reparos, vitória/empate e IA.
