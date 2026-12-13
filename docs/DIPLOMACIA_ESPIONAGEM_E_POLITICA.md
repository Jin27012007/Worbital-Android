# Diplomacia, Espionagem e Política entre Facções

> Documento de design do ASTRAL FRONT. Custos, durações, probabilidades, alcance e limites numéricos são provisórios e precisam de prototipagem. Espionagem e diplomacia devem funcionar pelas mesmas regras para jogadores e IA.

## 1. Objetivo

A diplomacia deve permitir que facções cooperem, disputem influência, negociem recursos, construam alianças, evitem guerras ou reorganizem o equilíbrio de poder. Ela não pode ser apenas uma tela de diálogos com respostas predefinidas: acordos precisam alterar decisões, rotas, recursos, objetivos e riscos.

A espionagem acrescenta informação imperfeita e operações clandestinas. Ela deve criar oportunidades e suspeitas, não permitir que um jogador controle o adversário sem reação.

O sistema deve:
- permitir relações bilaterais e blocos com vários participantes;
- diferenciar tratados formais de confiança e simpatia;
- dar consequências a promessas, agressões e traições;
- permitir comércio e cooperação com interesses divergentes;
- oferecer meios de investigar, infiltrar, sabotar e contraespionar;
- garantir que ações clandestinas tenham custo, risco e contrajogo;
- integrar-se às condições de vitória, economia e IA;
- evitar que diplomacia ou espionagem substituam todos os demais sistemas.

## 2. Relações diplomáticas

Cada par de facções possui uma relação própria. A relação não é um único valor de amizade; é um conjunto de dimensões que podem divergir.

Dimensões:
- **Confiança:** expectativa de que a outra facção cumpra acordos.
- **Relação pública:** estado político conhecido, como cordialidade, rivalidade ou hostilidade.
- **Interesse estratégico:** quanto as metas das facções são compatíveis.
- **Dependência:** quanto uma facção depende de comércio, proteção ou acesso da outra.
- **Tensão:** probabilidade de incidentes e escalada.
- **Reputação externa:** como terceiros avaliam o comportamento da facção.

Essas dimensões devem ser explicáveis por acontecimentos: tratados cumpridos, comércio, ajuda, ameaças, invasões, sabotagem comprovada e disputas territoriais.

A relação pode melhorar ou piorar com o tempo, mas eventos graves não desaparecem apenas porque muitos turnos passaram. Uma reparação, concessão ou acordo de paz pode reduzir tensões de forma explícita.

## 3. Estados de relação

Estados resumem a relação para a interface, sem substituir as dimensões internas.

- **Desconhecida:** ainda não houve contato suficiente.
- **Contato inicial:** as facções sabem da existência uma da outra.
- **Neutra:** não há acordo ou hostilidade relevante.
- **Cooperação:** comércio, comunicação ou projetos comuns.
- **Parceira:** compromissos formais de cooperação.
- **Aliada:** tratado de aliança ativo.
- **Rival:** competição estratégica recorrente.
- **Tensa:** ameaças, disputas ou incidentes em escalada.
- **Hostil:** conflito aberto ou ações militares diretas.
- **Em guerra:** estado formal de guerra.
- **Cessar-fogo:** combate suspenso sob condições temporárias.

O estado não deve ser alterado automaticamente por uma única conversa. Ações e acordos relevantes determinam transições.

## 4. Contato e comunicação

Facções não podem negociar antes de conhecer a existência umas das outras, salvo regras específicas de cenário.

Formas de contato:
- detecção por sensores;
- encontro de frotas;
- descoberta de colônia ou instalação;
- mensagem diplomática após estabelecer canal;
- contato indireto por aliado ou intermediário, se permitido.

A comunicação pode depender de distância, infraestrutura ou tecnologia em certos modos. No primeiro protótipo, recomenda-se comunicação global após descoberta para evitar complexidade desnecessária. Restrições de alcance podem ser adicionadas depois.

A tela de contato apresenta identidade conhecida, estado da relação, informações públicas, acordos ativos e últimas interações. Não revela automaticamente planos secretos ou dados econômicos ocultos.

## 5. Tratados e acordos

Todo tratado deve ter participantes, condições, duração, benefícios, obrigações, forma de encerramento e consequências por violação.

### 5.1 Não agressão

Compromisso de não atacar diretamente o outro participante durante um período definido.

