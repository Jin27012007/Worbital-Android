# ASTRAL FRONT — Campanha, Missões e Narrativa

> Documento de design para a campanha narrativa e os sistemas de missão. Complementa o conceito-base; não representa funcionalidades já implementadas. Valores de duração, recompensas e limites são parâmetros provisórios para prototipagem.

## 1. Objetivo do sistema

A campanha deve transformar as mecânicas de estratégia espacial em uma jornada com continuidade. O jogador não deve apenas vencer partidas isoladas: suas decisões precisam alterar o estado político, econômico e militar da região, abrir ou fechar oportunidades e influenciar missões futuras.

A campanha combina:
- uma linha narrativa principal, com personagens, facções e conflitos definidos;
- operações com objetivos claros e condições de conclusão variadas;
- escolhas que produzem consequências persistentes;
- liberdade estratégica para resolver problemas por combate, diplomacia, economia, espionagem ou exploração;
- eventos dinâmicos que podem complicar planos sem substituir a narrativa roteirizada.

A campanha não deve exigir que o jogador vença todas as batalhas. Retirada, derrota parcial, perda territorial e acordos desfavoráveis podem manter a história em movimento.

## 2. Premissa narrativa e estrutura macro

A premissa recomendada é uma região estelar que atravessa uma crise de equilíbrio. Uma potência central perde capacidade de coordenar seus sistemas, rotas e aliados. Facções locais disputam autonomia, recursos e segurança, enquanto fenômenos astronômicos e descobertas antigas revelam uma ameaça que ultrapassa rivalidades políticas.

O jogador começa como comandante de uma força relativamente limitada, responsável por um planeta e uma pequena rede operacional. Ao longo da campanha, passa a negociar com facções, estabelecer colônias, administrar crises e decidir que tipo de ordem política surgirá na região.

A premissa é deliberadamente flexível: nomes próprios, protagonistas, identidade visual das facções e explicação definitiva da crise ficam reservados para uma etapa narrativa posterior. Isso evita fixar lore detalhada antes de testar o loop de jogo.

### 2.1 Arcos narrativos

| Arco | Função | Evolução estratégica |
|---|---|---|
| I — Fronteira | Ensinar os sistemas e apresentar o conflito local | Sobrevivência, defesa e primeiras decisões |
| II — Expansão | Apresentar novos sistemas, facções e rotas | Colonização, logística e diplomacia |
| III — Ruptura | Transformar rivalidades em crises regionais | Guerra, espionagem, coalizões e escassez |
| IV — Revelação | Conectar descobertas e eventos astronômicos à ameaça maior | Exploração, pesquisa e preparação |
| V — Desfecho | Resolver o conflito e definir a ordem regional | Vitória militar, política, tecnológica ou de sobrevivência |

Os arcos são uma estrutura de referência, não uma obrigação de cinco capítulos lineares. Uma campanha pode conter capítulos ramificados, operações opcionais e missões emergentes.

## 3. Tipos de missão

A campanha deve alternar objetivos para não transformar toda missão em destruição do planeta inimigo.

| Tipo | Objetivo central | Exemplos de resolução |
|---|---|---|
| Combate | Derrotar ou neutralizar uma força | Destruir, capturar, expulsar ou forçar retirada |
| Defesa | Preservar uma posição durante uma ameaça | Resistir, evacuar ativos ou negociar cessar-fogo |
| Conquista | Controlar um planeta, estação ou rota | Ocupação, tratado, capitulação ou controle temporário |
| Logística | Transportar e manter recursos ou unidades | Entrega completa, entrega parcial ou rota alternativa |
| Exploração | Investigar corpos celestes e sinais | Escanear, recuperar dados, mapear ou abandonar |
| Científica | Completar pesquisa ou conter experimento | Concluir, estabilizar, destruir ou ocultar resultados |
| Diplomática | Obter acordo ou formar coalizão | Negociação, concessão, pressão ou ruptura |
| Espionagem | Obter informação ou interferir em operação | Infiltração, roubo, sabotagem limitada ou contraespionagem |
| Sobrevivência | Enfrentar crise ambiental ou astronômica | Mitigar, evacuar, preservar população ou escapar |
| Operação especial | Cumprir uma combinação de objetivos | Ações coordenadas com limite de tempo ou recursos |

