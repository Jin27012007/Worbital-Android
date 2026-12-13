# ASTRAL FRONT — Arquitetura Técnica do Jogo

> Documento de arquitetura. Define como os sistemas descritos nos documentos de design serão organizados e como trocarão informações quando a implementação em Godot começar. **Status: arquitetura-base proposta para orientar a implementação; ainda não existe código executável.**
>
> Este documento não reduz o escopo do jogo. Define fronteiras e dependências para que os sistemas completos possam ser construídos em etapas sem precisar reescrever o núcleo.

## 1. Objetivos arquiteturais

A arquitetura deve:

1. Separar regras de jogo, simulação, interface e apresentação visual.
2. Preservar determinismo: mesmo estado inicial, seed e sequência de comandos produzem o mesmo resultado.
3. Permitir que sistemas complexos sejam adicionados sem transformar o projeto em um conjunto de scripts interdependentes.
4. Executar localmente, sem depender de serviços externos para IA ou simulação.
5. Suportar partidas pequenas e campanhas/galáxias maiores, com limites de processamento adequados ao Android.
6. Permitir salvar, carregar, migrar versões e reproduzir problemas.
7. Manter jogador e IA sob as mesmas regras de validação.
8. Permitir testes automatizados dos sistemas sem abrir cenas ou depender da interface.

## 2. Plataforma e tecnologias

### 2.1 Base proposta

- Engine: Godot 4, versão estável fixada no início da implementação.
- Linguagem principal: GDScript tipado.
- Renderização: renderer Mobile como ponto de partida; validar compatibilidade e desempenho nos aparelhos-alvo.
- Plataforma prioritária: Android, orientação paisagem.
- Dados: Resources e arquivos de dados versionados; formato serializado de save definido pelo sistema de persistência.
- Áudio e efeitos: recursos desacoplados das regras de domínio.
- Rede: não presumir multiplayer no núcleo inicial. A arquitetura não deve impedir uma camada de rede futura, mas não criar complexidade de sincronização antes de existir requisito implementável.

A versão exata do Godot, renderer final, política de compatibilidade Android e formatos de exportação serão fixados quando o projeto executável for criado e testado em dispositivos reais.

### 2.2 Regras de uso da engine

Godot fornece ciclo de vida, cenas, nós, renderização, entrada, áudio e recursos. Não deve ser o lugar onde todas as regras de domínio ficam misturadas.

- Nós e cenas representam objetos e apresentação.
- Classes de domínio representam estado e regras.
- Resources representam definições/configurações imutáveis ou editáveis.
- Sistemas de aplicação coordenam casos de uso.
- Adaptadores conectam engine, armazenamento, entrada e apresentação ao núcleo.
- A física do jogo usa o simulador determinístico especificado nos documentos centrais; não delegar a trajetória balística principal ao motor de física em tempo real da engine.

## 3. Camadas da aplicação

A arquitetura será dividida em cinco camadas. Dependências apontam para dentro: camadas externas podem chamar as internas por contratos definidos; o núcleo não conhece a interface nem nós de apresentação.

### 3.1 Apresentação

Responsável por:
- cenas, menus, HUD, painéis e navegação;
- visualização 2D/3D de planetas, estrelas, naves, projéteis e efeitos;
- câmera, seleção, animações e feedback;
- leitura de entrada e conversão em comandos;
- exibição de relatórios e mensagens.

Não calcula dano, custo, órbita, vitória ou decisão de IA. Pode interpolar visualmente posições entre estados simulados, sem alterar o estado real.

### 3.2 Aplicação e orquestração

Responsável por:
- iniciar uma partida e carregar cenários;
- controlar fluxo de turnos e fases;
- receber comandos de jogador ou IA;
- validar e encaminhar comandos aos sistemas de domínio;
- coordenar atualização estratégica, simulação física e eventos;
- solicitar salvamento e carregamento;
- publicar resultados para a interface.

Esta camada define a ordem em que os sistemas são chamados. Não deve conter fórmulas de física nem regras específicas de cada arma.

### 3.3 Domínio e regras

Contém regras independentes da cena:
- entidades e estado da partida;
- economia, construção e manutenção;
- combate, armas, dano, escudos e reparos;
- física planetária e simulação orbital;
- pesquisa e progressão;
- naves, frotas, logística e colonização;
- IA, facções e doutrinas;
- diplomacia, espionagem e política;
- eventos, campanha, missões e condições de vitória.

