# ASTRAL FRONT — Geração Procedural e Simulação do Universo

> Especificação de design para geração de galáxias, sistemas estelares, civilizações, conflitos, eventos e missões emergentes. Este documento descreve comportamento planejado; não significa que os sistemas já estejam implementados. Valores numéricos são parâmetros provisórios até existirem protótipos e testes de desempenho.

## 1. Objetivo e princípios

A geração procedural deve criar universos coerentes, variados, reproduzíveis e jogáveis. Não basta sortear planetas e distribuir inimigos: cada universo precisa ter geografia estratégica, recursos, rotas, civilizações com interesses compreensíveis e situações capazes de produzir decisões interessantes.

O sistema deve cumprir seis princípios:

1. **Coerência antes de aleatoriedade:** resultados precisam respeitar regras físicas simplificadas, limites de geração e lógica de jogo.
2. **Reprodutibilidade:** uma seed e uma versão de geração devem reconstruir a mesma configuração inicial.
3. **Variedade significativa:** universos diferentes devem alterar estratégias e oportunidades, não apenas trocar cores ou nomes.
4. **Simulação causal:** guerras, migrações, crises e mudanças territoriais devem decorrer de decisões, recursos e eventos registrados.
5. **Jogabilidade garantida:** a geração valida acessibilidade, recursos mínimos, rotas e condições de vitória.
6. **Custo controlado:** simular com profundidade apenas o que importa; não executar uma simulação física ou econômica detalhada para cada entidade a cada quadro.

A geração procedural é um sistema de regras e dados. Não depende de IA generativa, conexão com a internet ou serviços externos.

## 2. Modos de geração

O jogo deve oferecer diferentes níveis de controle sobre o universo:

| Modo | Configuração | Uso |
|---|---|---|
| Campanha roteirizada | História, personagens e marcos principais definidos; mapas e situações secundárias podem variar | Experiência narrativa principal |
| Campanha variável | Estrutura narrativa fixa com seed e condições iniciais variáveis | Rejogabilidade da história |
| Universo procedural | Sistemas, facções, relações e conflitos gerados por seed | Campanha emergente |
| Cenário personalizado | Jogador define parâmetros e restrições antes da geração | Partidas sob medida |
| Desafio com seed | Todos jogam a mesma configuração inicial | Comparação de estratégias e compartilhamento |
| Sandbox | Simulação aberta com objetivos configuráveis ou sem objetivo final | Experimentação |

O modo escolhido deve informar claramente o que é roteirizado, o que é procedural e o que pode mudar durante a partida.

## 3. Arquitetura geral do pipeline

A geração ocorre em etapas ordenadas. Cada etapa produz dados validados que alimentam a seguinte.

1. Interpretar parâmetros e seed.
2. Gerar a estrutura galáctica abstrata.
3. Posicionar estrelas e criar sistemas.
4. Gerar corpos celestes e propriedades planetárias.
5. Calcular recursos, habitabilidade e riscos.
6. Criar rotas e conectividade entre sistemas.
7. Distribuir facções, territórios e capacidades iniciais.
8. Gerar personalidades, doutrinas, relações e objetivos.
9. Criar tensões iniciais, oportunidades e eventos de contexto.
10. Validar equilíbrio, acessibilidade e jogabilidade.
11. Corrigir ou regenerar partes inválidas usando sub-seeds determinísticas.
12. Salvar o pacote inicial e os metadados de geração.

A geração deve ser modular. Se uma configuração de facções falhar, não é necessário recriar todos os planetas; a etapa pode tentar novamente com uma sub-seed própria, respeitando limites de tentativas.

## 4. Seeds e determinismo

### 4.1 Seed principal e sub-seeds

Cada universo recebe uma seed principal. A partir dela, o gerador deriva sub-seeds independentes por sistema e categoria.