Uma missão pode combinar mais de um tipo, mas deve ter uma identidade principal compreensível.

## 4. Estrutura de uma missão

Toda missão deve definir os seguintes elementos:

1. **Contexto:** situação política, militar, científica ou ambiental.
2. **Briefing:** o que o jogador sabe, quem solicita a operação e por quê.
3. **Estado inicial:** sistemas, planetas, frotas, recursos, relações e eventos ativos.
4. **Objetivo principal:** condição que representa o propósito central.
5. **Objetivos secundários:** resultados opcionais que concedem vantagens ou reduzem riscos futuros.
6. **Restrições:** limite de turnos, orçamento, unidades, danos permitidos ou regras especiais.
7. **Informação incompleta:** incertezas legítimas que podem ser reduzidas com sensores e reconhecimento.
8. **Condições de encerramento:** sucesso, sucesso parcial, retirada, fracasso ou resolução alternativa.
9. **Consequências:** alterações persistentes no estado da campanha.
10. **Relatório:** resumo do que ocorreu, custos, perdas, recompensas e mudanças de relação.

A interface deve separar fatos conhecidos, estimativas e informações desconhecidas. Não apresentar como certeza uma informação que o jogador ainda não obteve.

## 5. Objetivos e critérios de conclusão

### 5.1 Objetivo principal

Cada missão deve possuir pelo menos uma condição principal objetiva e verificável. Exemplos:
- manter um planeta sob controle até o fim de uma janela de crise;
- retirar uma frota específica de uma zona de risco;
- obter dados de uma anomalia e retornar com a sonda;
- interromper o bloqueio de uma rota;
- estabelecer um tratado com condições mínimas;
- impedir que uma instalação crítica seja destruída.

### 5.2 Objetivos secundários

Objetivos secundários devem ampliar as opções futuras, não ser apenas tarefas decorativas. Exemplos:
- preservar uma nave de reconhecimento para a próxima operação;
- evitar danos a uma colônia civil;
- recuperar destroços antes que sejam perdidos;
- concluir a missão sem romper um tratado;
- descobrir uma rota alternativa;
- capturar uma instalação intacta em vez de destruí-la.

Recompensas possíveis: recursos, dados científicos, reputação, confiança, acesso a rotas, informações, unidades sobreviventes ou redução de dificuldade em uma missão futura.

### 5.3 Objetivos ocultos

Objetivos ocultos são opcionais e devem ser justos. Podem surgir de pistas no briefing, diálogos, reconhecimento ou observação de comportamento. Não podem exigir conhecimento que o jogador não tem como obter.

Exemplos:
- identificar o verdadeiro patrocinador de um ataque;
- descobrir que uma facção está desviando suprimentos;
- preservar um artefato sem revelar sua existência;
- comprovar que uma crise foi deliberadamente provocada.

O jogo deve registrar se o objetivo foi descoberto, cumprido ou perdido. Não penalizar o jogador por não encontrar um segredo sem pistas suficientes.

## 6. Consequências persistentes

O elemento central da campanha é um estado persistente que conecta missões. A conclusão de uma operação atualiza variáveis que alteram missões disponíveis, condições iniciais, relações e finais.

### 6.1 Categorias persistentes