Os módulos de domínio não acessam nós da interface, arquivos diretamente, recursos de áudio ou APIs de rede.

### 3.4 Dados e persistência

Responsável por:
- definições de conteúdo;
- configurações de cenário e balanceamento;
- serialização e desserialização;
- versões de save e migrações;
- seed e estado do gerador procedural;
- registros de eventos e diagnósticos.

### 3.5 Infraestrutura e adaptadores

Implementa serviços técnicos usados pelas outras camadas:
- relógio de simulação;
- armazenamento local;
- carregamento de conteúdo;
- geração determinística de números aleatórios;
- logging e diagnóstico;
- integração com recursos da engine;
- abstrações futuras de plataforma ou rede.

## 4. Módulos de domínio

Cada módulo deve possuir responsabilidade explícita, API pública pequena e testes próprios. Não criar dependência circular.

| Módulo | Responsabilidade principal | Não deve assumir |
|---|---|---|
| Core / Match | Estado global, participantes, regras do modo e ciclo da partida | Fórmulas de armas ou UI |
| Turn Manager | Fases, ordem dos participantes, orçamento de ações e fechamento de rodada | Decisões estratégicas específicas |
| Clock & Simulation | Tempo estratégico, passo físico fixo e agendamento | Renderização |
| World & Entities | Estrelas, sistemas, planetas, luas, corpos menores e identificadores | Apresentação visual |
| Orbital Simulation | Posições orbitais analíticas e estado de corpos no tempo | Decisões de colonização |
| Projectile Physics | Gravidade, integração RK4, trajetória e colisão contínua | Dano específico da arma |
| Combat | Armas, disparos, dano, escudos, reparo e resolução de impactos | Desenhar projéteis |
| Economy | Produção, consumo, armazenamento, custos e manutenção | Construir UI de recursos |
| Construction | Pré-requisitos, filas, limites e conclusão de estruturas | Decidir estratégia da IA |
| Research | Árvore tecnológica, custos, progresso e desbloqueios | Escolher pesquisa da IA |
| Fleets & Logistics | Naves, frotas, ordens, transporte, suprimentos e ocupação | Renderizar formações |
| Exploration & Colonization | Sensores, exploração, descoberta, fundação e expansão | Gerar imagens de planetas |
| Factions & AI | Percepção, doutrinas, avaliação e seleção de ações | Ignorar validadores comuns |
| Diplomacy & Espionage | Relações, tratados, operações e detecção | Encerrar partida fora das regras do modo |
| Events & Campaign | Eventos, cadeias, missões, consequências e narrativa sistêmica | Modificar estado sem comando/evento registrado |
| Victory & Match Results | Condições habilitadas, eliminação, empate e resultado final | Definir condições por conta própria |
| Persistence | Save, load, migrações e snapshots | Conhecer nós de cena |

Os módulos podem ser divididos em submódulos quando crescerem. A tabela define fronteiras conceituais, não exige que cada linha vire um singleton ou uma cena.

## 5. Dependências e comunicação entre módulos

### 5.1 Direção das dependências

- UI → Application → Domain.
- Application coordena vários módulos de domínio.
- Módulos de domínio comunicam-se por interfaces, serviços explícitos ou eventos de domínio.
- Persistence lê e restaura estado por contratos de serialização.
- Domain não chama UI, áudio, câmera, armazenamento ou APIs externas.
- Nenhum módulo deve importar diretamente detalhes internos de outro módulo quando uma interface pública for suficiente.

### 5.2 Comandos e eventos

Distinguir três conceitos:

**Comando:** intenção de executar algo, como disparar arma, construir estrutura, iniciar pesquisa ou assinar tratado. Pode ser rejeitado. Deve identificar participante, entidade-alvo, parâmetros e contexto da partida.

**Evento de domínio:** fato que já ocorreu, como projétil lançado, planeta atingido, escudo recarregado, estrutura concluída, tratado rompido ou facção eliminada. Eventos não são pedidos e não devem ser rejeitados depois de publicados.

**Consulta:** pedido de informação sem alterar estado, como obter recursos disponíveis, trajetória prevista, opções de construção ou relatório de população.