Exemplos conceituais:
- seed do layout galáctico;
- seed de cada sistema estelar;
- seed de corpos menores;
- seed de recursos;
- seed de facções;
- seed de relações;
- seed de eventos iniciais;
- seed de missões emergentes.

Isso evita que uma mudança pequena em uma etapa altere todos os resultados posteriores. Adicionar uma nova tabela de nomes, por exemplo, não deve mudar a distribuição de planetas.

### 4.2 Determinismo de simulação

- Usar gerador pseudoaleatório controlado, nunca aleatoriedade global sem seed.
- Registrar versão do algoritmo, versão dos dados e seed.
- Ordenar operações que possam afetar resultados.
- Usar passos discretos e regras determinísticas para decisões importantes.
- Evitar depender de ordem de iteração não garantida em estruturas de dados.
- Para multiplayer, o estado autoritativo deve ser resolvido de forma determinística ou validado pelo host.

### 4.3 Compartilhamento de universos

O jogo pode permitir compartilhar uma seed e os parâmetros de geração. O código da versão de geração também precisa ser identificado: a mesma seed em versões diferentes pode produzir resultados diferentes se as regras mudarem.

## 5. Estrutura galáctica e distribuição de sistemas

A galáxia é uma rede de sistemas estelares, não apenas uma imagem de pontos.

Parâmetros configuráveis:
- quantidade de sistemas;
- extensão e forma geral da região;
- densidade e concentração;
- quantidade de braços ou agrupamentos, se usados;
- distância mínima entre sistemas;
- proporção de regiões perigosas ou pouco exploradas;
- quantidade de rotas navegáveis;
- distribuição de recursos raros;
- posição inicial do jogador e das facções.

Formas possíveis:
- dispersa;
- núcleo denso com periferia rarefeita;
- braços espirais estilizados;
- aglomerados separados;
- corredor ou fronteira alongada;
- região irregular gerada por pontos e campos de densidade.

A forma é uma ferramenta de leitura estratégica, não uma simulação cosmológica em escala real. Distâncias e tempos de viagem devem ser ajustados à duração desejada da partida.

### 5.1 Conectividade

Dois sistemas só são vizinhos estratégicos quando existe uma rota válida entre eles. A geração deve evitar:
- sistemas iniciais isolados sem rota de saída;
- gargalos únicos que bloqueiem toda expansão;
- regiões com recursos essenciais inacessíveis;
- uma facção cercada sem contrajogo;
- redes tão densas que distância e logística percam significado.

A conectividade pode ser representada por um grafo. Cada aresta possui distância, risco, capacidade, tempo estimado e condições de acesso. Rotas não precisam corresponder a linhas retas no mapa visual.

## 6. Geração de estrelas e sistemas planetários

Cada sistema recebe uma estrela ou configuração estelar compatível com o escopo da versão do jogo.

Parâmetros:
- classe e tipo estelar;
- massa, luminosidade e temperatura;
- idade e estabilidade aproximadas;
- número de planetas;
- distribuição orbital;
- presença de luas, anéis e corpos menores;
- faixa de radiação e atividade;
- zonas de risco e oportunidades.

Sistemas binários ou múltiplos podem ser reservados para fases posteriores, porque complicam órbitas, leitura visual e balanceamento. Se forem incluídos, devem usar regras próprias de estabilidade simplificada.

### 6.1 Planetas e luas

A geração combina parâmetros físicos com tabelas de composição e modificadores ambientais:
- massa e raio;
- gravidade superficial;
- rotação e inclinação;
- distância orbital;
- temperatura estimada;
- atmosfera e pressão;
- composição de crosta, manto e núcleo;
- água superficial ou subterrânea;
- atividade geológica;
- relevo e crateras;
- número e tipos de luas.

Não sortear cada atributo de forma independente. Temperatura deve considerar luminosidade, distância, atmosfera e propriedades de superfície. Gravidade deve derivar de massa e raio. A presença de luas deve respeitar limites de estabilidade definidos pelo modelo de jogo.

