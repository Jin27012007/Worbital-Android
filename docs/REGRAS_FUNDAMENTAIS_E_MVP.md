# ASTRAL FRONT — Regras Fundamentais e Contrato do MVP

> Documento de consolidação das regras transversais do primeiro protótipo jogável. Criado em 13/12/2026 a partir da auditoria geral e dos documentos de conceito, combate, física, economia e dinâmica orbital.
>
> **Status: proposta para aprovação.** As regras abaixo são uma base coerente para iniciar o protótipo, não decisões aprovadas automaticamente. Parâmetros marcados como provisórios devem ser validados em jogo.

## 1. Objetivo do MVP

O MVP deve provar que o núcleo de ASTRAL FRONT é divertido, compreensível e tecnicamente viável em Android. Não é uma versão reduzida de todos os sistemas descritos no repositório.

A primeira fatia jogável contém:
- um sistema estelar;
- uma estrela e dois planetas controlados por lados opostos;
- órbitas circulares, coplanares e determinísticas;
- combate por turnos com um canhão cinético;
- mira por ângulo e potência, com prévia de trajetória;
- gravidade combinada da estrela e dos dois planetas durante o voo do projétil;
- escudo e núcleo como alvos de dano;
- uma ação principal por jogador por rodada;
- projéteis persistentes que continuam avançando durante os turnos subsequentes;
- condição de vitória por destruição do núcleo adversário;
- partida local contra uma IA simples baseada em regras;
- salvamento e carregamento local de uma partida.

Fora do MVP: luas, asteroides, cinturões, planetas adicionais, frotas, naves, colonização, economia complexa, pesquisa, diplomacia, espionagem, eventos, campanha, geração procedural de galáxias, multiplayer online e destruição detalhada de estruturas.

## 2. Vocabulário e relógio autoritativo

- **Turno:** oportunidade de um lado executar uma ação principal.
- **Rodada:** sequência completa em que os dois lados recebem um turno.
- **Passo físico:** intervalo numérico pequeno usado internamente para calcular a trajetória de um projétil. Não é um turno nem avança a economia.
- **Tempo orbital:** relógio estratégico que avança uma vez ao final de cada rodada.
- **Resolução de disparo:** simulação contínua e determinística do projétil até colidir, sair dos limites definidos ou atingir seu tempo máximo de vida.

A rodada é a unidade autoritativa para produção, recargas e movimento orbital no MVP. Nenhum subsistema pode avançar seu próprio relógio estratégico independentemente.

## 3. Sequência proposta de rodada

1. **Turno do lado ativo:** executar uma ação principal válida.
2. **Ação e tempo do turno:** a ação é aplicada; em seguida, o intervalo de tempo correspondente ao turno é simulado. Todos os projéteis ativos continuam viajando durante esse intervalo, inclusive os disparados em turnos anteriores.
3. **Avanço orbital:** avançar as posições dos planetas pelo mesmo intervalo de tempo simulado.
4. **Eventos e impactos:** resolver colisões e impactos no instante em que ocorrerem dentro do intervalo. Um impacto não cancela retroativamente a ação já executada pelo jogador do turno atual.
5. **Verificação de fim:** verificar vitória, derrota, empate ou limite de rodada.
6. **Próximo lado:** entregar o turno ao adversário.
7. **Fechamento da rodada:** depois que os dois lados agirem, atualizar recursos, recargas e efeitos periódicos; então iniciar a rodada seguinte.

**Regra importante:** os planetas avançam depois de cada ação de jogador, não depois da rodada completa. Portanto, cada lado toma sua decisão diante de uma configuração orbital diferente: o segundo jogador recebe o turno após o avanço provocado pela ação do primeiro. A produção de recursos e as atualizações periódicas acontecem apenas depois que ambos concluírem seus turnos, preparando a economia para a rodada seguinte. Projéteis não pausam quando muda o jogador: continuam avançando durante o intervalo de tempo de cada turno.

## 4. Ações e disparos