Pode proibir:
- ataques a planetas e instalações;
- interceptação de cargueiros;
- bloqueios;
- entrada militar em regiões específicas, se o mapa permitir.

O texto do tratado precisa especificar o que é considerado agressão. Espionagem e operações clandestinas devem ser tratadas separadamente, salvo cláusula explícita.

### 5.2 Comércio

Permite compra, venda, troca direta e fornecimento recorrente de recursos.

Cada contrato define:
- recurso e quantidade;
- preço ou taxa de troca;
- origem e destino;
- frequência;
- duração;
- capacidade de transporte;
- responsabilidade por perdas;
- condições de suspensão.

Acordos não criam recursos. A entrega depende de estoque, produção, rotas e cargueiros. Bloqueios podem interromper entregas e gerar disputas contratuais.

### 5.3 Acesso e passagem

Autoriza trânsito de naves por territórios ou pontos estratégicos de outro participante.

Pode ser:
- passagem civil;
- passagem militar;
- acesso logístico;
- acesso temporário para missão;
- acesso compartilhado a instalações específicas.

O acordo não concede controle territorial. O anfitrião pode definir limites de frota, duração e regiões autorizadas.

### 5.4 Defesa mútua

Define quando os participantes devem apoiar um ao outro diante de agressão.

O tratado precisa esclarecer:
- o que ativa a obrigação;
- se apoio militar é obrigatório ou opcional;
- se a assistência pode ser logística, econômica ou militar;
- quais situações não são cobertas;
- duração e forma de saída.

Uma aliança não deve arrastar automaticamente todos os membros para toda guerra iniciada por qualquer aliado.

### 5.5 Aliança

A aliança pode incluir não agressão, defesa, informação, acesso e objetivos comuns. Cada cláusula é explícita; a palavra “aliança” não concede poderes ilimitados.

Alianças podem ser bilaterais ou integrar coalizões maiores. Os membros mantêm suas próprias economias, forças e interesses, salvo regras de equipe.

### 5.6 Cessar-fogo e paz

Cessar-fogo interrompe hostilidades por prazo ou condição. Tratado de paz pode incluir:
- reconhecimento de fronteiras;
- retirada de forças;
- transferência de território;
- reparações em recursos;
- libertação ou troca de prisioneiros, se existir esse sistema;
- desmilitarização de região;
- fim de bloqueios;
- garantias de não agressão.

Termos precisam ser executáveis pelo jogo. Não aceitar obrigações impossíveis de cumprir.

### 5.7 Pesquisa e projetos conjuntos

Facções podem compartilhar dados ou financiar projetos. O acordo especifica:
- contribuição de cada parte;
- acesso ao resultado;
- momento em que a tecnologia é compartilhada;
- consequências se uma parte abandonar o projeto.

Não permitir que uma facção receba tecnologia completa sem contribuir, salvo se o contrato ou cenário definir isso.

## 6. Negociação e propostas

Propostas podem ser aceitas, recusadas ou contrapropostas. Cada proposta mostra custos e obrigações para ambos os lados.

A IA avalia:
- valor material;
- interesse estratégico;
- confiança;
- urgência;
- risco de dependência;
- relação com terceiros;
- compromissos já existentes;
- capacidade real de cumprir.

A IA não deve aceitar sempre a proposta mais vantajosa em termos numéricos. Uma oferta pode ser rejeitada por criar risco estratégico ou violar um compromisso importante.

O jogador pode negociar condições, mas não deve precisar manipular uma barra abstrata de aprovação. A resposta deve apresentar uma razão resumida, como preço insuficiente, risco de fronteira ou conflito com aliança existente.

## 7. Coalizões e política multilateral

Coalizões reúnem três ou mais facções em torno de objetivos comuns. Não precisam ser alianças permanentes.

Tipos possíveis:
- defesa coletiva;
- guerra contra ameaça comum;
- controle de região;
- embargo econômico;
- pesquisa conjunta;
- evacuação ou sobrevivência;
- organização política para uma condição de vitória.

Cada coalizão define:
- membros;
- objetivo;
- regras de entrada e saída;
- contribuição esperada;
- liderança ou coordenação;
- distribuição de recompensas;
- condições de dissolução.

A liderança pode coordenar propostas e objetivos, mas não deve controlar diretamente as unidades ou recursos dos membros, salvo em modos de equipe.

Membros podem discordar, recusar operações ou sair. A saída pode afetar confiança e reputação conforme os compromissos assumidos.