### 6.2 Tipos de mundo

Categorias visuais e funcionais possíveis:
- rochoso árido;
- oceânico;
- glacial;
- vulcânico;
- desértico;
- gasoso;
- rico em metais;
- mundo com atmosfera densa;
- mundo de baixa gravidade;
- mundo com atividade geológica extrema.

As categorias são rótulos de leitura, não substitutos dos atributos físicos. Um planeta pode combinar características, como oceânico e vulcânico.

### 6.3 Corpos menores

Asteroides, cometas, cinturões, anéis, planetoides e detritos devem ser distribuídos conforme a arquitetura do sistema e a função de jogo. Eles podem oferecer recursos, riscos de navegação, objetivos de exploração e locais para estruturas.

Não gerar milhares de entidades independentes se um cinturão puder ser representado por uma região agregada com pontos de interesse selecionáveis.

## 7. Recursos, raridade e distribuição

Recursos devem gerar especialização e comércio sem tornar a campanha dependente de um único sorteio.

Cada depósito recebe:
- tipo de recurso;
- abundância;
- concentração;
- acessibilidade;
- dificuldade de extração;
- qualidade ou pureza;
- possibilidade de esgotamento ou regeneração, quando aplicável.

Categorias de raridade:
- comum: presente em muitos sistemas;
- incomum: distribuído em regiões ou tipos de planeta específicos;
- raro: exige exploração ou rotas mais longas;
- estratégico: poucos depósitos, alto valor e competição;
- único: recurso de cenário ou missão, não obrigatório para toda campanha.

### 7.1 Garantias de jogabilidade

- Recursos básicos necessários à sobrevivência devem estar acessíveis a cada facção inicial.
- Recursos raros não podem ser requisito obrigatório para vencer, salvo em cenários que garantam acesso alternativo.
- Cada mapa deve conter mais de uma rota de desenvolvimento viável.
- A geração deve evitar concentração extrema de todos os recursos importantes em um único território.
- Comércio, reciclagem, conquista e substitutos tecnológicos podem compensar escassez.
- A distribuição deve considerar distância e custo de transporte, não apenas quantidade bruta.

Os documentos de Economia e Progressão e Física Planetária definem os efeitos e regras detalhadas de cada recurso e mundo.

## 8. Geração de facções e civilizações

A geração de facções deve produzir agentes com identidade estratégica, capacidades e limitações.

Cada facção recebe:
- identificador estável;
- nome e identidade visual;
- origem e história resumida;
- doutrina principal e, opcionalmente, secundária;
- eixos de personalidade;
- prioridades econômicas;
- preferências tecnológicas;
- composição e postura militar;
- território inicial;
- população ou escala de presença, quando o modo usar esse conceito;
- reservas e capacidade produtiva;
- relações e rivalidades;
- objetivos públicos e reservados;
- tolerância a risco;
- memória inicial de acontecimentos.

### 8.1 Coerência entre atributos

Os atributos devem formar um perfil coerente, mas não determinista. Uma facção científica pode ser agressiva; uma facção militarista pode preferir alianças. A combinação define tendências, não bloqueia estratégias.

A validação deve rejeitar combinações que tornem a facção incapaz de agir, como:
- doutrina expansionista sem meios logísticos mínimos;
- objetivo de conquista inacessível sem rota;
- economia inicial incapaz de sustentar a manutenção básica;
- relação inicial que contradiz um evento histórico obrigatório;
- facção sem qualquer objetivo ou comportamento possível.

### 8.2 Identidade histórica gerada

A história inicial pode ser montada com fatos estruturados: origem, migração, conflito anterior, tratado, crise econômica, descoberta ou disputa territorial. Esses fatos devem explicar relações e objetivos, e não ser apenas texto decorativo.

A geração deve manter um registro causal. Se duas facções começam hostis, deve existir uma razão registrada, mesmo que o jogador ainda não a conheça.