Cada jogador recebe **uma ação principal por turno**. No MVP, as ações disponíveis são:

- **Disparar:** escolher ângulo e potência, visualizar a trajetória prevista e confirmar o tiro.
- **Reparar:** recuperar uma quantidade limitada de integridade do núcleo, se houver recurso e se o limite de reparo permitir.
- **Construir:** pagar o custo de uma estrutura básica e instalá-la em um espaço disponível.
- **Pesquisar:** selecionar ou avançar o projeto tecnológico disponível, respeitando laboratório, pré-requisitos e recursos.
- **Passar:** encerrar o turno sem executar outra ação.

Construção e pesquisa consomem a mesma ação principal que um disparo. Para manter o MVP controlável, o catálogo inicial terá apenas reator, mina e laboratório, além de uma árvore tecnológica curta com poucos desbloqueios diretamente ligados ao combate. Não haverá filas industriais, múltiplas pesquisas simultâneas ou catálogo completo de armas nesta fase. Estruturas básicas são instaladas ao confirmar a ação; não há cronômetro de construção no MVP. A estrutura entra em operação após a instalação, desde que seus requisitos sejam atendidos.

O disparo cria um projétil persistente e encerra a ação de disparar; o turno passa ao adversário sem esperar pelo impacto. Enquanto estiver ativo:
- o projétil avança durante o intervalo de tempo de cada turno, independentemente de quem esteja agindo;
- a simulação física usa passos fixos;
- os planetas avançam pelo mesmo intervalo de tempo, mantendo coerência temporal entre órbitas e trajetória;
- o projétil pode atingir um planeta, a estrela ou outro corpo válido entre turnos; o impacto é aplicado no instante simulado da colisão;
- o adversário pode executar sua ação normalmente enquanto o projétil está em voo, inclusive reparar ou preparar uma defesa se essas ações estiverem disponíveis;
- um projétil não pode ser atingido várias vezes nem continuar ativo depois de uma colisão, expiração ou saída da região válida;
- o resultado real e a prévia de mira usam o mesmo integrador, parâmetros e regras de colisão.

O tempo de simulação não depende do tempo real que a pessoa leva para escolher uma ação. Cada turno representa um intervalo fixo de tempo de jogo. Assim, a viagem do projétil continua enquanto o adversário age, mas o jogo permanece determinístico e reproduzível.

## 5. Modelo orbital do MVP

- Uma estrela central e dois planetas.
- Órbitas circulares, coplanares e com velocidade angular constante.
- Os planetas não colidem nem perturbam gravitacionalmente um ao outro no MVP.
- As posições orbitais são calculadas analiticamente a partir de fase inicial, raio orbital e tempo orbital acumulado; não usar integração física para manter as órbitas circulares.
- O tempo orbital avança uma vez depois de cada ação de jogador, ou seja, duas vezes por rodada completa.
- O disparo usa a posição e a velocidade dos corpos no instante em que o jogador confirma a ação. Durante o intervalo fixo do turno, órbitas e todos os projéteis ativos avançam juntos no mesmo relógio de simulação.
- A estrela e os dois planetas são fontes gravitacionais durante todo o voo do projétil.
- A aceleração gravitacional resultante é a soma das contribuições dos três corpos, calculadas a partir de suas posições no instante simulado. Não há troca abrupta de modelo ao entrar ou sair de uma região de influência.
- Os planetas continuam suas órbitas circulares durante a simulação do projétil; suas posições usadas no cálculo gravitacional são atualizadas em cada passo físico.
- A colisão com a superfície de um planeta ou com a estrela encerra a trajetória e resolve o impacto. O projétil não atravessa corpos sólidos.
- Não há perturbação gravitacional entre os próprios planetas no cálculo de suas órbitas; as órbitas circulares permanecem controladas e analíticas. A gravidade planetária afeta projéteis, não a estabilidade orbital dos planetas.
- A rotação visual dos planetas não altera a simulação de combate nesta fase.