## 8. Influência e reputação

Influência representa capacidade política de convencer terceiros. Não deve ser uma moeda que compra qualquer decisão.

Fontes possíveis:
- cumprir acordos;
- prestar ajuda;
- liderar coalizões eficazes;
- manter comércio estável;
- proteger rotas compartilhadas;
- cumprir compromissos militares;
- resolver disputas por negociação.

Perdas:
- quebrar tratados;
- atacar sem justificativa reconhecida;
- abandonar aliados em condições cobertas por acordo;
- praticar sabotagem comprovada;
- descumprir contratos;
- ocupar territórios prometidos a terceiros.

A reputação deve ser contextual. Uma facção militarista pode ser temida e pouco confiável, mas ainda respeitada como parceira útil por outras facções. Evitar um único medidor universal que determine todas as respostas diplomáticas.

## 9. Espionagem

Espionagem é um conjunto de operações clandestinas com alvo, custo, duração, risco e resultado incerto.

Ações possíveis:
- reconhecimento: descobrir estruturas, forças ou atividade econômica aproximada;
- interceptação: obter informações de comunicações ou rotas;
- infiltração: estabelecer um agente ou rede de observação;
- contraespionagem: detectar e interromper agentes inimigos;
- desinformação: criar relatórios falsos ou confundir estimativas;
- sabotagem: danificar temporariamente uma instalação ou atrasar uma fila;
- roubo de pesquisa: tentar obter progresso ou dados tecnológicos;
- apoio clandestino: auxiliar uma facção ou movimento, se o cenário tiver política interna.

Cada operação deve definir:
- requisito tecnológico ou estrutural;
- custo em recursos ou capacidade de agente;
- duração;
- probabilidade estimada de sucesso;
- risco de detecção;
- efeito possível;
- evidências deixadas;
- possibilidade de descoberta posterior.

A probabilidade não deve ser mostrada como certeza. O jogador recebe uma estimativa baseada em sensores, agentes e conhecimento disponíveis.

## 10. Limites da sabotagem

Sabotagem não pode substituir guerra nem impedir o adversário de jogar.

Regras recomendadas:
- efeitos temporários e localizados;
- alvos válidos e requisitos explícitos;
- limite de operações simultâneas por agente ou rede;
- estruturas críticas exigem operação complexa;
- danos podem ser reparados;
- ações falhas ainda podem gerar pistas;
- instalações protegidas podem reduzir o efeito;
- não destruir instantaneamente um planeta ou eliminar uma facção por uma única operação.

A sabotagem deve criar uma janela de oportunidade, não garantir vitória.

## 11. Detecção, atribuição e consequências

Uma operação detectada não significa necessariamente que sua autoria foi provada.

Estados de evidência:
- sem pista;
- atividade suspeita;
- indícios;
- atribuição provável;
- autoria confirmada.

A vítima pode responder de formas diferentes:
- investigar;
- reforçar contraespionagem;
- expulsar agentes suspeitos;
- exigir explicações;
- impor sanções;
- suspender tratados;
- retaliar;
- declarar guerra, se houver justificativa e capacidade.

Uma acusação pública sem provas pode prejudicar a reputação de quem acusa. Uma acusação correta pode reunir apoio diplomático.

O jogo deve registrar a diferença entre quem realizou a operação e quem foi identificado como responsável. Informações secretas não devem aparecer na interface pública antes da descoberta.

## 12. Contraespionagem e segurança

Instalações e políticas de segurança podem:
- detectar operações;
- reduzir chance de sucesso;
- identificar padrões;
- proteger pesquisas;
- inspecionar cargueiros e rotas;
- limitar acesso a áreas sensíveis.

A segurança consome recursos e capacidade que poderiam ser usados em outras áreas. Uma facção não pode proteger tudo com eficiência máxima sem investimento.

A contraespionagem também pode ser enganada. A IA não deve detectar automaticamente toda operação do jogador.

## 13. Política interna e instabilidade

A política interna é uma expansão futura, não requisito do primeiro protótipo diplomático.

Possíveis sistemas:
- grupos políticos e interesses;
- apoio à guerra;
- estabilidade de colônias;
- autonomia regional;
- disputas de sucessão ou liderança;
- movimentos separatistas;
- pressão por recursos e proteção.

Esses sistemas devem surgir apenas quando houver mecânicas de população, administração e facções internas suficientemente definidas. Não simular revoltas aleatórias sem causas legíveis.

