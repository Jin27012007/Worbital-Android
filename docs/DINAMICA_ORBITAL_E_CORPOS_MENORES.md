# ASTRAL FRONT — Dinâmica Orbital e Corpos Menores

> Documento complementar ao CONCEITO_BASE.md e ao FISICA_PLANETARIA.md. Define o comportamento orbital de estrelas, planetas, luas, planetoides e asteroides, além de suas funções táticas e econômicas. Os valores numéricos são parâmetros iniciais de design e precisam de prototipagem.

## 1. Objetivo e identidade do sistema

O sistema estelar deve funcionar como um ambiente estratégico vivo. Planetas não serão os únicos corpos relevantes: luas, planetoides, asteroides, cinturões e agrupamentos de detritos poderão alterar rotas, oferecer recursos, criar posições de apoio e gerar riscos.

A presença desses corpos é também um diferencial de identidade. O jogo não deve apresentar apenas dois planetas disparando um contra o outro ao redor de uma estrela. O jogador precisa reconhecer um sistema com geografia orbital própria, oportunidades de exploração e objetivos que não se resumem a destruir o planeta adversário.

**Princípios**
- Corpos celestes precisam ter função visual, tática ou econômica identificável.
- A complexidade orbital deve crescer por etapas; não começar com simulação gravitacional completa de todos os objetos.
- A prévia de trajetória e o resultado real precisam usar o mesmo estado orbital e o mesmo modelo de cálculo.
- A presença de luas e asteroides não pode tornar a tela do celular confusa nem o turno excessivamente lento.
- O jogo deve comunicar quando um corpo é destrutível, explorável, capturável ou apenas parte do cenário.

## 2. Hierarquia do sistema

A organização padrão é hierárquica:

1. Estrela ou remanescente estelar no centro do sistema.
2. Planetas em órbita ao redor da estrela.
3. Luas em órbita ao redor de planetas.
4. Planetoides e asteroides em órbitas independentes ao redor da estrela, ou em grupos orbitais.
5. Detritos e fragmentos, normalmente tratados como efeitos ou zonas de perigo simplificadas.

Um sistema pode ter mais de uma estrela em modos especiais, mas sistemas binários ficam fora do primeiro protótipo.

Cada corpo deve possuir um identificador estável, massa, raio, posição, velocidade, tipo, propriedades físicas relevantes e relação orbital com seu corpo primário, quando houver.

## 3. Modelo de órbitas

### 3.1 Etapas de simulação

**MVP**
- Órbitas planetárias circulares e coplanares.
- Luas em órbitas circulares ao redor do planeta hospedeiro.
- Asteroides e planetoides em trajetórias determinísticas pré-calculadas ou por elementos orbitais simplificados.
- Estrela como fonte dominante de gravidade.
- Sem cálculo N-body contínuo.

**Etapa intermediária**
- Órbitas elípticas.
- Inclinações orbitais limitadas.
- Perturbação simplificada entre planeta e lua.
- Janelas de aproximação e interceptação.
- Risco de colisão calculado por aproximação de distância mínima.

**Etapa avançada**
- Perturbações gravitacionais relevantes entre corpos selecionados.
- Captura e escape orbital em cenários especiais.
- Colisões e fragmentações com resultados simplificados.
- Alterações de órbita após eventos de perda de massa estelar ou impactos grandes.

### 3.2 Elementos orbitais mínimos

Para cada órbita, armazenar:
- corpo primário;
- semieixo maior ou distância orbital média;
- excentricidade;
- inclinação;
- orientação do plano orbital;
- fase ou anomalia inicial;
- período orbital derivado ou definido pelo cenário.

O sistema não precisa exibir todos esses valores ao jogador por padrão. O relatório avançado pode mostrar distância, período, excentricidade e estabilidade.

### 3.3 Determinismo e tempo

- A simulação usa passo fixo e estado reproduzível por seed.
- Turnos podem avançar o tempo orbital em intervalos definidos.
- A velocidade de simulação visual não pode alterar o resultado físico.
- Previsões de trajetória usam a mesma versão do estado orbital que será usada na resolução.
- Em partidas online, o servidor ou autoridade da partida valida o resultado; clientes não decidem colisões independentemente.
- Corpos decorativos podem usar animação visual separada, desde que não sejam confundidos com objetos físicos.

### 3.4 Estabilidade e legibilidade