O fluxo normal é: entrada → comando → validação → execução transacional → eventos/resultados → atualização de projeções/UI. A UI nunca altera diretamente o estado autoritativo.

### 5.3 Barramento de eventos

Usar eventos tipados e explícitos para fatos que interessam a mais de um módulo. Evitar um EventBus global usado como atalho para qualquer chamada.

- Eventos devem ter nomes e payloads estáveis.
- A ordem de publicação e consumo precisa ser determinística.
- Eventos que alteram estado devem ser processados na fase definida pelo Turn Manager.
- Não depender da ordem incidental de conexão de sinais de nós.
- Sinais Godot podem ser usados na camada de apresentação; não substituem contratos de domínio.
- Eventos transitórios de UI não devem ser gravados como fatos da partida.

## 6. Estado autoritativo e entidades

### 6.1 Identificadores estáveis

Toda entidade persistente recebe ID estável e único na partida. Não usar posição em array, nome exibido ou caminho de nó como identidade.

Entidades possíveis incluem:
- galáxia, sistema estelar, estrela, planeta, lua e corpo menor;
- facção, participante, colônia e território;
- estrutura, arma, módulo, nave e frota;
- pesquisa, missão, tratado, evento e objetivo.

Referências entre entidades usam IDs. Ao carregar save, validar referências quebradas e tratar conteúdo ausente com erro controlado.

### 6.2 Separar definição e instância

**Definição de conteúdo:** descreve o que uma coisa é. Exemplo: classe de nave, tipo de planeta, arma, estrutura, pesquisa ou facção. Deve ser reutilizável e não guardar estado particular de uma partida.

**Instância de jogo:** representa uma ocorrência concreta. Exemplo: a nave específica com casco atual, proprietário, posição, munição e ordens.

Definições devem ser Resources ou dados versionados. Instâncias devem ser classes de estado serializáveis do domínio. Não editar um Resource compartilhado para registrar dano ou progresso de uma unidade.

### 6.3 Estado autoritativo versus estado derivado

Autoritativo: recursos atuais, integridade, posição simulada, propriedade, filas, relações, pesquisas e ordens.

Derivado: gravidade superficial calculada a partir de massa/raio, totais de relatório, indicadores de UI, trajetórias previstas e caches.

Dados derivados podem ser recalculados. Se forem armazenados por desempenho, devem ser reconstruíveis e nunca substituir a fonte autoritativa.

## 7. Relógios, turnos e ordem de atualização

A arquitetura distingue:
- tempo real do dispositivo;
- tempo de apresentação/renderização;
- tempo estratégico da partida;
- passo fixo da simulação física;
- fases de turno e fechamento de rodada.

O relógio do dispositivo nunca decide o resultado físico. Pausar, minimizar ou variar FPS não pode alterar o resultado de uma ação já confirmada.

### 7.1 Fluxo de turno proposto

1. Início do turno: identificar participante ativo e restaurar orçamento de ações.
2. Planejamento: jogador ou IA consulta estado e envia comandos.
3. Validação: verificar propriedade, custo, pré-requisito, alcance, limite e disponibilidade.
4. Resolução de ações imediatas: construção iniciada, pesquisa, ordens, reparo e ações instantâneas.
5. Resolução de combate: lançar projéteis e simular até conclusão ou limite definido.
6. Resolução de impactos: aplicar efeitos e registrar eventos.
7. Verificação de objetivos e encerramento: vitória, derrota, eliminação ou empate.
8. Fim do turno: atualizar efeitos que pertencem ao fim do turno.
9. Fechamento da rodada: economia, manutenção, recarga de escudo, produção, pesquisa e eventos programados, na ordem definida.
10. Próximo turno ou encerramento da partida.

A ordem exata entre produção, manutenção, pesquisa e eventos deve ser formalizada no contrato do Turn Manager antes da implementação. Não permitir que cada módulo escolha seu próprio momento de atualização.

### 7.2 Simulação física

O passo físico fixo aprovado é 1/60 s, com RK4 para projéteis e avaliação de corpos-fonte nos subinstantes. A simulação física pode executar vários passos por ação, mas não deve avançar o relógio estratégico de forma implícita.

O motor de simulação recebe um snapshot mínimo e comandos determinísticos; retorna trajetória, colisão e resultado. O renderizador acompanha o resultado sem controlar a física.