## 9. Território, expansão e equilíbrio inicial

A distribuição territorial deve considerar:
- valor econômico;
- posição nas rotas;
- capacidade defensiva;
- distância de rivais;
- acesso a recursos;
- espaço para expansão;
- vulnerabilidade a eventos;
- objetivos de facção.

Não distribuir apenas o mesmo número de planetas para todos. Equilíbrio pode ser assimétrico, desde que as vantagens e desvantagens tenham contrajogo.

### 9.1 Avaliação de justiça

O validador deve comparar:
- recursos básicos alcançáveis;
- distância até alvos estratégicos;
- quantidade de rotas alternativas;
- exposição a ameaças iniciais;
- capacidade de defesa;
- potencial econômico em curto e médio prazo;
- dependência de um único ponto de passagem.

Se a diferença ultrapassar limites definidos para o modo, o gerador pode trocar posições, ajustar recursos não únicos ou regenerar a distribuição territorial.

A validação não deve tornar todos os mapas iguais. O objetivo é evitar desvantagem estrutural sem contrajogo, não eliminar assimetria estratégica.

## 10. Relações, política e tensões iniciais

As relações iniciais devem surgir de interesses e fatos:
- fronteiras compartilhadas;
- disputa por recursos;
- tratados antigos;
- comércio e dependência;
- rivalidades históricas;
- diferenças de doutrina;
- ameaças comuns;
- incidentes recentes.

O gerador pode criar:
- alianças frágeis;
- neutralidade;
- competição comercial;
- disputas territoriais;
- rivalidade histórica;
- guerra ativa;
- coalizões contra uma ameaça.

Toda relação inicial precisa ter estado, motivação e histórico mínimo. A diplomacia em jogo pode evoluir a partir daí, conforme o documento de Diplomacia, Espionagem e Política.

## 11. Simulação contínua do universo

A simulação deve fazer o universo avançar mesmo quando o jogador está concentrado em outra região, mas não precisa calcular tudo com o mesmo nível de detalhe.

### 11.1 Camadas de simulação

| Camada | O que atualiza | Frequência sugerida |
|---|---|---|
| Tática | projéteis, colisões, movimento local e combate ativo | passos fixos durante a operação |
| Operacional | frotas, rotas, bloqueios, construção e abastecimento | fim de turno ou etapa operacional |
| Estratégica | produção agregada, expansão, relações e planejamento | ciclos estratégicos |
| Histórica | memória, marcos, estatísticas e registros | quando há mudança relevante |

As frequências são conceituais. O protótipo deve medir o custo real e ajustar os ciclos.

### 11.2 Simulação fora de cena

Sistemas distantes podem usar resolução abstrata:
- produção e consumo agregados;
- deslocamento por tempo estimado;
- probabilidade determinística de sucesso baseada em forças e risco;
- resolução resumida de confrontos;
- atualização de relações e objetivos.

Quando o jogador se aproxima ou uma operação começa, o sistema carrega os detalhes necessários. Não simular projéteis ou física local em sistemas que não estão sendo observados.

### 11.3 Limites de causalidade

A simulação não pode criar resultados arbitrários para forçar drama. Cada mudança importante deve ter:
- estado anterior;
- ação ou evento causador;
- entidades envolvidas;
- custo e resultado;
- informações conhecidas pelos participantes;
- registro no histórico.

## 12. IA das facções e autonomia

As facções devem tomar decisões sem depender do jogador. O ciclo estratégico inclui:
1. atualizar informações conhecidas;
2. avaliar necessidades e ameaças;
3. escolher ou revisar objetivos;
4. reservar recursos;
5. planejar ações e rotas;
6. executar ações possíveis;
7. registrar resultados e atualizar memória.

A IA deve respeitar custos, tempo, distância, suprimento e informação disponível. Não pode saber a localização de frotas ocultas ou descobrir recursos sem reconhecimento.