| Categoria | Exemplos de estado | Efeito em missões futuras |
|---|---|---|
| Território | Planetas controlados, ocupados, perdidos ou independentes | Rotas, bases, fronteiras e locais disponíveis |
| Economia | Reservas, produção, dívida, infraestrutura danificada | Orçamento inicial, manutenção e capacidade industrial |
| Forças | Naves sobreviventes, danos, experiência e perdas | Composição e disponibilidade de frota |
| Tecnologia | Pesquisas concluídas, dados e projetos recuperados | Equipamentos e opções de missão |
| Diplomacia | Confiança, tratados, reputação e rivalidades | Apoio, acesso, sanções e hostilidade |
| Inteligência | Informações confirmadas, hipóteses e operações descobertas | Briefings, emboscadas e opções de negociação |
| Crise | Eventos ativos, mitigação e danos acumulados | Pressão ambiental, econômica e política |
| Narrativa | Escolhas, personagens apoiados e evidências | Diálogos, alianças, missões e finais |

### 6.2 Princípios de consequência

- Uma escolha importante deve produzir um efeito identificável, mesmo que só apareça mais tarde.
- Consequências não precisam ser sempre recompensas ou punições: uma decisão pode abrir uma vantagem e criar um custo em outra área.
- Evitar estados invisíveis que mudem o resultado sem explicação.
- Não tornar uma campanha irrecuperável por uma única decisão comum.
- Consequências irreversíveis devem ser sinalizadas quando o personagem tiver informação suficiente para perceber o risco.
- O jogo deve preservar a causalidade: registrar qual decisão ou evento originou cada mudança relevante.

### 6.3 Exemplos de cadeias de consequência

**Apoiar uma facção menor:** ela fornece acesso a uma rota e informações, mas uma potência rival considera o acordo uma ameaça e aumenta a pressão na fronteira.

**Destruir uma estação em vez de capturá-la:** a ameaça militar é removida rapidamente, porém dados científicos e infraestrutura são perdidos; uma missão posterior fica mais cara.

**Evacuar uma colônia durante uma crise:** preserva parte da população e das unidades, mas reduz produção e pode gerar disputa política sobre o território abandonado.

**Expor uma operação clandestina:** melhora a reputação com uma facção prejudicada, mas revela que o jogador possui fontes de inteligência, elevando a contraespionagem inimiga.

## 7. Escolhas narrativas e diplomáticas

As escolhas devem ser formuladas como decisões estratégicas com contexto, alternativas e consequências plausíveis. Evitar diálogos com opções que só mudam uma frase sem alterar o jogo.

Possíveis eixos de decisão:
- segurança imediata versus autonomia de aliados;
- estabilidade econômica versus investimento militar;
- transparência versus sigilo;
- ocupação direta versus governo local;
- pesquisa aberta versus controle exclusivo;
- resposta militar versus negociação;
- salvar ativos estratégicos versus preservar vidas e infraestrutura.

### 7.1 Respostas de facções

As facções avaliam decisões de acordo com seus interesses, doutrinas, personalidade e memória. A mesma ação pode ser interpretada de formas diferentes:
- uma facção mercantil pode valorizar a reabertura de uma rota;
- uma facção militarista pode interpretar concessões como fraqueza;
- uma facção diplomática pode valorizar o cumprimento de um acordo;
- uma facção expansionista pode considerar uma nova base uma ameaça territorial.

Não usar alinhamentos morais universais como substituto de interesses concretos. A reação precisa decorrer de fatos conhecidos pela facção.

### 7.2 Diálogos e apresentação

Diálogos devem ser curtos e funcionais durante operações. Briefings podem ter mais contexto, mas a informação essencial deve aparecer em resumo legível. Cada personagem recorrente deve ter:
- objetivo próprio;
- informação que conhece e informação que desconhece;
- relação com o jogador e outras facções;
- memória de decisões relevantes;
- limites coerentes de comportamento.

A narrativa não deve depender de longas cenas não interativas. Em dispositivos móveis, preferir retratos, mapas, mensagens curtas e registros consultáveis.

## 8. Derrota, retirada e recuperação

Fracasso não deve significar automaticamente fim da campanha. O sistema deve distinguir:

