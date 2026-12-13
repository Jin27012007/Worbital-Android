# ASTRAL FRONT — Auditoria Geral do Projeto

> Auditoria documental do repositório `Jin27012007/Worbital-Android`, branch `main`. Verificação realizada em 13/12/2026. Escopo: estrutura do repositório, consistência entre documentos, escopo do MVP, dependências, riscos técnicos e prontidão para implementação. Esta auditoria não é uma validação de código ou de desempenho: o repositório ainda não contém uma implementação executável.

## 1. Resultado executivo

**Estado geral: planejamento conceitual avançado, mas ainda não pronto para iniciar a implementação completa.**

O repositório contém um README mínimo e onze documentos de design. Não foram encontrados `project.godot`, cenas, scripts GDScript, assets, testes automatizados ou configuração de exportação Android. Portanto, não existe ainda um protótipo funcional para auditar em execução.

O material descreve uma visão consistente em vários pilares — combate por turnos, leitura orbital, economia, física simplificada, facções, diplomacia, eventos e geração procedural — mas o escopo cresceu mais rápido que a definição de uma primeira versão executável. Há regras repetidas em documentos diferentes, fases P0 que competem entre si e decisões fundamentais ainda sem contrato técnico comum.

**Conclusão:** não recomendo começar implementando todos os sistemas documentados. Recomendo primeiro consolidar as regras transversais e construir uma fatia vertical pequena: um sistema estelar, dois planetas, uma estrela, órbitas circulares, um canhão, trajetória determinística, uma ação por turno, dano, vitória e salvamento local.

## 2. Inventário verificado

| Área | Estado encontrado |
|---|---|
| README | Existe, mas contém apenas o título do repositório |
| Conceito Base | Documento extenso de visão, economia, arsenal, MVP e roadmap |
| Física Planetária | Especificação de propriedades, superfície, estruturas e estrelas |
| Dinâmica Orbital | Órbitas, luas, corpos menores e navegação |
| Sistema de Combate | Combate planetário, orbital e entre frotas |
| Naves e Frotas | Classes, movimento, logística, ocupação e guerra orbital |
| Economia e Progressão | Recursos, produção, pesquisa, comércio e manutenção |
| IA e Facções | Arquitetura de decisão, doutrinas e personalidades |
| Condições de Vitória | Modos e rotas de encerramento |
| Diplomacia e Espionagem | Relações, tratados, coalizões e operações clandestinas |
| Eventos Dinâmicos | Crises e acontecimentos sistêmicos |
| Campanha e Narrativa | Missões, consequências e progressão narrativa |
| Geração Procedural | Geração do universo, simulação e missões emergentes |

A árvore atual não contém implementação Godot. Os links Markdown entre os documentos foram verificados e não foram encontrados destinos locais inexistentes.

## 3. Achados críticos

### C-01 — Não existe uma base executável

**Evidência:** a raiz contém apenas `README.md` e `docs/`. Não há projeto Godot, cena inicial, scripts, assets ou pipeline Android.

**Impacto:** não é possível validar desempenho, controles, física, legibilidade, tempo de turno, estabilidade ou salvamento. Os números e modelos permanecem hipóteses de design.

**Correção necessária:** criar um projeto Godot 4 mínimo, fixar a versão-alvo do motor e renderer, definir estrutura de pastas e estabelecer uma cena inicial vazia executável em Android antes de ampliar o escopo.

### C-02 — O MVP não está consolidado em um único contrato

**Evidência:** Conceito Base define duelo 1 contra 1, dois planetas, órbitas circulares, uma ação principal e canhão cinético como primeiro protótipo. Sistema de Combate define P0 semelhante, mas Dinâmica Orbital, Naves e Frotas, Física Planetária, Geração Procedural, Eventos, Campanha e Economia também descrevem seus próprios P0.

**Impacto:** várias equipes ou etapas poderiam interpretar P0 como prioridade simultânea. Isso coloca geração de galáxia, naves, eventos, campanha e diplomacia na frente do primeiro combate funcional.

**Correção necessária:** adotar um único roadmap mestre com três classificações:
- **MVP jogável:** apenas o duelo planetário mínimo.
- **Primeira expansão:** economia básica, mais armas, estruturas e mapas.
- **Jogo completo:** frotas, múltiplos sistemas, facções autônomas, diplomacia, eventos globais, campanha e universo procedural.

P0 de documentos especializados deve significar pré-requisito local daquele módulo, não autorização para implementar todos os módulos no MVP.

### C-03 — O modelo global de tempo ainda não foi definido

**Evidência:** documentos usam turno, rodada, ciclo econômico, passo fixo, etapa operacional e ciclo estratégico. O combate diz que cada lado recebe uma ação principal e que o tempo orbital avança depois das ações dos lados. O Conceito Base atualiza recursos no início da rodada. Eventos e simulação procedural usam ciclos próprios.