- Não gerar órbitas que cruzem umas às outras sem que isso seja uma característica intencional do cenário.
- Luas precisam permanecer dentro de uma região orbital estável simplificada ao redor do planeta.
- Evitar luas excessivamente próximas, que possam ser destruídas por marés ou limites de estabilidade, salvo missão específica.
- Manter separação visual suficiente para selecionar corpos em tela.
- Se uma órbita for instável por design, o briefing deve explicar o risco e a janela de tempo relevante.

## 4. Luas

Luas são corpos celestes completos em escala menor, com propriedades próprias e relação gravitacional com um planeta. Não devem ser apenas acessórios decorativos.

### 4.1 Tipos de lua

| Tipo | Características | Possibilidades de jogo |
|---|---|---|
| Rochosa | superfície sólida, crateras e minerais | mineração, base, radar e defesa |
| Gelada | crosta de gelo e possíveis reservatórios internos | água/voláteis, pesquisa e instalações térmicas |
| Vulcânica | atividade geológica e calor intenso | recursos raros e geração especializada, com risco |
| Metálica | alta densidade e depósitos metálicos | mineração eficiente e fabricação |
| Capturada | origem como asteroide ou pequeno corpo capturado | órbita potencialmente excêntrica e missão de estabilização |
| Oceânica | líquido sob ou sobre a superfície, conforme cenário | pesquisa, extração de voláteis e instalações especiais |

Os tipos são arquétipos de geração e podem combinar características, mas cada lua deve ter uma identidade principal clara.

### 4.2 Propriedades próprias

Cada lua possui:
- raio e massa;
- gravidade superficial;
- composição e recursos;
- temperatura e atmosfera, se aplicável;
- rotação e estado de maré;
- integridade e superfície;
- slots ou áreas de instalação adequados ao tamanho.

Luas pequenas não devem receber a mesma quantidade de estruturas de um planeta. Algumas podem não ter espaço para construção permanente e servir apenas como fonte de recursos, ponto de observação ou obstáculo orbital.

### 4.3 Marés e rotação sincronizada

- Muitas luas podem começar com rotação sincronizada: o mesmo hemisfério aponta para o planeta.
- A sincronização é inicialmente visual e de cenário; não exige simular dissipação de maré.
- Marés podem afetar oceanos, gelo ou atividade geológica apenas em mapas especiais.
- A proximidade da lua pode gerar bônus ou riscos anunciados, nunca penalidade oculta.
- A influência de maré não deve ser confundida com a gravidade que controla a órbita.

### 4.4 Funções estratégicas

Luas podem oferecer:
- mineração de recursos específicos;
- radar ou observação avançada;
- instalações de apoio e reparo;
- posições de lançamento para projéteis ou unidades em modos avançados;
- controle de rotas e pontos de passagem;
- objetivos secundários de captura, defesa ou sabotagem.

Uma lua não deve automaticamente conceder vantagem ao planeta que a possui. O jogador precisa investir em infraestrutura, transporte e proteção para extrair seu valor.

### 4.5 Relação com o planeta hospedeiro

- A lua orbita seu planeta, e o conjunto planeta-lua orbita a estrela.
- A interface deve permitir alternar foco entre planeta e lua.
- A destruição do planeta hospedeiro não deve apagar a lua sem resolução: conforme o evento e a velocidade resultante, ela pode ser ejetada, permanecer em órbita temporária ou colidir com fragmentos.
- No MVP, esse resultado pode ser escolhido por regras de cenário, sem simulação completa de três corpos.
- Luas podem ser destruídas por armas adequadas, mas devem exigir esforço proporcional à sua massa e defesa.

## 5. Planetoides

Planetoides são corpos menores que planetas, mas grandes o suficiente para possuir identidade geológica, gravidade própria e, em alguns casos, uma superfície estável. A categoria serve para corpos intermediários entre luas pequenas, planetas anões e grandes asteroides; a classificação de jogo não pretende substituir definições astronômicas oficiais.

### 5.1 Arquétipos

- **Planetoide rochoso:** mineração e instalação de pequeno porte.
- **Planetoide metálico:** depósitos de Metal e alta densidade.
- **Planetoide gelado:** voláteis, gelo e recursos para sistemas térmicos.
- **Planetoide carbonáceo:** materiais raros e pesquisa.
- **Planetoide fragmentado:** corpo irregular com regiões instáveis e risco de desprendimento.
- **Planetoide errante:** não está ligado a uma órbita estável de planeta; pode cruzar o sistema em missão especial.