## 6. Modelo físico e convenções numéricas

A simulação deve usar unidades internas consistentes e independentes de pixels. A escala visual é uma conversão de apresentação, não uma unidade física.

Proposta inicial:
- coordenadas em unidades de mundo (UW);
- tempo físico em segundos simulados;
- massa em unidades de massa de jogo (UM);
- velocidade em UW/s;
- aceleração em UW/s²;
- ângulo em radianos internamente, graus na interface;
- passo fixo inicial de 1/60 s para integração de projéteis e avanço temporal orbital durante a janela simulada de cada turno;
- integrador RK4 (Runge–Kutta de quarta ordem), com passo fixo de 1/60 s, conforme o contrato técnico aprovado;
- colisão do projétil com corpos representados por volumes esféricos/circulares simplificados, com teste contínuo entre posições consecutivas para reduzir tunneling.

A constante gravitacional e as massas da estrela e dos planetas serão calibradas para a escala do cenário. A aceleração do projétil será calculada pela soma vetorial da gravidade de cada corpo, usando suas posições atualizadas em cada passo. Não copiar constantes astronômicas reais sem converter a escala: o objetivo é um modelo estável e legível, não uma simulação científica de precisão.

Como o projétil é encerrado ao tocar a superfície física de um corpo, o cálculo nunca deve avaliar a gravidade dentro do raio sólido de um corpo. A implementação deve ainda proteger divisões por distâncias nulas ou inválidas e limitar a duração máxima de cada simulação. Não usar uma troca abrupta entre gravidade estelar e planetária: as contribuições são somadas continuamente.

A trajetória deve ter limite máximo de tempo e região de validade. Se o projétil não colidir antes desses limites, o disparo termina como erro/tiro perdido. Esses limites precisam ser parâmetros centralizados, não números repetidos em scripts diferentes.

## 7. Combate e dano

No MVP:
- cada planeta possui um escudo e um núcleo com integridade;
- estruturas construídas no MVP não são alvos individuais e não recebem dano localizado;
- os impactos não reduzem a produção nem desativam diretamente Reatores, Minas ou Laboratórios; as estruturas permanecem operacionais enquanto o planeta estiver em condições de funcionar;
- dano individual a estruturas, módulos, superfície e slots de construção fica reservado para uma expansão posterior;
- o dano reduz primeiro o escudo;
- dano excedente, ou dano após o escudo acabar, atinge o núcleo;
- o núcleo chegar a zero encerra a partida imediatamente;
- não há dano localizado, crateras funcionais, atmosfera, incêndio, fragmentação ou destruição individual de edifícios;
- a prévia informa trajetória estimada e alvo provável, mas não promete dano exato quando houver variáveis de impacto.

Os valores de vida, escudo, dano, custo e reparo serão centralizados em uma configuração de balanceamento e tratados como parâmetros provisórios até testes.

## 8. Economia mínima

A economia do MVP deve ser pequena o suficiente para apoiar decisões táticas sem criar uma segunda camada de jogo antes de o combate funcionar.

Proposta:
- começar com **Energia**, **Metal** e **Dados científicos**; Cristal fica fora do MVP;
- Energia sustenta sistemas e pode limitar disparos ou estruturas; Metal paga construções e reparos; Dados científicos são gerados por laboratório e usados exclusivamente em pesquisa;
- cada planeta começa com uma produção básica pequena de Energia e uma reserva inicial de Metal; Dados científicos começam sem produção até existir um laboratório;
- a produção periódica é creditada no fechamento da rodada, depois que ambos os jogadores agirem, e fica disponível na rodada seguinte;
- a economia inicial terá armazenamento e taxas simples, sem comércio, manutenção complexa ou especializações planetárias;
- nenhum recurso pode ser debitado se a ação falhar na validação;
- custos e rendimentos devem existir em uma única configuração de dados.