A autonomia deve ser limitada por orçamento de CPU e frequência de atualização. Facções distantes ou sem contato recente podem usar decisões simplificadas. O documento de IA e Facções define doutrinas, personalidade, planejamento e dificuldade.

## 13. Diretor de eventos e crises

O diretor de eventos observa o estado do universo e identifica situações relevantes. Não deve escolher eventos apenas por sorteio independente.

### 13.1 Fontes de situação

- escassez de recursos;
- concentração militar;
- disputa de fronteira;
- quebra ou cumprimento de tratado;
- rota bloqueada;
- colônia isolada;
- atividade estelar;
- descoberta de recurso ou ruína;
- frota desaparecida;
- crise política;
- ameaça ambiental;
- mudança no equilíbrio de poder.

### 13.2 Elegibilidade e seleção

Cada evento possui:
- condições mínimas;
- condições de exclusão;
- peso de seleção;
- intensidade;
- duração;
- entidades afetadas;
- opções de resposta;
- efeitos possíveis;
- tempo de recarga;
- histórico de ocorrências.

O diretor deve avaliar relevância, variedade, repetição recente, impacto e capacidade de reação. Eventos incompatíveis não podem ocorrer simultaneamente sem uma explicação definida.

### 13.3 Pressão sem manipulação

O diretor pode aumentar oportunidades e tensões quando o universo estiver estático, mas não deve fabricar uma crise impossível apenas porque o jogador está vencendo. A dificuldade deve alterar parâmetros explícitos da simulação, não violar regras causais.

O sistema completo de eventos, alertas e respostas está definido em Eventos Dinâmicos.

## 14. Diretor de missões emergentes

O diretor de missões converte situações do universo em operações que o jogador pode aceitar, ignorar, negociar ou abordar de outra forma.

### 14.1 Pipeline

1. Detectar situação relevante.
2. Identificar atores e interesses.
3. Verificar se o jogador tem conhecimento suficiente.
4. Encontrar objetivos possíveis e localizações acessíveis.
5. Gerar uma ou mais abordagens.
6. Calcular risco, custo, prazo e recompensa.
7. Verificar se a missão é jogável.
8. Apresentar briefing com informação confirmada e incerteza.
9. Aguardar decisão do jogador.
10. Resolver a operação e aplicar consequências.

### 14.2 Templates de missão

A geração usa templates de objetivo combinados com contexto, não texto aleatório.

Exemplos de templates:
- escoltar unidade até destino;
- investigar sinal ou desaparecimento;
- defender instalação por determinado período;
- recuperar carga ou destroços;
- negociar passagem ou cessar-fogo;
- romper bloqueio;
- localizar e neutralizar ameaça;
- evacuar colônia;
- explorar depósito;
- capturar instalação;
- mediar disputa;
- entregar suprimentos;
- conter evento ambiental.

Cada template define requisitos, parâmetros, objetivos, condições de falha, recompensas e efeitos persistentes.

### 14.3 Abordagens alternativas

Uma situação pode oferecer mais de uma solução:
- militar: atacar, escoltar ou ocupar;
- diplomática: negociar, mediar ou formar acordo;
- econômica: comprar, vender ou oferecer suprimentos;
- científica: pesquisar, escanear ou estabilizar;
- clandestina: obter informação ou interferir;
- retirada: evitar perdas e aceitar consequência territorial ou política.

Nem toda situação precisa aceitar todas as abordagens. As opções dependem do contexto, dos recursos e do conhecimento disponível.

### 14.4 Qualidade e repetição

O diretor deve evitar:
- oferecer repetidamente a mesma missão;
- criar missões sem rota ou recursos acessíveis;
- pedir objetivos contraditórios;
- oferecer recompensas que não podem ser entregues;
- gerar missões sem consequência;
- criar objetivos ocultos sem pistas;
- sobrecarregar o jogador com notificações.