**Impacto:** sem uma regra comum, economia pode produzir recursos em frequência diferente da esperada, órbitas podem avançar em momentos ambíguos e eventos podem ocorrer antes ou depois da ação errada.

**Correção necessária:** definir um relógio de jogo autoritativo. Para o MVP, usar a sequência:
1. início da rodada: atualizar recursos, recargas e efeitos cuja duração terminou;
2. jogador A executa uma ação;
3. jogador B executa uma ação;
4. resolver projéteis e efeitos até o estado final determinístico;
5. avançar o tempo orbital uma vez;
6. atualizar condições de vitória e fim de partida;
7. iniciar a próxima rodada e produzir recursos.

A sequência final precisa ser escolhida e escrita uma única vez. Se a produção ocorrer antes das ações, isso deve ser consistente em todos os modos. O passo físico fixo deve ser interno à resolução, não uma unidade de turno.

## 4. Achados de alta prioridade

### A-01 — Fontes de verdade duplicadas

**Evidência:** Conceito Base contém economia detalhada, fichas de especialização e catálogo de armas; Economia e Progressão e Sistema de Combate também especificam esses sistemas.

**Impacto:** custos, nomes, efeitos ou limites podem divergir quando um documento for atualizado sem o outro.

**Correção necessária:** definir propriedade documental:
- Conceito Base: visão, pilares, loop, escopo, controles e decisões de produto.
- Economia e Progressão: única fonte para recursos, estruturas econômicas, custos, produção e pesquisa.
- Sistema de Combate: única fonte para armas, dano, turnos e resolução tática.
- Física Planetária: propriedades e efeitos planetários.
- Dinâmica Orbital: órbitas e corpos menores.
- Documentos de IA, diplomacia, eventos, campanha e geração: seus respectivos sistemas.

No Conceito Base, manter resumos e links, não tabelas completas que precisem ser sincronizadas. Remover ou marcar explicitamente catálogos duplicados em uma revisão posterior.

### A-02 — Escalas de combate sem fronteira operacional suficiente

**Evidência:** Sistema de Combate cobre combate planetário, orbital e entre frotas; Naves e Frotas detalha ordens e resolução; Dinâmica Orbital também cobre navegação e linhas de ataque.

**Impacto:** ainda não está claro quando uma unidade passa de movimento estratégico para combate tático, qual tela resolve a batalha, quanto tempo passa, como se escolhem alvos e como a vitória tática altera o estado estratégico.

**Correção necessária:** especificar um contrato de transição:
- mapa estratégico determina localização, rota, ETA e contatos;
- encontro hostil gera uma instância de combate;
- combate resolve com regras próprias e estado inicial congelado;
- relatório devolve perdas, danos, posição, capturas e tempo decorrido ao mapa estratégico.

Esse contrato pertence a uma fase posterior ao MVP, mas precisa ser definido antes de implementar frotas.

### A-03 — Modelo orbital e modelo de projéteis precisam de um contrato matemático

**Evidência:** Conceito Base prevê órbitas circulares controladas e integração numérica de passo fixo para projéteis; Dinâmica Orbital prevê estrela dominante e ausência de N-body contínuo; Física Planetária separa gravidade local da gravidade em escala de sistema.

**Impacto:** os princípios são compatíveis, mas faltam unidades, escala, integrador, limites de passo, critérios de colisão, transição entre gravidade estelar e planetária e precisão numérica exigida.

**Correção necessária:** antes do protótipo físico, escolher unidades internas consistentes, sistema de coordenadas, modelo gravitacional, passo fixo, método de integração, tolerância de colisão e regra de aproximação à superfície. A prévia e a simulação real devem chamar a mesma função de resolução.

### A-04 — Roadmaps locais não formam uma sequência global

**Evidência:** os documentos têm fases P0–P6 independentes. P0 de naves já prevê nave de reconhecimento entre pontos orbitais; P0 procedural prevê geração de mapa de sistemas; P0 de campanha prevê estado de campanha; P0 de eventos prevê histórico de eventos.

**Impacto:** a ordem aparente incentiva começar subsistemas que dependem de combate, dados, salvamento e interface ainda inexistentes.

**Correção necessária:** criar roadmap mestre ordenado por dependência e exigir critérios de aceitação transversais. A sequência recomendada está na seção 7.

### A-05 — Salvamento é descrito em vários níveis, mas falta um contrato único

**Evidência:** campanha, eventos e geração procedural descrevem seus próprios dados, seeds, históricos e versões de esquema.

**Impacto:** risco de salvar o mesmo fato em sistemas diferentes, duplicar recompensas após carregar, ou regenerar entidades que já mudaram.

**Correção necessária:** definir um modelo autoritativo de estado, identificadores estáveis, versão de esquema, migração, gravação atômica e política de recuperação. A seed reconstrói apenas a configuração inicial; o estado salvo representa todas as mudanças posteriores.