O catálogo econômico do MVP será limitado a três estruturas: **Reator** (aumenta a produção de Energia), **Mina** (produz Metal) e **Laboratório** (produz Dados científicos). Cada planeta terá poucos espaços de construção, com limite inicial recomendado de três estruturas construídas. Os custos e rendimentos serão centralizados e ajustados por testes; não serão copiados como valores definitivos dos documentos conceituais.

A pesquisa terá uma única fila/projeto ativo por planeta e poucos desbloqueios. A primeira versão deve testar duas escolhas: uma melhoria moderada de artilharia cinética e uma melhoria de proteção/recuperação de escudo. Pesquisa exige laboratório, consome Dados científicos e pode exigir Energia ou Metal conforme o projeto. O progresso é aplicado no fechamento da rodada; uma pesquisa concluída libera seu efeito na rodada seguinte. Não haverá pesquisa instantânea nem bônus ilimitados.

Para impedir que a economia decida a partida antes de o combate ser validado, os custos devem ser baixos o bastante para que o jogador consiga experimentar construir e pesquisar, mas altos o bastante para que essas ações tenham custo de oportunidade. Nenhum número de balanceamento será considerado final antes de partidas de teste.

## 9. IA e formato da primeira partida

A primeira partida será **um jogador humano contra uma IA local simples**, sem conexão de rede. A IA:
- só pode escolher ações disponíveis ao jogador;
- respeita os mesmos custos, limites e informações;
- não conhece resultados futuros nem recebe a trajetória real antes de calcular sua própria mira;
- pode usar busca limitada de ângulos e potências com a mesma função de prévia;
- deve ter comportamento previsível o bastante para depuração.

Um modo local de dois jogadores no mesmo aparelho pode ser adicionado sem alterar as regras centrais, mas não é requisito para validar o MVP. Multiplayer online está fora de escopo.

## 10. Salvamento inicial

O save do MVP deve armazenar o estado completo necessário para continuar uma partida, incluindo:
- versão do formato de save;
- seed e parâmetros do cenário;
- rodada atual e lado ativo;
- estado orbital e fase dos planetas;
- recursos, escudos, integridade e parâmetros de cada planeta;
- estado da IA necessário para continuidade;
- configurações de partida.

A seed serve para reconstruir o cenário inicial; não substitui o estado atual. Carregar uma partida não pode gerar novamente um planeta já danificado nem conceder recursos pela segunda vez.

O salvamento deve ser versionado. Se uma versão futura não puder ler um save antigo, deve informar incompatibilidade sem sobrescrever o arquivo original. O MVP começa com um slot local; múltiplos slots e sincronização em nuvem ficam para depois.

## 11. Estrutura de autoridade dos documentos

Cada documento tem uma única responsabilidade normativa:

- **CONCEITO_BASE.md:** visão, pilares, público, controles, loop em alto nível e escopo de produto.
- **REGRAS_FUNDAMENTAIS_E_MVP.md:** relógio global, sequência de rodada, orçamento de ações, fronteiras do MVP e decisões transversais.
- **SISTEMA_DE_COMBATE.md:** armas, mira, dano, escudos, resolução tática e condições de vitória em combate.
- **FISICA_PLANETARIA.md:** propriedades físicas de planetas, superfícies, atmosfera e efeitos ambientais.
- **DINAMICA_ORBITAL_E_CORPOS_MENORES.md:** órbitas, luas, asteroides e corpos menores.
- **ECONOMIA_E_PROGRESSAO.md:** recursos, produção, custos, estruturas e pesquisa.
- Demais documentos: seus sistemas especializados, respeitando os limites definidos acima.

Quando houver conflito, a regra transversal deste documento prevalece para o MVP. O documento especializado continua sendo a fonte detalhada do sistema quando esse sistema entrar em implementação. Resumos em outros arquivos não devem duplicar tabelas de parâmetros.

## 12. Critérios de aceitação do MVP