Cada missão gerada recebe identificador estável e registro de origem. Missões semelhantes podem ser agrupadas em uma cadeia ou atualizadas em vez de duplicadas.

## 15. Descoberta e informação incompleta

O universo pode conter conteúdo que existe antes de ser conhecido pelo jogador. A descoberta depende de sensores, sondas, exploração, comércio, diplomacia, espionagem ou encontros.

Estados de conhecimento:
- desconhecido;
- rumor;
- estimado;
- detectado;
- identificado;
- confirmado;
- desatualizado.

A interface deve mostrar a qualidade e a idade da informação. Uma facção pode conhecer algo que o jogador não conhece, mas não pode compartilhar automaticamente essa informação sem um canal plausível.

A geração pode criar sinais, ruínas, depósitos e fenômenos ocultos, mas precisa garantir que conteúdos essenciais tenham pistas e caminhos de descoberta.

## 16. Narrativa emergente e histórico do universo

A história emergente deve ser construída a partir de fatos registrados, não de uma narrativa improvisada que contradiga o estado do jogo.

Cada fato histórico contém:
- identificador;
- data ou ciclo;
- participantes;
- localização;
- causa;
- resultado;
- impacto persistente;
- quem conhece o fato;
- grau de confiabilidade.

Exemplos de marcos:
- fundação de uma colônia;
- assinatura ou quebra de tratado;
- perda de planeta;
- descoberta científica;
- evacuação;
- vitória ou derrota importante;
- mudança de liderança;
- colapso econômico;
- formação de coalizão.

Relatórios e resumos narrativos podem combinar esses fatos em texto, mas o texto não é a fonte autoritativa do estado. A fonte são os dados estruturados.

## 17. Integração com campanha roteirizada

A campanha narrativa pode usar o mesmo universo procedural, com restrições e âncoras.

Elementos fixos:
- personagens centrais;
- acontecimentos indispensáveis;
- revelações e marcos de capítulo;
- missões principais;
- condições de final.

Elementos variáveis:
- seed do mapa;
- distribuição de recursos secundários;
- rotas alternativas;
- composição de forças auxiliares;
- eventos secundários;
- relações de facções periféricas;
- objetivos opcionais;
- resultados de operações não essenciais.

O gerador deve reservar locais, recursos ou personagens exigidos pelo roteiro antes de distribuir o restante. A geração nunca pode tornar impossível uma missão principal.

A estrutura de campanha, consequências e finais está detalhada em Campanha, Missões e Narrativa.

## 18. Progressão e evolução do universo

O universo deve evoluir sem escalar indefinidamente.

Possíveis mudanças ao longo da campanha:
- facções fundam, perdem ou abandonam colônias;
- rotas comerciais surgem e desaparecem;
- tecnologias se difundem por pesquisa, comércio ou espionagem;
- recursos se esgotam ou tornam-se mais caros;
- alianças se formam e se rompem;
- crises ambientais alteram regiões;
- facções menores se unem, tornam-se vassalas ou desaparecem;
- novas regiões tornam-se acessíveis por exploração.

A evolução precisa respeitar limites:
- número máximo de entidades ativas por modo;
- capacidade de manutenção das facções;
- tempo de construção e deslocamento;
- disponibilidade real de recursos;
- regras de vitória;
- capacidade de processamento e memória.

Facções eliminadas podem deixar destroços, refugiados, tecnologias, disputas sucessórias ou territórios contestados, em vez de simplesmente desaparecerem dos registros.

## 19. Balanceamento e validação procedural

A geração deve passar por verificações automáticas antes de iniciar uma campanha.

### 19.1 Validação estrutural
- todos os sistemas têm identificadores únicos;
- rotas não possuem referências inválidas;
- órbitas e corpos respeitam limites definidos;
- cada facção tem território ou condição inicial válida;
- recursos e estruturas iniciais respeitam custos;
- missões possuem pré-requisitos e saídas válidas.