### A-06 — Regras de vitória e estado de partida podem competir

**Evidência:** Condições de Vitória lista vitória militar, territorial, econômica, tecnológica, diplomática, sobrevivência, pontuação e missão; Sistema de Combate também trata objetivos e derrota; Campanha usa sucesso, retirada e fracasso operacional.

**Impacto:** uma condição tática pode encerrar uma campanha ou modo que deveria continuar, ou uma vitória econômica/diplomática pode não ter critérios computáveis.

**Correção necessária:** separar:
- resultado de encontro tático;
- resultado de partida competitiva;
- resultado de missão;
- estado de campanha.

Cada modo deve declarar quais condições estão habilitadas, prioridade de avaliação, desempate e se o resultado encerra apenas a operação ou toda a campanha.

## 5. Achados médios e lacunas

### M-01 — População aparece sem sistema proprietário

População é citada em evacuação, facções e campanha, mas não há um documento que defina demografia, consumo, capacidade, migração, perdas, representação ou custo computacional. Não deve virar simulação individual no início. Se for necessária, começar como valor agregado por colônia e definir seu papel antes de criar missões que dependam dela.

### M-02 — A geração procedural ainda não tem orçamento de conteúdo

O documento define sistemas, corpos, facções, eventos e missões, mas deixa quantidade máxima de sistemas, facções, corpos ativos e eventos simultâneos para prototipagem. Isso é correto como decisão pendente, mas impede afirmar que a geração está dimensionada para Android.

**Ação:** criar protótipo de benchmark com poucos sistemas e aumentar a escala por medição, não por estimativa intuitiva.

### M-03 — A simulação independente precisa de regras de abstração mensuráveis

A ideia de simular regiões distantes por economia agregada e combate resumido é adequada. Ainda faltam critérios de quando uma região passa de simulação detalhada para abstrata, como preservar determinismo e como impedir que o resultado abstrato contradiga a simulação tática.

**Ação:** definir estado mínimo por sistema e regras de conversão entre estado abstrato e estado detalhado.

### M-04 — Espionagem, política interna e população ampliam muito o escopo

Diplomacia e espionagem estão descritas em profundidade, mas política interna é explicitamente futura e depende de sistemas de população e administração ainda não definidos.

**Ação:** manter política interna, revoltas, população detalhada e sabotagem avançada fora da primeira versão. Implementar primeiro contato, relação, proposta, tratado simples e quebra de tratado.

### M-05 — Catálogo de armas e estruturas é maior que a capacidade de validação atual

Há muitas categorias e efeitos. Sem um protótipo de tiro, não há base para equilibrar armas gravitacionais, EMP, nuclear, guiagem, interceptação ou dano localizado.

**Ação:** implementar apenas canhão cinético e depois adicionar uma arma por vez, sempre com contrajogo e teste de legibilidade.

### M-06 — O README não funciona como porta de entrada

O README atual contém apenas o título do repositório.

**Ação:** substituir por uma apresentação curta, estado real do projeto, índice de documentos, escopo do MVP e aviso de que ainda é planejamento.

## 6. O que está consistente e deve ser preservado

- O foco em Android horizontal e interface legível por toque.
- A decisão de usar órbitas controladas no primeiro protótipo, em vez de N-body contínuo.
- A exigência de prévia de mira usar o mesmo cálculo da resolução real.
- A preferência por IA baseada em regras e planejamento determinístico, sem dependência de serviços externos.
- A distinção entre seed de geração e estado persistente da campanha.
- Eventos com causa, sinal, janela de reação e consequência, em vez de punições arbitrárias.
- A ideia de campanha híbrida: marcos roteirizados e conteúdo secundário variável.
- O princípio de que facções respeitam custos, tempo, logística e limites de conhecimento.
- O uso de dados agregados para simulação distante, reduzindo custo no Android.

Essas decisões formam uma base coerente. O problema não é a direção geral, mas a falta de contratos transversais e a quantidade de sistemas que ainda não foram reduzidos a um MVP verificável.

## 7. Roadmap mestre recomendado

A ordem abaixo substitui a interpretação de que todos os P0 locais devem ser feitos ao mesmo tempo.

### Etapa 0 — Fechamento de regras
- definir relógio de jogo e sequência exata de turno;
- congelar escopo do MVP;
- estabelecer unidades, coordenadas e modelo físico;
- escolher fonte de verdade de cada dado;
- definir estrutura inicial de salvamento;
- registrar decisões e parâmetros provisórios em um único local.

**Saída obrigatória:** especificação curta do MVP sem contradições.

### Etapa 1 — Projeto Godot executável
- criar projeto Godot 4 e cena inicial;
- configurar renderer Mobile e orientação horizontal;
- testar execução em aparelho Android;
- criar estrutura de pastas, autoloads mínimos e logging;
- configurar exportação de desenvolvimento.