- **Sucesso completo:** objetivo principal e parte relevante dos secundários concluídos.
- **Sucesso parcial:** objetivo principal cumprido com perdas, concessões ou objetivos secundários falhos.
- **Retirada estratégica:** jogador abandona a operação para preservar forças ou ativos.
- **Fracasso operacional:** objetivo principal não alcançado, mas a campanha continua com consequências.
- **Derrota decisiva:** perda de um ativo ou posição que muda profundamente o rumo da campanha.
- **Fim de campanha:** condição terminal definida pela história ou modo, com relatório e epílogo.

### 8.1 Regras de recuperação

- Oferecer uma operação de recuperação quando uma derrota cria um problema que ainda pode ser resolvido.
- Permitir reconstrução gradual por produção, comércio, ajuda de aliados ou reciclagem.
- Unidades perdidas não devem reaparecer gratuitamente; substituições exigem tempo e recursos.
- Uma facção que se tornou hostil pode continuar negociável em condições difíceis, salvo quando a narrativa justificar ruptura irreversível.
- Não repetir a mesma missão indefinidamente. A recuperação deve alterar o cenário, o custo ou a abordagem.
- Se o jogador perder um planeta essencial, criar rotas alternativas quando isso fizer sentido para a história.

A campanha pode terminar em derrota, mas deve evitar encerrar por uma sequência de pequenos erros sem oportunidade razoável de reação.

## 9. Missões ramificadas e estrutura de progressão

A campanha deve usar uma estrutura híbrida: capítulos principais roteirizados, ramificações condicionais e operações opcionais.

### 9.1 Modelo de fluxo

```text
Briefing do capítulo
        |
   Missão principal
        |
   Relatório e consequências
        |
  Atualização do estado
        |
  +-----+----------------+
  |                      |
Condição A             Condição B
  |                      |
Missão X               Missão Y
  |                      |
  +----------+-----------+
             |
      Próximo capítulo
```

Ramificações podem convergir para preservar escopo de produção, mas a convergência não deve apagar consequências. Duas rotas podem chegar ao mesmo capítulo com aliados, recursos, danos, informações e condições iniciais diferentes.

### 9.2 Grafo de campanha

Cada missão é um nó. Pré-requisitos e resultados formam arestas condicionais. Uma missão pode exigir:
- capítulo anterior concluído;
- controle de determinado sistema;
- relação mínima com uma facção;
- tecnologia ou informação obtida;
- evento ativo ou mitigado;
- escolha narrativa específica.

O grafo deve ser validado para evitar:
- missões obrigatórias inacessíveis;
- ciclos sem saída;
- dependências de recursos impossíveis;
- finais que nunca podem ser alcançados;
- ramificações que não produzem qualquer diferença perceptível.

### 9.3 Operações opcionais

Operações opcionais aprofundam facções e concedem vantagens, mas não devem ser obrigatórias para compreender a história principal. Podem desaparecer se o contexto mudar, desde que a perda seja comunicada.

## 10. Integração com eventos dinâmicos

Eventos dinâmicos podem atuar em três níveis:

1. **Ambientação:** alteram condições locais, sem mudar a missão principal.
2. **Complicação:** acrescentam uma restrição, oportunidade ou objetivo secundário.
3. **Ponto narrativo:** tornam-se parte de uma missão roteirizada e produzem consequência persistente.

Exemplo de cadeia:
1. Uma atividade estelar aumenta a exposição de uma rota.
2. O jogador recebe um alerta com incerteza de previsão.
3. Uma missão de escolta passa a exigir escolha entre rota rápida e rota segura.
4. Atraso de suprimentos afeta uma colônia.
5. A colônia solicita ajuda ou negocia apoio com outra facção.
6. A decisão altera confiança, produção e acesso futuro.

Regras de integração:
- eventos roteirizados têm prioridade sobre eventos aleatórios incompatíveis;
- eventos dinâmicos não devem invalidar silenciosamente o objetivo principal;
- o jogador deve receber janela de reação proporcional à gravidade;
- eventos devem respeitar semente, estado e regras de salvamento;
- eventos usados como requisito de missão precisam ter uma forma garantida de ocorrer;
- a campanha deve limitar eventos simultâneos para não sobrecarregar a interface ou o jogador.