O MVP só será considerado funcional quando:
1. abrir em um aparelho Android de referência em orientação horizontal;
2. iniciar uma partida com dois planetas em órbitas circulares;
3. avançar rodadas sem divergência orbital;
4. permitir que cada lado execute exatamente uma ação principal por turno;
5. mostrar uma prévia de tiro e produzir o mesmo resultado ao confirmar a mesma configuração;
6. resolver colisões de forma determinística;
7. aplicar dano a escudo e núcleo na ordem definida;
8. encerrar a partida quando um núcleo chegar a zero;
9. permitir reiniciar e continuar uma partida salva;
10. manter desempenho e estabilidade aceitáveis no aparelho de referência.

## 13. Decisões que ainda precisam de aprovação

As escolhas abaixo são propostas de trabalho e devem ser confirmadas antes de serem tratadas como definitivas:

| Tema | Proposta deste documento | Situação |
|---|---|---|
| Avanço orbital | Depois da ação de cada jogador | Aprovado pelo usuário |
| Produção de recursos | Depois que os dois jogadores agirem, no fechamento da rodada | Aprovado pelo usuário |
| Disparo | Projétil persiste e avança durante os turnos de ambos os lados | Aprovado pelo usuário |
| Ações | Disparar, reparar, construir, pesquisar ou passar; uma ação principal por turno | Aprovado pelo usuário |
| Corpos do MVP | Uma estrela e dois planetas; sem luas/asteroides | Pendente |
| Dano | Apenas escudo e núcleo; estruturas não recebem dano individual no MVP | Definido por delegação do usuário |
| Gravidade do projétil | Soma da gravidade da estrela e dos dois planetas; órbitas planetárias permanecem controladas | Definido por delegação do usuário |
| Partida inicial | Um jogador contra IA local; sem online | Aprovado pelo usuário |
| Save | Um slot local com seed e estado completo | Pendente |
| Engine e versão | Godot 4.5.1-stable | Fixado na implementação da fatia vertical |
| Aparelho Android mínimo | Definir por teste de referência antes da otimização | Pendente |

## 14. Próxima etapa após aprovação

Depois que as regras pendentes forem aprovadas ou corrigidas:
1. atualizar este documento para status **Aprovado para MVP**;
2. ajustar os documentos especializados que contradizem as decisões;
3. escolher e fixar a versão exata do Godot 4;
4. criar o projeto executável vazio, com renderer Mobile e orientação horizontal;
5. testar a exportação e execução em um aparelho Android real.

Não iniciar geração procedural, frotas, diplomacia, campanha ou economia completa antes de o MVP passar pelos critérios de aceitação.

## Nota de escopo e decisões técnicas consolidadas

Este documento foi originalmente escrito como contrato de um recorte de MVP. Isso não limita o escopo pretendido de ASTRAL FRONT: o projeto seguirá sendo planejado como um jogo espacial complexo, com seus sistemas estratégicos e táticos previstos nos documentos especializados. Qualquer menção a "fora do MVP" deve ser lida como ordem de implementação/prototipagem, não como remoção permanente de funcionalidades.

As regras de escala física, integrador, colisão, gravidade, escudos, reparo, vitória/empate e IA foram consolidadas em `ESPECIFICACOES_TECNICAS_CENTRAIS.md` e aprovadas pelo usuário. Esse documento passa a ser a autoridade para esses contratos. Este arquivo continua sendo a referência para relógio global, turnos e sequência de atualização, sem reabrir decisões técnicas já aprovadas.


## 15. Referência normativa dos contratos operacionais

A ordem completa da máquina de estados, a sequência de cada turno, o fechamento de rodada, os contratos de comandos/consultas/eventos, a idempotência, a simultaneidade e os pontos seguros de save/load foram consolidados em [CONTRATOS_OPERACIONAIS.md](CONTRATOS_OPERACIONAIS.md). Esse documento passa a ser a autoridade operacional transversal. Este arquivo continua definindo o relógio e as regras específicas do recorte inicial; se houver divergência de sequência, prevalece o contrato operacional. Valores como T_turn permanecem parâmetros de cenário a calibrar, sem depender do tempo real do aparelho.