**Saída obrigatória:** aplicativo vazio abre e mantém desempenho estável no dispositivo-alvo.

### Etapa 2 — Sistema orbital mínimo
- estrela e dois planetas;
- órbitas circulares e coplanares;
- avanço orbital determinístico por rodada;
- câmera estratégica e seleção por toque;
- escala visual e coordenadas internas documentadas.

**Saída obrigatória:** sistema pode avançar centenas de rodadas sem divergência ou instabilidade.

### Etapa 3 — Combate vertical
- um canhão cinético;
- mira por ângulo e potência;
- prévia de trajetória;
- gravidade definida e colisão;
- escudo, integridade e derrota por núcleo;
- turnos alternados com uma ação principal.

**Saída obrigatória:** partida completa de início a vitória, sem recursos ou armas não implementados aparecendo na interface.

### Etapa 4 — Economia mínima e estruturas
- Energia e Metal primeiro;
- produção e consumo com ordem de atualização definida;
- reator, mina e reparo;
- limites de armazenamento e slots;
- interface de custos e previsão.

Cristal e Dados científicos entram quando uma tecnologia ou arma realmente exigir esses recursos.

### Etapa 5 — Persistência e qualidade
- salvar e carregar partida;
- versão de esquema;
- recuperação de arquivo;
- testes de determinismo;
- testes de turnos longos;
- telemetria de desempenho.

### Etapa 6 — Expansão do combate
- armas adicionais;
- defesa e interceptação;
- dano localizado;
- atmosfera e propriedades planetárias que tenham impacto comprovado;
- luas e asteroides com função tática.

### Etapa 7 — Estratégia sistêmica
- mapa de vários sistemas;
- geração procedural reproduzível;
- recursos regionais e rotas;
- naves básicas e logística;
- facções com economia agregada.

### Etapa 8 — Mundo vivo
- IA estratégica completa;
- diplomacia básica;
- eventos dinâmicos;
- simulação fora de cena;
- descoberta e inteligência parcial.

### Etapa 9 — Campanha e sistemas avançados
- missões e consequências;
- diretor de missões;
- espionagem;
- alianças e coalizões;
- política interna, população agregada e finais;
- multiplayer apenas depois da estabilidade individual.

## 8. Decisões que precisam ser fechadas antes de codificar o núcleo

1. O tempo orbital avança após cada jogador agir ou apenas após os dois jogadores concluírem a rodada?
2. Recursos são gerados no início ou no fim da rodada?
3. O disparo resolve imediatamente ou o projétil continua avançando enquanto o turno fica suspenso?
4. A ação principal inclui construir, pesquisar e reparar, ou essas ações possuem orçamento separado?
5. O MVP tem apenas dois planetas ou permite luas e asteroides já no primeiro teste?
6. O dano no MVP atinge estruturas individualmente ou apenas escudo e núcleo?
7. A gravidade do primeiro protótipo considera somente a estrela durante o voo e o planeta perto da superfície, ou usa outro modelo simplificado?
8. Qual é a versão exata do Godot e quais aparelhos Android mínimos serão suportados?
9. O primeiro protótipo será exclusivamente local contra outro jogador ou já terá IA?
10. O salvamento do MVP registra apenas partida e seed ou também configurações de cenário?

Não é necessário decidir agora todos os detalhes do jogo completo. Essas dez decisões, porém, afetam a arquitetura e devem ser resolvidas antes de escrever o núcleo.

## 9. Critério para considerar o planejamento pronto

O planejamento estará pronto para implementação inicial quando:
- existir uma especificação de MVP curta e única;
- não houver contradição entre relógio, turnos, economia e simulação;
- cada sistema tiver uma fonte de verdade;
- os dados mínimos e identificadores estiverem definidos;
- o modelo orbital e de projétil estiver especificado em nível suficiente para teste;
- o projeto Godot vazio executar no Android;
- cada etapa tiver critérios objetivos de conclusão;
- os sistemas futuros estiverem explicitamente fora do escopo do MVP.

## 10. Parecer final

O projeto tem uma direção identificável e uma quantidade considerável de planejamento. Entretanto, o volume documental pode criar a falsa impressão de que o jogo está mais próximo de existir do que realmente está. Hoje há uma visão e um conjunto de propostas de sistemas; ainda não há prova técnica de que o núcleo de combate, a câmera, a física ou a interface funcionem juntos em um celular.

A recomendação é interromper temporariamente a expansão de funcionalidades. O próximo trabalho deve ser consolidar o MVP, resolver o relógio global e os contratos de dados, atualizar o README e iniciar uma prova técnica mínima em Godot. Só depois de uma partida completa e reproduzível vale expandir para universo procedural, frotas e campanha.