## 8. IA como participante da aplicação

A IA deve usar a mesma API de comandos e consultas disponível ao jogador, com permissões limitadas pelo modelo de percepção.

Arquitetura interna:
1. Perception: constrói o conjunto de fatos conhecidos e a idade da informação.
2. Strategic Planner: define objetivos de médio prazo e prioridades da doutrina.
3. Candidate Generator: gera ações legais possíveis.
4. Evaluator: estima utilidade, custo, risco e oportunidade.
5. Tactical Solver: avalia mira e opções locais usando os mesmos simuladores.
6. Action Executor: envia um comando ao Application Layer.
7. Diagnostics: registra opções, pontuação e razão da escolha.

A IA não deve alterar entidades diretamente. O sistema de dificuldade modifica orçamento de busca e profundidade, não as regras do jogo. Personalidades e doutrinas são dados/configurações, não ramificações espalhadas por todos os módulos.

## 9. Geração procedural e determinismo

Cada partida possui uma seed raiz e fluxos aleatórios separados por finalidade, por exemplo:
- geração da galáxia;
- composição de sistemas;
- distribuição de recursos;
- criação de facções;
- eventos;
- dispersão de armas, quando explicitamente aplicável.

Separar fluxos evita que adicionar uma chamada aleatória em um sistema mude toda a geração de outro sistema.

Toda aleatoriedade que afeta estado precisa ser reproduzível e registrada. Não usar funções aleatórias globais sem controle. A geração procedural deve produzir dados de mundo válidos antes de entregar o mundo ao restante da partida.

## 10. Save, load e migrações

### 10.1 Conteúdo do save

O save deve registrar:
- versão do formato de save;
- versão do jogo e versão do conjunto de definições de conteúdo;
- seed raiz e estado dos fluxos aleatórios;
- relógio estratégico, turno, fase e participante ativo;
- entidades e seus IDs;
- recursos, integridade, propriedade, ordens e filas;
- pesquisa, diplomacia, eventos e objetivos;
- estado necessário para retomar uma resolução interrompida, ou regra explícita de só permitir salvar em pontos seguros;
- checksum/validação de integridade, quando aplicável.

Não salvar nós, referências de cena, objetos temporários de UI ou caches reconstruíveis.

### 10.2 Estratégia de persistência

- Preferir salvar em pontos seguros: entre ações ou em fases de turno claramente definidas.
- Usar escrita atômica: gravar arquivo temporário, validar e substituir o arquivo anterior.
- Manter ao menos um mecanismo de recuperação contra interrupção durante gravação.
- Validar IDs, versões, recursos e referências ao carregar.
- Não sobrescrever um save válido com dados parcialmente carregados.
- Erros devem ser reportados com diagnóstico; não iniciar uma partida silenciosamente com estado incompleto.

### 10.3 Migrações

Cada versão de save possui migração explícita para a versão seguinte. Migrações devem ser sequenciais, testadas com fixtures antigas e nunca depender de dados de UI.

Se uma versão antiga não puder ser convertida sem perda grave, preservar o arquivo original e explicar a incompatibilidade. Fazer backup antes de migração destrutiva.

## 11. Organização prevista do projeto Godot

Estrutura inicial sugerida:

```text
res://
  project.godot
  scenes/
    boot/
    menus/
    match/
    world/
    entities/
    hud/
    dialogs/
  scripts/
    app/
      bootstrap/
      commands/
      turn_manager/
      session/
    domain/
      core/
      world/
      orbital/
      physics/
      combat/
      economy/
      construction/
      research/
      fleets/
      exploration/
      factions/
      ai/
      diplomacy/
      events/
      campaign/
      victory/
    infrastructure/
      persistence/
      random/
      logging/
      content/
      platform/
    presentation/
      cameras/
      controllers/
      hud/
      visualization/
      effects/
  data/
    weapons/
    structures/
    ships/
    planets/
    resources/
    technologies/
    factions/
    events/
    scenarios/
    balance/
  assets/
    models/
    textures/
    materials/
    icons/
    audio/
    fonts/
  shaders/
  tests/
    unit/
    integration/
    simulation/
    fixtures/
  docs/
```