### 5.2 Mecânicas

- Gravidade baixa limita construção pesada e pode exigir ancoragem.
- A superfície irregular oferece poucos locais adequados para instalações.
- Recursos podem ser abundantes, mas a extração exige equipamento especializado.
- Planetoides podem ser capturados por uma órbita em missões especiais, mas isso deve ser uma ação cara e previsível.
- Planetoides podem funcionar como objetivos neutros disputados pelos jogadores.

Não permitir que todo planetoide seja colonizado. Alguns são pequenos demais, instáveis ou pobres em recursos; podem ser apenas pontos de mineração temporária.

## 6. Asteroides e cinturões

Asteroides são corpos menores e irregulares, normalmente sem gravidade superficial relevante para a jogabilidade. Sua importância vem de recursos, movimento, cobertura e perigo de colisão.

### 6.1 Tipos de asteroide

| Tipo | Conteúdo potencial | Uso |
|---|---|---|
| Rochoso | materiais comuns | Metal e construção |
| Metálico | ferro, níquel e ligas representadas como recursos de jogo | grande rendimento de Metal |
| Carbonáceo | compostos voláteis e materiais ricos em carbono | pesquisa e processos especiais |
| Gelado | água e voláteis | suporte de vida ou refrigeração em modos futuros |
| Rico em cristal | depósitos raros | Cristal, com baixa frequência |
| Fragmentado | vários blocos menores | mineração rápida, mas logística difícil |

Os nomes e recursos devem permanecer compatíveis com a economia definida em CONCEITO_BASE.md. Não introduzir uma lista extensa de recursos só para cada tipo de asteroide.

### 6.2 Asteroide individual

Cada asteroide relevante pode ter:
- posição e velocidade orbital;
- tamanho aproximado;
- classe de composição;
- quantidade estimada de recursos;
- estabilidade estrutural;
- estado: intacto, minerado, fragmentado ou capturado.

Asteroides puramente decorativos podem ser agrupados em um campo visual sem simular cada objeto individualmente.

### 6.3 Cinturões e campos

- Um cinturão é uma região com população de asteroides, não uma parede sólida de rochas.
- O mapa deve mostrar densidade visual e rotas seguras, sem representar cada pedra como obstáculo físico.
- A navegação por cinturões pode exigir radar ou gastar uma ação para identificar trajetórias seguras.
- Campos densos podem criar risco de dano a naves ou projéteis em cenários específicos.
- Cinturões podem oferecer extração contínua limitada por capacidade de armazenamento e tempo.
- O jogador deve poder disputar pontos de extração, proteger plataformas ou interromper operações inimigas.

### 6.4 Mineração

A mineração deve ter etapas legíveis:
1. Detectar o corpo com radar ou observação.
2. Identificar a composição aproximada.
3. Enviar extrator, nave ou unidade apropriada.
4. Extrair durante determinado número de turnos.
5. Transportar o material até o planeta ou depósito.

A mineração não deve conceder recursos instantaneamente em qualquer distância. Distância, capacidade de carga, risco e tempo criam escolhas logísticas.

No primeiro protótipo, simplificar para um ponto de mineração com rendimento por rodada, sem navegação autônoma complexa.

## 7. Outros corpos e fenômenos orbitais

### 7.1 Cometas

- Corpos gelados em órbitas muito excêntricas.
- Podem oferecer água e voláteis, além de trajetórias previsíveis.
- A aproximação da estrela pode produzir cauda visual e perda gradual de material.
- Não devem ser confundidos com asteroides comuns; seu comportamento de aproximação e sublimação é a identidade principal.

### 7.2 Detritos e anéis

- Anéis podem aparecer em planetas ou como regiões de fragmentos ao redor de corpos.
- Para desempenho, representar anéis como partículas visuais ou faixas, não milhares de objetos com colisão individual.
- Detritos de combate podem criar zonas de risco temporárias.
- A densidade do campo e a duração do risco devem ser exibidas no HUD.

### 7.3 Nuvens de poeira e gás

- São elementos de ambiente e ocultação visual, não obstáculos sólidos.
- Podem reduzir a qualidade de sensores ou a visibilidade em cenários específicos.
- Não devem esconder informações críticas sem ferramentas de detecção e feedback.