## 11. Integração com economia, tecnologia e frota

### 11.1 Transferência entre missões

A campanha pode preservar recursos e unidades, mas não deve transportar automaticamente todo o estoque de cada planeta para qualquer missão.

Regras recomendadas:
- recursos permanecem vinculados a planetas, depósitos ou frotas logísticas;
- uma missão recebe apenas o que está dentro do alcance logístico definido;
- cargas precisam de capacidade, rota e tempo de transporte;
- bloqueios e danos podem atrasar ou impedir entregas;
- recompensas entram no local indicado pelo relatório;
- perdas de frota e infraestrutura persistem, salvo recuperação explicitamente narrada.

### 11.2 Tecnologias

Tecnologias concluídas podem persistir entre missões quando fizerem parte da continuidade da campanha. Protótipos experimentais podem exigir manutenção, materiais raros ou autorização política.

Não conceder acesso instantâneo a uma tecnologia apenas porque ela foi desbloqueada: produção, instalação, treinamento e transporte ainda podem ser necessários.

### 11.3 Frota e experiência

Naves sobreviventes podem manter identidade, danos e histórico. A experiência deve conceder especialização limitada, não crescimento ilimitado de atributos.

A campanha deve comunicar claramente:
- quais unidades serão levadas para a próxima operação;
- quais ficarão em defesa de sistemas;
- quais estão danificadas ou sem suprimento;
- quais podem ser substituídas;
- quais perdas serão permanentes.

## 12. Personagens, facções e continuidade

Personagens recorrentes devem funcionar como pontos de vista da crise, não como narradores oniscientes. Um personagem pode interpretar mal uma informação, ocultar interesses ou mudar de posição, mas a história deve oferecer pistas para que isso seja compreensível.

Cada facção precisa de:
- identidade e interesses estratégicos;
- território, recursos e capacidade militar;
- doutrina e personalidade;
- relações com outras facções;
- memória de tratados e conflitos;
- objetivos públicos e objetivos reservados;
- limites de conhecimento;
- condições para cooperação, neutralidade ou hostilidade.

A campanha deve evitar que todas as facções sejam apenas obstáculos militares. Algumas podem oferecer comércio, conhecimento, passagem, abrigo, mediação ou apoio contra uma crise.

## 13. Campanha roteirizada e geração procedural

A primeira campanha deve ser majoritariamente roteirizada. Isso permite testar ritmo, clareza, consequências e qualidade das missões sem depender de geração procedural complexa.

Elementos procedurais podem variar:
- composição de forças secundárias;
- depósitos e corpos menores;
- condições ambientais dentro de faixas válidas;
- rotas e posições iniciais;
- eventos secundários;
- recompensas e operações opcionais.

Não gerar proceduralmente personagens centrais, revelações essenciais ou pré-requisitos narrativos sem um sistema de validação. Toda semente de campanha deve permitir reproduzir a configuração para depuração.

Uma campanha sandbox procedural pode ser adicionada depois, com objetivos e conflitos emergentes, mas deve ser separada da campanha narrativa principal.

## 14. Dificuldade e acessibilidade

A dificuldade deve ajustar pressão, informação e capacidade de reação, sem adulterar a física ou conceder recursos secretos à IA.

Parâmetros possíveis:
- agressividade e coordenação das facções;
- precisão do planejamento estratégico;
- severidade de crises;
- margem de recursos inicial;
- tempo disponível para reagir;
- quantidade de informação fornecida por sensores;
- penalidade de falha em objetivos secundários.

Opções de acessibilidade:
- velocidade de animação ajustável;
- pausa em briefings e relatórios;
- resumo textual de trajetória e risco;
- indicadores de objetivo persistentes;
- tamanho de texto configurável;
- avisos antes de decisões irreversíveis;
- opção de reduzir efeitos visuais intensos.