### 19.2 Validação de jogabilidade
- existe rota de expansão ou alternativa estratégica;
- recursos essenciais são alcançáveis;
- nenhuma facção começa em derrota inevitável;
- existem contrajogadas para vantagens fortes;
- objetivos de campanha são alcançáveis;
- crises iniciais oferecem tempo e meios de reação;
- nenhuma missão exige informação impossível de obter.

### 19.3 Testes em lote

Executar muitas seeds em testes automatizados e registrar:
- frequência de mapas inválidos;
- distribuição de recursos;
- conectividade;
- distância entre facções;
- taxa de sobrevivência inicial;
- diversidade de estratégias;
- duração média;
- frequência de missões repetidas;
- ocorrência de impasses;
- custo de CPU e memória.

O balanceamento deve considerar distribuições e casos extremos, não apenas uma seed escolhida manualmente.

## 20. Desempenho e implementação no Android

O sistema deve funcionar em dispositivos Android modestos.

Diretrizes:
- geração em etapas, preferencialmente antes da partida ou em carregamento;
- limites explícitos de sistemas, corpos, facções e missões;
- dados agregados para regiões distantes;
- atualização estratégica por turnos ou ciclos;
- simulação detalhada apenas no sistema ativo;
- cache de rotas, avaliações e consultas;
- descarte ou arquivamento de dados visuais que não estejam em uso;
- carregamento sob demanda de mapas e recursos;
- evitar alocações grandes repetidas;
- telemetria local de tempo de geração, CPU e memória.

Não criar uma entidade física completa para cada partícula, asteroide ou nave distante. Usar representações agregadas quando a precisão individual não muda a decisão estratégica.

## 21. Salvamento, versões e integridade

O salvamento deve guardar:
- seed principal e sub-seeds relevantes;
- versão do gerador;
- parâmetros escolhidos;
- estado atual do universo;
- estados das facções;
- conhecimento por facção;
- eventos ativos e histórico;
- missões disponíveis e em andamento;
- histórico causal;
- versão do esquema de salvamento.

O jogo não deve regenerar o universo inteiro ao carregar uma campanha. A seed permite reproduzir a configuração inicial, enquanto o estado salvo registra tudo que mudou desde então.

Migrações de versão devem ser explícitas. Se uma versão antiga não puder ser convertida com segurança, preservar o arquivo original e informar o problema; nunca sobrescrever silenciosamente um salvamento válido.

## 22. Multiplayer e consistência

Se houver multiplayer:
- todos os participantes recebem a mesma seed, versão do gerador e parâmetros;
- a geração inicial precisa produzir estado idêntico;
- ações estratégicas são validadas por autoridade definida;
- resultados aleatórios usam sequências determinísticas ou resultados autoritativos replicados;
- eventos e missões são criados por uma única autoridade e sincronizados;
- divergências de estado são detectadas por hashes ou verificações periódicas;
- clientes não podem alterar seed, recursos ou resultados localmente.

A simulação fora de cena deve ser determinística ou resolvida pela autoridade do jogo. A campanha multiplayer cooperativa fica reservada para depois do modo individual estável.

## 23. Fases de implementação

### P0 — Gerador reproduzível
- seed principal e sub-seeds;
- geração de mapa de sistemas;
- estrelas e planetas com atributos coerentes;
- conectividade e validação básica;
- salvar e carregar configuração inicial.

### P1 — Recursos e facções
- depósitos e raridade;
- distribuição territorial;
- perfis de facção;
- doutrinas e personalidade;
- relações iniciais;
- validação de justiça e acessibilidade.

### P2 — Simulação estratégica
- economia agregada;
- expansão e colonização;
- rotas e logística;
- guerra abstrata;
- diplomacia e memória;
- atualização por ciclos.

### P3 — Eventos e descoberta
- diretor de eventos;
- sensores e conhecimento parcial;
- exploração;
- cadeias de eventos;
- histórico causal.