## 14. Guerra como consequência diplomática

Guerra deve ser uma decisão política com objetivo, custo e consequências.

Antes de iniciar uma guerra, o jogo pode registrar:
- declaração e justificativa;
- objetivo declarado;
- participantes;
- tratados afetados;
- possíveis aliados e intervenções;
- consequências comerciais;
- regiões em disputa.

Objetivos de guerra possíveis:
- conquistar território;
- neutralizar ameaça;
- romper bloqueio;
- proteger aliado;
- obter reparações;
- impedir projeto estratégico;
- forçar cessar-fogo.

A guerra não termina automaticamente quando uma frota vence uma batalha. As condições de paz e os objetivos políticos continuam relevantes.

## 15. Integração com condições de vitória

Diplomacia pode contribuir para:
- vitória diplomática por coalizão ou apoio;
- vitória econômica por comércio e controle de rotas;
- vitória territorial por acesso, ocupação e acordos;
- vitória tecnológica por pesquisa conjunta;
- sobrevivência por evacuação e cooperação.

Uma aliança não deve conceder vitória compartilhada automaticamente. O modo precisa declarar se a vitória é individual, de equipe ou de coalizão e quais critérios são necessários.

Espionagem pode atrasar ou revelar uma rota de vitória, mas não deve conceder vitória automática por si só.

## 16. Comportamento da IA

A IA usa doutrina, personalidade, interesses, memória e informações conhecidas.

Ela deve:
- procurar acordos quando houver benefício mútuo;
- reconhecer propostas inviáveis;
- avaliar dependência excessiva;
- cumprir tratados que ainda atendam a seus interesses;
- considerar o custo de quebrar um acordo;
- formar coalizões contra ameaças relevantes;
- evitar entrar em guerras sem objetivo claro;
- oferecer paz quando seus objetivos forem alcançados ou a guerra se tornar insustentável;
- investigar operações suspeitas com base em evidências;
- usar espionagem de forma limitada e coerente com sua doutrina;
- aceitar que uma operação clandestina pode falhar ou ser descoberta.

A IA não pode saber quem realizou uma operação apenas porque o sistema conhece o autor. Ela deve obter pistas por seus próprios sensores, agentes ou investigação.

### 16.1 Estilos diplomáticos

Exemplos de comportamento emergente:
- conciliador: prefere acordos e concessões limitadas;
- comerciante: usa contratos e dependência econômica;
- hegemonista: forma blocos sob sua liderança;
- isolacionista: evita compromissos e protege fronteiras;
- oportunista: muda de posição quando o equilíbrio de poder muda;
- confiável: preserva tratados e reputação;
- conspirador: investe em espionagem, mas assume risco de descoberta;
- pragmático: coopera com rivais quando os interesses coincidem.

Esses estilos são tendências, não regras absolutas.

## 17. Interface diplomática

A tela diplomática deve exibir:
- facções conhecidas;
- estado da relação;
- confiança e tensão em termos interpretáveis;
- tratados ativos e cláusulas;
- comércio e entregas;
- coalizões e membros;
- propostas pendentes;
- histórico de incidentes;
- reputação conhecida;
- alertas de violação;
- informações confirmadas e suspeitas.

A tela de espionagem deve exibir:
- agentes ou capacidade disponível;
- operações em andamento;
- custos e duração;
- alvo e requisito;
- estimativa de risco;
- resultados e evidências;
- medidas de contraespionagem.

Evitar expor valores secretos exatos da IA. A interface do jogador apresenta estimativas e motivos, não o estado interno completo de outra facção.

## 18. Segurança contra exploração e comportamento abusivo

- Propostas repetidas sem alteração relevante não devem gerar ganhos acumulativos de relação.
- Acordos não podem ser cancelados retroativamente para evitar obrigações já executadas.
- Entregas comerciais devem ser registradas e não duplicadas por falhas de turno.
- Ações clandestinas precisam de limites de frequência e custo.
- A IA não deve acusar sem evidência suficiente.
- Tratados devem especificar o que é proibido e o que é permitido.
- A saída de coalizões precisa respeitar prazos ou custos previamente acordados.
- Em multiplayer, todas as ações diplomáticas e clandestinas devem ser validadas pelo estado autoritativo da partida.
- Eventos simultâneos precisam de resolução determinística para evitar resultados diferentes entre clientes.

## 19. Implementação por fases