A dificuldade escolhida deve ser registrada no arquivo de campanha. Mudanças durante a campanha podem ser permitidas, mas devem ser transparentes e não alterar retroativamente resultados já resolvidos.

## 15. Interface da campanha no Android

A navegação precisa funcionar em orientação horizontal e em telas pequenas.

Telas essenciais:
- **Mapa da campanha:** sistemas conhecidos, rotas, controle territorial, missões disponíveis e ameaças.
- **Briefing:** contexto, objetivos, restrições, forças e recompensas previstas.
- **Preparação:** seleção de frota, suprimentos, tecnologia e rota, com alertas de incompatibilidade.
- **Operação:** objetivos principais e secundários, estado da missão e avisos relevantes.
- **Relatório:** resultados, perdas, recompensas e consequências persistentes.
- **Arquivo:** histórico de missões, decisões, personagens, descobertas e eventos.
- **Estado regional:** visão consolidada de território, economia, relações e crises.

Princípios de interface:
- manter o objetivo principal sempre acessível;
- não esconder consequências importantes em textos longos;
- permitir consultar o briefing durante a missão;
- diferenciar informação confirmada, estimada e desconhecida;
- evitar múltiplas janelas modais empilhadas;
- usar ícones próprios e consistentes, sem depender de emojis como linguagem visual final.

## 16. Dados, salvamento e reprodutibilidade

O estado de campanha deve ser separado do estado temporário de uma missão.

### 16.1 Estrutura conceitual

- `CampaignState`: identificador, semente, capítulo, dificuldade, estado global e versão do formato.
- `MissionDefinition`: objetivos, regras, estado inicial, pré-requisitos e resultados possíveis.
- `MissionState`: turno atual, unidades, estruturas, recursos, eventos e objetivos em andamento.
- `FactionState`: território, economia, relações, doutrina, memória e conhecimento.
- `PersistentLedger`: decisões, consequências, perdas, recompensas e origem de cada mudança.
- `CampaignHistory`: registros de missões, relatórios, eventos e marcos narrativos.

### 16.2 Integridade do salvamento

- salvar em pontos seguros: antes da missão, após resolução e após atualização persistente;
- usar versão de esquema e migrações explícitas;
- validar identificadores e referências entre missões;
- manter cópia de recuperação antes de substituir um salvamento válido;
- não depender apenas de texto de diálogo para reconstruir escolhas;
- registrar semente e versão dos dados para reproduzir erros;
- lidar com encerramento inesperado sem duplicar recompensas ou aplicar consequências duas vezes.

O sistema deve ser testado com salvamento interrompido, restauração, atualização de versão e repetição de relatório.

## 17. Conteúdo e produção

Para manter o escopo viável, cada missão deve ser montada a partir de componentes reutilizáveis: mapas de sistema, objetivos, facções, condições ambientais, eventos, diálogos e resultados.

Uma missão não deve exigir uma cena exclusiva se puder ser construída com os sistemas existentes. Cenas especiais ficam reservadas para momentos narrativos de alto impacto.

Metadados mínimos de cada missão:
- ID estável e título;
- arco e ordem sugerida;
- briefing e resumo curto;
- facções envolvidas;
- pré-requisitos;
- objetivos e restrições;
- composição inicial;
- eventos permitidos;
- resultados e efeitos persistentes;
- referências de áudio, arte e localização;
- critérios de teste.

## 18. Plano de implementação

### P0 — Estrutura mínima
- estado de campanha e estado de missão separados;
- definição de missão orientada a dados;
- objetivo principal e secundários;
- briefing, preparação e relatório;
- salvamento após conclusão.

### P1 — Continuidade
- registro persistente de decisões;
- território, recursos e frotas entre missões;
- consequências simples;
- recuperação após falha;
- histórico de campanha.

### P2 — Ramificações
- pré-requisitos condicionais;
- missões opcionais;
- escolhas diplomáticas;
- finais alternativos;
- validação automática do grafo.