A estrutura pode ser ajustada quando os primeiros módulos forem implementados, mas as fronteiras de responsabilidade devem ser preservadas. Não criar uma pasta ou singleton para cada classe trivial.

## 12. Cenas e nós

As cenas são composições visuais e de interação, não contêineres de regras globais.

Exemplos de cenas:
- Boot: carrega configuração e abre menu.
- MainMenu: nova partida, continuar, configurações.
- MatchRoot: monta a sessão e as camadas visuais.
- SystemView: apresenta estrela, planetas e órbitas.
- PlanetView: apresenta superfície/estado e interações.
- TacticalHUD: recursos, ações, seleção, relatórios e fase do turno.
- FleetView: apresenta frotas e ordens.
- Modal/Dialog: confirmação e detalhes.

O MatchRoot recebe uma sessão de partida e cria representações visuais. Nós de planeta e nave recebem IDs e consultam uma camada de apresentação para obter dados. Não guardam cópias autoritativas de recursos ou integridade.

## 13. Autoloads e serviços globais

Usar Autoload apenas para serviços realmente globais e de ciclo de vida da aplicação, como:
- AppState / navegação global;
- ContentRegistry, se necessário;
- AudioService;
- SaveService;
- LoggingService.

A sessão da partida deve ser criada e destruída explicitamente. Evitar colocar World, Economy, Combat, AI e todos os módulos como Autoloads permanentes: isso cria estado global difícil de testar e favorece dependências ocultas.

Serviços de domínio devem ser instanciados e conectados pela composição da sessão, com dependências explícitas.

## 14. Desempenho e escala no Android

Princípios:
- não instanciar um nó visual para cada dado de simulação;
- simular somente entidades relevantes ao estado ativo, mantendo atualização estratégica compacta para o restante da galáxia;
- separar frequência de atualização estratégica e renderização;
- usar pooling para efeitos e projéteis visuais quando medição justificar;
- evitar processamento contínuo em nós que não precisam de _process;
- usar LOD e níveis de detalhe para sistemas distantes;
- limitar partículas, transparências e materiais caros;
- evitar alocações excessivas em loops de física;
- manter geração procedural fora do caminho crítico de interação sempre que possível;
- perfilar em aparelhos Android reais, não apenas no editor.

Otimização não pode mudar o resultado determinístico. Se for necessário reduzir precisão ou frequência, a regra precisa ser explícita e coberta por testes.

## 15. Estratégia de testes

### 15.1 Testes unitários

Testar fórmulas e regras isoladas: gravidade, colisão, dano, custo, manutenção, pré-requisitos, desempates e condições de vitória.

### 15.2 Testes de integração

Testar contratos entre módulos: comando de disparo → simulador → colisão → dano → verificação de vitória; construção → custo → fila → conclusão → efeito econômico; pesquisa → desbloqueio → disponibilidade de conteúdo.

### 15.3 Testes determinísticos

Executar a mesma partida com a mesma seed e sequência de comandos em múltiplas execuções. Comparar snapshots e logs de eventos. Diferenças devem apontar o primeiro evento divergente.

### 15.4 Testes de desempenho

Criar cenários progressivos com mais corpos, projéteis, facções, eventos e entidades. Medir tempo de simulação, memória, custo de renderização, carregamento e salvamento.

### 15.5 Testes de interface e dispositivo

Validar toque, escalas de tela, orientação paisagem, áreas seguras, legibilidade, pausas/resume, perda de foco, aquecimento e consumo de bateria.

## 16. Ordem de construção da implementação

A ordem abaixo organiza dependências; não elimina os sistemas posteriores do escopo.

1. Fundação do projeto Godot: configuração, convenções, logging, testes e bootstrap.
2. Core da partida: IDs, entidades, estado autoritativo, comandos e validação.
3. Clock e Turn Manager: fases, orçamento de ações e ordem determinística.
4. World e Orbital Simulation: sistema estelar, corpos e posições orbitais.
5. Projectile Physics: escala, RK4, gravidade, prévia e colisão contínua.
6. Combat: armas, dano, escudos, reparo e vitória de duelo.
7. Apresentação vertical: cena de sistema, câmera, HUD, entrada e feedback.
8. Persistence: salvar/carregar uma partida reproduzível.
9. Economy, Construction e Research.
10. Factions e IA tática/estratégica.
11. Fleets, Logistics, Exploration e Colonization.
12. Diplomacy, Espionage, Events, Campaign e modos completos.
13. Geração procedural em escala e otimização de galáxia.
14. Preparação de conteúdo, acessibilidade, áudio, polimento e distribuição Android.