### P0 — Relações básicas
- contato entre facções;
- estados de relação;
- histórico de eventos;
- propostas simples;
- não agressão;
- declaração de guerra;
- cessar-fogo.

### P1 — Comércio e acordos
- compra, venda e troca;
- contratos recorrentes;
- transferência logística;
- acesso e passagem;
- violações e reparações.

### P2 — Alianças e coalizões
- defesa mútua;
- objetivos compartilhados;
- membros e liderança;
- entrada, saída e dissolução;
- regras de vitória em equipe.

### P3 — Espionagem inicial
- reconhecimento;
- infiltração;
- detecção;
- contraespionagem;
- sabotagem temporária;
- evidências e atribuição.

### P4 — Política avançada
- pesquisa conjunta;
- sanções e embargos;
- influência;
- acordos multilaterais;
- operações clandestinas avançadas.

### P5 — Política interna
- grupos internos;
- estabilidade;
- autonomia;
- movimentos políticos;
- crises internas, se o jogo já tiver sistemas que as sustentem.

## 20. Critérios de aceitação

1. Cada relação é bilateral e possui histórico verificável.
2. Tratados mostram suas cláusulas e condições de encerramento.
3. Comércio depende de recursos e transporte reais.
4. A quebra de um acordo produz consequências proporcionais e legíveis.
5. Alianças não obrigam automaticamente participação em toda guerra.
6. Coalizões possuem objetivos, regras de entrada e saída.
7. Espionagem exige custo, tempo, requisitos e risco.
8. Operações clandestinas podem falhar, ser detectadas ou ser atribuídas incorretamente.
9. Contraespionagem reduz riscos sem garantir proteção perfeita.
10. Sabotagem não elimina um participante nem impede permanentemente suas ações.
11. A IA não possui conhecimento secreto sem fonte de informação.
12. A diplomacia pode contribuir para vitória apenas conforme as regras do modo.
13. O sistema não permite duplicação de entregas ou exploração de propostas repetidas.
14. A interface diferencia fatos, suspeitas e estimativas.

## 21. Decisões pendentes

A prototipagem deve determinar:
- alcance de comunicação;
- quantidade de tratados simultâneos;
- duração mínima e máxima de contratos;
- como definir preços e taxas de troca;
- escala de confiança e tensão;
- custos e limites de agentes;
- chances e efeitos de operações clandestinas;
- duração de sabotagem e tempo de reparo;
- regras de saída de coalizões;
- disponibilidade de vitória diplomática em cada modo;
- grau de política interna adequado à escala do jogo.

## 22. Relação com os demais documentos

- [Conceito Base](CONCEITO_BASE.md)
- [Economia e Progressão](ECONOMIA_E_PROGRESSAO.md)
- [Condições de Vitória e Modos de Jogo](CONDICOES_DE_VITORIA_E_MODOS.md)
- [IA e Facções](IA_E_FACOES.md)
- [Sistema de Combate](SISTEMA_DE_COMBATE.md)
- [Naves, Frotas e Guerra Orbital](NAVES_FROTAS_E_GUERRA_ORBITAL.md)

Este documento define relações políticas, tratados e operações clandestinas. Economia e Progressão determina como os recursos são produzidos e transportados; Condições de Vitória define como alianças e objetivos políticos podem encerrar uma partida; IA e Facções define como cada adversário toma decisões diplomáticas.


## Documento complementar: eventos dinâmicos

Crises de fronteira, quebra de tratados, escândalos de espionagem, coalizões e conferências de paz como eventos de partida estão especificados em [EVENTOS_DINAMICOS.md](EVENTOS_DINAMICOS.md). As regras de relações, acordos e operações permanecem neste documento.


## Documento complementar: campanha e escolhas

As escolhas narrativas, as consequências de tratados, as reações de facções e a persistência das relações entre missões estão integradas em [CAMPANHA_MISSOES_E_NARRATIVA.md](CAMPANHA_MISSOES_E_NARRATIVA.md). Este documento continua definindo as regras diplomáticas e de espionagem.


## Documento complementar: geração procedural e simulação

A criação de relações iniciais, rivalidades, alianças, tensões e fatos históricos que fundamentam a diplomacia está integrada em [GERACAO_PROCEDURAL_E_SIMULACAO.md](GERACAO_PROCEDURAL_E_SIMULACAO.md). Este documento continua definindo as regras diplomáticas e de espionagem durante a partida.