### P4 — Missões emergentes
- biblioteca de templates;
- diretor de missões;
- objetivos e recompensas;
- abordagens alternativas;
- consequências persistentes;
- filtros contra repetição e missões inválidas.

### P5 — Campanha híbrida
- âncoras narrativas;
- missões roteirizadas com mapas variáveis;
- ramificações;
- personagens recorrentes;
- finais;
- conteúdo procedural secundário.

### P6 — Escala e multiplayer
- otimização para grandes universos;
- simulação distribuída por ciclos;
- sincronização determinística;
- testes de seeds e integridade em rede.

## 24. Critérios de aceitação

O sistema procedural será considerado pronto para uma etapa quando:

1. A mesma seed e versão geram a mesma configuração inicial.
2. Alterar uma sub-seed de eventos não muda a distribuição de planetas.
3. Todos os sistemas e corpos têm identificadores estáveis e referências válidas.
4. A geração não cria facções sem recursos básicos ou ações possíveis.
5. Recursos essenciais têm acesso ou substituto viável.
6. Nenhuma facção começa sem rota, defesa ou condição de sobrevivência plausível.
7. A simulação distante produz resultados coerentes sem executar física detalhada.
8. Facções não usam informações que não descobriram.
9. Eventos possuem causas, elegibilidade, duração e consequências rastreáveis.
10. Missões emergentes têm objetivos possíveis, localização acessível e recompensas válidas.
11. O diretor evita repetição excessiva e excesso de notificações.
12. Uma campanha roteirizada continua alcançável em todas as configurações válidas.
13. Salvar e carregar preserva o estado sem regenerar ou duplicar acontecimentos.
14. Testes em lote identificam mapas inválidos e casos extremos.
15. O tempo de geração e a memória ficam dentro dos orçamentos definidos para os aparelhos-alvo.
16. Uma derrota ou crise não é criada apenas para corrigir artificialmente a vantagem do jogador.
17. O histórico permite explicar por que cada mudança estratégica relevante ocorreu.

## 25. Decisões reservadas para prototipagem

- quantidade máxima de sistemas por universo e por modo;
- escala e forma padrão da galáxia;
- quantidade máxima de facções ativas;
- frequência de ciclos estratégicos;
- precisão da simulação fora de cena;
- quantidade de corpos menores representados individualmente;
- modelo de estabilidade orbital usado na geração;
- limites de recursos por região;
- intensidade de assimetria inicial;
- orçamento de CPU e memória por dispositivo;
- limites de missões simultâneas;
- critérios quantitativos para repetição e relevância de eventos;
- suporte futuro a sistemas binários e multiplayer.

Esses valores devem ser definidos por protótipos, medições e testes de muitas seeds. Não fixar números arbitrários antes de conhecer o custo real.

## 26. Relação com os demais documentos

- [Conceito Base](CONCEITO_BASE.md)
- [Física Planetária](FISICA_PLANETARIA.md)
- [Dinâmica Orbital e Corpos Menores](DINAMICA_ORBITAL_E_CORPOS_MENORES.md)
- [Economia e Progressão](ECONOMIA_E_PROGRESSAO.md)
- [IA e Facções](IA_E_FACOES.md)
- [Eventos Dinâmicos](EVENTOS_DINAMICOS.md)
- [Campanha, Missões e Narrativa](CAMPANHA_MISSOES_E_NARRATIVA.md)
- [Diplomacia, Espionagem e Política](DIPLOMACIA_ESPIONAGEM_E_POLITICA.md)
- [Condições de Vitória e Modos](CONDICOES_DE_VITORIA_E_MODOS.md)
- [Naves, Frotas e Guerra Orbital](NAVES_FROTAS_E_GUERRA_ORBITAL.md)

Este documento define como o universo é criado, simulado e transformado em oportunidades de jogo. Os documentos especializados continuam definindo as regras de física, economia, combate, diplomacia, eventos, IA e campanha.