A sequência pode ser paralelizada quando os contratos estiverem estáveis, mas não se deve implementar módulos dependentes antes de existir a API e o teste de integração correspondente.

## 17. Critérios para começar a programação

A arquitetura estará pronta para virar projeto executável quando:
- a versão alvo do Godot e o perfil Android estiverem fixados;
- os contratos de comandos, eventos e estado da partida estiverem definidos;
- a ordem de atualização do Turn Manager estiver fechada;
- os dados de conteúdo e instâncias estiverem separados;
- o contrato de save e os pontos seguros estiverem definidos;
- o primeiro cenário de teste e seus resultados esperados estiverem documentados;
- houver um plano de validação em dispositivo Android.

## 18. Decisões e pendências

| Tema | Direção arquitetural | Situação |
|---|---|---|
| Engine | Godot 4 + GDScript tipado | Direção planejada |
| Camadas | Apresentação, Aplicação, Domínio, Dados/Persistência, Infraestrutura | Proposta arquitetural |
| Regras de jogo | Independentes de cenas e UI | Princípio obrigatório |
| Comunicação | Comandos, consultas e eventos tipados | Proposta arquitetural |
| Estado | Autoritativo separado de estado derivado | Princípio obrigatório |
| Conteúdo | Definições separadas de instâncias | Princípio obrigatório |
| Simulação | Determinística, passo físico fixo, independente de FPS | Regra aprovada nos contratos centrais |
| IA | Mesmo validador e simuladores do jogador | Regra aprovada nos contratos centrais |
| Persistência | Save versionado, migrações e gravação segura | Proposta arquitetural |
| Multiplayer | Não implementar agora; não bloquear evolução futura | Direção provisória |
| Godot exato / renderer | Fixar após teste inicial em aparelhos-alvo | Pendente |

## 19. Relação com os documentos de design

Este documento define organização e fronteiras técnicas. As regras de comportamento continuam nos documentos especializados e em **ESPECIFICACOES_TECNICAS_CENTRAIS.md**. Se surgir conflito:
1. contratos técnicos centrais prevalecem para escala, simulação, combate básico, vitória e IA;
2. documentos especializados definem o comportamento detalhado de cada sistema;
3. este documento define onde e por quais contratos as regras são implementadas;
4. decisões novas devem ser registradas nos documentos correspondentes antes de codificar.

Nenhuma descrição neste documento significa que o recurso já existe no jogo. O repositório permanece em planejamento documental até a criação e validação do projeto Godot.


## 20. Contratos operacionais normativos

A ordem exata do Turn Manager, os envelopes de comandos e eventos, a atomicidade das ações, a idempotência, a ordenação de simultaneidade e o contrato de save/load estão definidos em [CONTRATOS_OPERACIONAIS.md](CONTRATOS_OPERACIONAIS.md). Esse documento é normativo para a implementação e complementa esta arquitetura. Não duplicar seus protocolos aqui; mudanças devem atualizar o contrato e os testes de aceitação correspondentes.


## 21. Modelo de dados normativo

As identidades, tipos, unidades, relações, definições de conteúdo, instâncias, estado derivado e estrutura canônica das entidades estão definidos em [MODELO_DE_DADOS_CANONICO.md](MODELO_DE_DADOS_CANONICO.md). Esse documento é a autoridade para o formato lógico dos dados do domínio. A arquitetura define as camadas e dependências; o modelo de dados define o que cada sistema representa e como referencia as entidades.


## 22. Schemas formais e Resources Godot

O documento [Schemas Formais e Resources Godot](SCHEMAS_E_RESOURCES.md) traduz o Modelo de Dados Canônico em contratos de implementação: campos obrigatórios, tipos, invariantes, separação entre Resources e instâncias mutáveis, componentes de domínio, catálogo de conteúdo, validação, serialização e testes de aceitação. Ele é subordinado ao Modelo de Dados Canônico e complementa os Contratos Operacionais. Os exemplos ainda são especificações; não representam código já criado.