## 8. Colisões, captura e destruição de corpos

### 8.1 Colisões

Colisões entre corpos podem ocorrer em eventos roteirizados ou em simulação avançada. O resultado depende da massa relativa, velocidade e composição, mas o jogo pode usar classes de resultado:
- impacto superficial;
- fragmentação do corpo menor;
- fusão ou acreção simplificada;
- ejeção de detritos;
- alteração orbital;
- destruição catastrófica.

Não simular hidrodinâmica de impacto. Usar resultados determinísticos e efeitos visuais proporcionais.

### 8.2 Captura gravitacional

Capturar um asteroide ou planetoide exige dissipar energia ou usar uma intervenção no modelo do jogo; gravidade sozinha não garante captura permanente em uma passagem simples de dois corpos.

Para manter coerência:
- captura pode ser uma missão de engenharia com propulsores, rebocadores ou estruturas especiais;
- deve exigir custo, tempo e posição adequada;
- falha ou interrupção pode deixar o corpo em trajetória de passagem;
- o sistema deve mostrar a órbita prevista antes da confirmação.

### 8.3 Destruição

- Asteroides pequenos podem ser fragmentados por armas de menor porte.
- Planetoides e luas exigem energia e munição proporcionais à massa e à estrutura.
- Destruir um corpo pode espalhar fragmentos e criar uma zona de perigo.
- A fragmentação não deve gerar centenas de objetos físicos independentes: usar grupos de detritos com trajetória simplificada.
- A destruição pode liberar recursos, mas o rendimento deve ser limitado e não superar automaticamente a mineração controlada.

## 9. Navegação, lançamento e linhas de ataque

- Planetas, luas e planetoides podem servir como referências para janelas de disparo.
- A gravidade de corpos grandes pode curvar trajetórias de projéteis quando o modelo avançado estiver habilitado.
- Asteroides podem bloquear disparos ou ser usados como cobertura apenas se o objeto for marcado como colisível.
- A interface deve diferenciar claramente corpo físico, marcador orbital, trilha visual e região de perigo.
- A mira deve prever colisões com corpos relevantes e informar se a trajetória é aproximada.
- Não permitir que objetos cosméticos alterem resultados de combate.

## 10. Geração procedural do sistema

A geração usa seed para reproduzir sistemas em testes e partidas.

Ordem sugerida:
1. Criar estrela e definir massa, luminosidade e classe.
2. Definir quantidade de planetas e zonas orbitais.
3. Criar órbitas planetárias estáveis dentro das regras do cenário.
4. Adicionar luas respeitando limites de tamanho, distância e estabilidade.
5. Distribuir planetoides em órbitas independentes ou como corpos capturados.
6. Criar cinturões e grupos de asteroides em regiões permitidas.
7. Adicionar cometas e detritos como eventos ou objetos especiais.
8. Distribuir recursos conforme composição.
9. Definir pontos de interesse, rotas e objetivos.
10. Validar estabilidade simplificada, acessibilidade e equilíbrio entre jogadores.

### 10.1 Limites de geração para o protótipo

Como ponto de partida, não como regra definitiva:
- 1 estrela;
- 2 a 4 planetas relevantes;
- 0 a 2 luas por planeta;
- 1 a 3 planetoides importantes;
- 1 cinturão de asteroides ou alguns grupos menores;
- asteroides decorativos em quantidade visual controlada.

Sistemas de campanha podem exceder esses limites. O número de corpos com física ativa deve ser menor que o número de objetos visuais.

### 10.2 Equilíbrio

- Recursos raros não podem surgir sempre ao lado do mesmo jogador.
- Distância e tempo de viagem devem ser considerados na distribuição de pontos de mineração.
- Luas e planetoides estratégicos precisam ter rotas de acesso comparáveis ou objetivos neutros.
- O gerador deve validar que nenhum jogador começa sem recursos suficientes para agir.
- Modos competitivos podem usar sistemas pré-gerados e simétricos para reduzir aleatoriedade injusta.

## 11. Interface e leitura em Android

A interface deve apresentar:
- mapa orbital com órbitas e corpos selecionáveis;
- filtros para planetas, luas, planetoides, asteroides e objetivos;
- legenda visual consistente por classe de corpo;
- painel de inspeção com massa ou tamanho, órbita, recursos e estado;
- distância e tempo estimado até alvos, quando transporte existir;
- aviso de aproximação, colisão ou instabilidade;
- opção de ocultar trilhas e objetos não relevantes.