### P3 — Eventos e facções
- eventos dinâmicos integrados;
- relações persistentes;
- reação de IA;
- inteligência parcial;
- operações emergentes controladas.

### P4 — Campanha completa
- arcos narrativos;
- personagens recorrentes;
- missões especiais;
- diálogos contextuais;
- epílogos e relatório final.

### P5 — Rejogabilidade
- variações procedurais seguras;
- campanhas sandbox;
- desafios e modificadores;
- ferramentas internas para testar sementes e ramificações.

## 19. Critérios de aceitação

A campanha não será considerada funcional até que os testes demonstrem:

1. Concluir uma missão atualiza o estado persistente exatamente uma vez.
2. Perder uma missão não encerra a campanha quando há caminho de recuperação definido.
3. Recursos e unidades não aparecem em uma missão sem origem logística ou recompensa válida.
4. Uma escolha diplomática altera relações e produz reação coerente das facções envolvidas.
5. Uma missão ramificada só aparece quando seus pré-requisitos são satisfeitos.
6. Toda campanha válida possui caminho alcançável até um final.
7. Nenhuma ramificação obrigatória depende de evento aleatório sem garantia de ocorrência.
8. O relatório explica perdas, recompensas e mudanças persistentes.
9. O jogador consegue distinguir informação confirmada de estimativa.
10. Salvar e carregar não duplica recompensas, perdas ou decisões.
11. A mesma semente e versão reproduzem a configuração inicial da campanha.
12. A campanha permanece compreensível em telas Android, sem exigir leitura de grandes blocos durante combate.
13. A retirada preserva as unidades sobreviventes e aplica custos logísticos definidos.
14. A derrota decisiva altera o rumo da campanha sem criar estados impossíveis de concluir.
15. As facções não reagem a informações que não poderiam conhecer.

## 20. Decisões reservadas para prototipagem

- nome e identidade definitiva das potências centrais;
- quantidade de capítulos e missões da primeira campanha;
- elenco de personagens recorrentes;
- extensão da campanha e duração média de missão;
- quais tecnologias e unidades persistem integralmente;
- limites de recursos transferíveis entre operações;
- número de ramificações simultâneas;
- grau de variação procedural;
- quantidade de finais e requisitos específicos;
- se haverá campanha cooperativa ou multiplayer narrativo em versões futuras.

Essas decisões devem ser fechadas após validar o loop de partida, a persistência de estado e o custo de conteúdo. Não vale produzir dezenas de missões antes de provar que uma missão completa funciona de ponta a ponta.

## 21. Relação com os demais documentos

- [Conceito Base](CONCEITO_BASE.md)
- [Condições de Vitória e Modos](CONDICOES_DE_VITORIA_E_MODOS.md)
- [Economia e Progressão](ECONOMIA_E_PROGRESSAO.md)
- [Eventos Dinâmicos](EVENTOS_DINAMICOS.md)
- [Diplomacia, Espionagem e Política](DIPLOMACIA_ESPIONAGEM_E_POLITICA.md)
- [IA e Facções](IA_E_FACOES.md)
- [Naves, Frotas e Guerra Orbital](NAVES_FROTAS_E_GUERRA_ORBITAL.md)
- [Sistema de Combate](SISTEMA_DE_COMBATE.md)

Este documento define a estrutura narrativa e a continuidade entre operações. Os demais documentos continuam sendo a fonte das regras específicas de física, combate, economia, diplomacia, eventos e comportamento das facções.


## Documento complementar: geração procedural e simulação

A geração de universos, facções, missões emergentes, sementes, simulação contínua e integração entre campanha roteirizada e conteúdo procedural está detalhada em [GERACAO_PROCEDURAL_E_SIMULACAO.md](GERACAO_PROCEDURAL_E_SIMULACAO.md). Este documento continua definindo a estrutura narrativa, os objetivos e as consequências entre missões.