A câmera deve permitir:
- visão geral do sistema;
- foco em planeta e suas luas;
- foco em cinturão ou campo de asteroides;
- retorno rápido ao corpo controlado pelo jogador.

Em telas pequenas, a seleção por lista deve complementar o toque direto nos objetos.

## 12. Escopo por fase

**P0 — Sistema visual:** estrela, planetas, órbitas e luas visíveis; luas sem mecânica complexa.

**P1 — Corpos interativos:** luas selecionáveis com ficha própria; asteroides como pontos de recurso; planetoides como objetivos neutros.

**P2 — Economia e logística:** extração por rodada, capacidade, transporte simplificado e disputa de pontos de mineração.

**P3 — Dinâmica orbital expandida:** órbitas elípticas, inclinações, aproximações, colisões previstas e perturbações selecionadas.

**P4 — Eventos avançados:** captura, fragmentação, detritos perigosos, cometas e alterações orbitais após eventos estelares.

Não exigir que todas as fases estejam prontas para lançar o primeiro protótipo. A presença visual de luas pode entrar cedo; a simulação complexa deve vir depois.

## 13. Critérios de aceitação

- O sistema pode gerar planetas com zero, uma ou mais luas sem quebrar a estabilidade simplificada.
- Uma lua é selecionável e apresenta dados próprios.
- Luas e planetas não compartilham automaticamente o mesmo conjunto de atributos ou slots.
- Asteroides identificados como recursos podem ser minerados e esgotados.
- Planetoides podem servir como objetivos e pontos de apoio, respeitando suas limitações.
- Cinturões não são tratados como paredes sólidas nem exigem colisão individual de cada partícula.
- Corpos cosméticos não alteram a física da partida.
- A geração por seed reproduz o mesmo sistema.
- A prévia orbital e a resolução usam o mesmo estado e as mesmas regras.
- O número de corpos com física ativa permanece dentro do orçamento de desempenho Android.

## 14. Decisões reservadas para prototipagem

- Número máximo de corpos com física ativa.
- Limites de órbitas estáveis para luas e planetoides.
- Se asteroides podem ser alvos de armas em todos os modos.
- Tempo, rendimento e capacidade de mineração.
- Se luas podem receber estruturas defensivas e armas.
- Como transportar recursos entre corpos.
- Quanto da dinâmica orbital avançada entra em partidas versus.
- Como resolver colisões sem simulação N-body completa.


## Documento complementar: eventos dinâmicos

A utilização de cometas, asteroides, perturbações orbitais, detritos, anomalias e eventos estelares como acontecimentos de partida está especificada em [EVENTOS_DINAMICOS.md](EVENTOS_DINAMICOS.md). Este documento define os corpos e as regras orbitais que esses eventos devem respeitar.


## Documento complementar: geração procedural

A distribuição de sistemas, órbitas, luas, asteroides, cometas, cinturões e conectividade espacial segue a arquitetura descrita em [GERACAO_PROCEDURAL_E_SIMULACAO.md](GERACAO_PROCEDURAL_E_SIMULACAO.md). Este documento continua definindo a dinâmica orbital e as regras dos corpos menores.

## 11. Contrato de órbitas e interação gravitacional com projéteis

As órbitas planetárias do modelo estratégico podem permanecer controladas e analíticas, com fase, raio orbital e velocidade angular definidos pelo estado do sistema. A simulação de projéteis é separada: durante o voo, a aceleração é a soma vetorial das contribuições gravitacionais da estrela e dos planetas existentes.

A gravidade planetária influencia projéteis, mas não perturba gravitacionalmente as órbitas controladas dos planetas nesta camada do modelo. Não há integração N-body entre corpos celestes nesta regra. As posições dos corpos-fonte são avaliadas nos instantes necessários ao integrador do projétil, inclusive nos subinstantes do RK4.

Colisões são contínuas e consideram o deslocamento do projétil e do corpo durante o passo. A primeira interseção temporal encerra o projétil. O passo fixo inicial é 1/60 s; a prévia e a execução usam o mesmo algoritmo e os mesmos parâmetros. O contrato detalhado de unidades, integrador, proteção numérica e colisões está em `ESPECIFICACOES_TECNICAS_CENTRAIS.md` e é normativo.
