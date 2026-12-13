# Condições de Vitória e Modos de Jogo

> Documento de design do ASTRAL FRONT. Pontuações, durações, limites e quantidades são parâmetros provisórios. Devem ser validados em testes de partidas e ajustados por modo.

## 1. Objetivo de design

As condições de vitória definem o propósito de uma partida e dão significado às decisões econômicas, militares, tecnológicas, diplomáticas e logísticas.

O jogo não deve exigir que toda partida termine com a destruição total do adversário. Diferentes jogadores e facções precisam conseguir alcançar a vitória por caminhos distintos, desde que tenham investido nos sistemas necessários e cumprido objetivos verificáveis.

O sistema deve:
- oferecer diferentes condições de vitória;
- permitir que cada modo selecione quais condições estão habilitadas;
- comunicar claramente o que cada lado precisa fazer;
- impedir vitórias automáticas por uma única vantagem isolada;
- permitir reação e contrajogo;
- evitar impasses sem fim;
- funcionar com jogadores humanos, IA e partidas mistas;
- permitir cenários personalizados sem regras contraditórias.

## 2. Regras gerais

### 2.1 Condição principal e objetivos secundários

Cada partida possui uma condição principal de vitória, escolhida pelo modo ou pelo criador da partida. Objetivos secundários podem oferecer pontos, recursos, vantagens temporárias ou progresso adicional, mas não devem encerrar a partida se isso não estiver explicitamente definido.

Uma partida pode habilitar mais de uma rota de vitória, desde que todas sejam exibidas no início. O jogador deve saber se pode vencer por conquista, destruição, pontuação ou outro caminho.

### 2.2 Verificação de vitória

A verificação ocorre em momentos determinísticos:
- após resolução de combate;
- após atualização de controle de objetivos;
- após atualização econômica ou tecnológica;
- ao fim de um turno ou rodada;
- após evento de missão que altere uma condição decisiva.

A ordem de verificação deve ser igual para todos os participantes. Se dois lados alcançarem uma condição na mesma atualização, aplicar as regras de empate do modo; não decidir pela ordem interna de processamento.

### 2.3 Progresso contestável

Condições de controle, pontuação ou preparação devem exigir manutenção por um período ou conclusão de etapas. Tomar um objetivo por um instante não deve garantir a vitória se o modo exige ocupação sustentada.

Sempre que possível, o adversário deve conseguir:
- contestar o objetivo;
- interromper a progressão;
- recuperar uma posição;
- destruir ou capturar a instalação necessária;
- forçar o oponente a dividir suas forças.

### 2.4 Derrota e eliminação

A eliminação ocorre quando um participante perde todas as condições que o permitem continuar competindo, conforme o modo. A perda de um planeta ou frota não significa automaticamente eliminação se ainda houver colônias, naves, bases, capacidade de reconstrução ou aliados válidos.

A interface deve diferenciar:
- derrota: não pode mais alcançar uma condição de vitória;
- rendição: o participante encerra voluntariamente sua participação;
- eliminação: perdeu todas as condições de continuidade;
- retirada: abandona um objetivo ou sistema, mas continua na partida;
- capitulação: aceita termos definidos por outro participante ou pelo cenário.

## 3. Rotas de vitória

### 3.1 Vitória militar — aniquilação ou neutralização

Vencer ao destruir ou neutralizar a capacidade militar essencial do adversário.

Possíveis requisitos:
- destruir o núcleo ou planeta principal, quando o cenário o define como objetivo vulnerável;
- capturar a instalação de comando;
- eliminar as forças necessárias para defender os objetivos;
- neutralizar uma estrutura crítica por um período definido;
- impedir a capacidade de reconstrução militar do oponente.

A aniquilação total não deve ser a única forma de vitória militar. Em modos de sistemas, destruir toda a frota inimiga pode ser desnecessário se o adversário ainda controla planetas e consegue reconstruir.

**Contrajogo:** dispersão, reservas, fortificações, evacuação, reparo, retirada e reforços.

### 3.2 Vitória por conquista territorial

Vencer ao controlar locais estratégicos por tempo suficiente.

Objetivos possíveis:
- planetas;
- luas;
- estações;
- planetoides;
- portais ou pontos de passagem;
- instalações de comando;
- rotas ou regiões orbitais.

O controle deve considerar presença efetiva, defesa, capacidade de abastecimento e estado da instalação. Uma nave passando perto não equivale a ocupar um planeta.

**Regras de controle:**
- capturar exige unidade ou estrutura capaz de realizar a ação;
- o objetivo pode ter resistência, guarnição ou tempo de ocupação;
- controle pode ser contestado;
- uma posição sem suprimento pode perder eficiência ou ficar vulnerável;
- o progresso de captura é exibido aos participantes.

### 3.3 Vitória econômica

Vencer ao estabelecer superioridade econômica sustentável, não apenas acumular um estoque alto uma única vez.

Critérios possíveis:
- manter produção líquida acima de um limiar;
- controlar fontes estratégicas de Metal ou Cristal;
- sustentar uma rede de colônias e rotas;
- atingir capacidade industrial definida;
- manter reservas e produção por vários ciclos consecutivos.

A condição deve combinar produção, estabilidade e manutenção. Estoque acumulado pode ser roubado, bloqueado ou gasto; portanto, não deve ser suficiente isoladamente.

**Contrajogo:** bloqueio, sabotagem, conquista de minas, interrupção de rotas, pressão militar e acordos comerciais rivais.

### 3.4 Vitória tecnológica

Vencer ao concluir um projeto tecnológico decisivo definido pelo modo.

Exemplos:
- desenvolver uma tecnologia experimental;
- concluir um projeto de propulsão ou comunicação;
- construir e ativar uma instalação científica;
- completar etapas de pesquisa e teste;
- demonstrar domínio de um conjunto de tecnologias de ramos diferentes.

A vitória tecnológica não deve significar simplesmente pesquisar todas as tecnologias. O projeto final exige recursos, instalações, tempo e proteção, criando uma oportunidade de interrupção.

**Contrajogo:** espionagem, ataques a laboratórios, bloqueio de Cristal, sabotagem, corrida tecnológica e objetivos alternativos.

### 3.5 Vitória diplomática

Vencer ao estabelecer uma posição política que satisfaça os requisitos do cenário.

Possíveis condições:
- liderar uma coalizão com apoio suficiente;
- obter reconhecimento de independência ou liderança;
- formar uma aliança que controle objetivos estratégicos;
- garantir acordos de paz e segurança por um período;
- conquistar apoio de facções neutras;
- alcançar uma votação ou decisão política, se o modo incluir esse sistema.

A vitória diplomática não pode ser concedida por spam de propostas. Apoio deve refletir interesses, confiança, histórico, poder relativo e compromissos verificáveis.

**Contrajogo:** contrapropostas, coalizões rivais, retirada de apoio, exposição de tratados quebrados e disputa por influência.

### 3.6 Vitória por sobrevivência ou evacuação

Vencer ao preservar pessoas, unidades, dados ou instalações antes de uma ameaça cósmica ou militar inevitável.

O modo pode exigir:
- evacuar uma quantidade mínima de população ou unidades;
- transportar dados ou artefatos;
- manter uma frota de evacuação operacional;
- ativar pontos de extração;
- sobreviver até o fim do evento;
- proteger um conjunto de instalações.

Pode ser cooperativo, competitivo ou assimétrico. Em uma partida competitiva, a vitória pode pertencer a quem evacuar mais objetivos válidos, ou a quem impedir a evacuação rival.

### 3.7 Vitória por pontuação e objetivos

Vencer ao obter a maior pontuação ao fim de um limite de turnos ou tempo.

A pontuação pode considerar:
- objetivos controlados;
- missões concluídas;
- exploração e descoberta;
- rotas mantidas;
- instalações estratégicas;
- desempenho militar;
- proteção de ativos;
- entregas e contratos.

Evitar premiar apenas destruição. Cada categoria deve ter peso explícito e contrajogo. Pontos não devem ser concedidos repetidamente por uma ação sem limite.

### 3.8 Vitória por missão

O cenário define um objetivo específico, como:
- proteger uma lua;
- destruir uma instalação;
- escoltar um cargueiro;
- impedir a ativação de um dispositivo;
- recuperar um artefato;
- manter uma rota aberta;
- derrotar uma força invasora;
- concluir uma sequência de operações.

Missões podem ser assimétricas. Cada lado recebe objetivos, recursos e condições de vitória próprios, mas o cenário deve oferecer uma chance real de sucesso e falha para ambos.

## 4. Modos de jogo

Os modos abaixo são propostas de design. Devem ser implementados gradualmente; não são requisitos do primeiro protótipo.

### 4.1 Duelo planetário

**Formato:** 1 contra 1, cada lado com um planeta principal.

**Objetivo central:** destruir ou neutralizar o núcleo planetário inimigo.

Regras:
- artilharia e trajetória são o foco;
- economia simples sustenta energia, metal, armas e defesa;
- cada lado pode construir melhorias limitadas;
- a vitória ocorre quando o núcleo adversário é destruído ou quando uma condição especial do cenário é cumprida.

Variantes:
- duelo clássico: núcleo como condição única;
- duelo por pontos: vence quem tiver maior pontuação no limite de turnos;
- duelo de sobrevivência: resistir a uma ameaça ambiental;
- duelo de objetivos: controlar estruturas orbitais para obter vantagem.

O duelo clássico é o primeiro modo recomendado para validar o núcleo de combate.

### 4.2 Conquista orbital

**Formato:** dois ou mais participantes disputam posições ao redor de um planeta ou sistema pequeno.

**Objetivo central:** controlar uma quantidade ou conjunto de objetivos orbitais por turnos consecutivos.

Objetivos:
- luas;
- estações;
- satélites;
- pontos de passagem;
- plataformas de mineração;
- instalações de comunicação.

A destruição do planeta não é necessária. Frotas, reconhecimento, mobilidade, defesa e logística tornam-se centrais.

### 4.3 Guerra de sistemas

**Formato:** dois ou mais participantes controlam vários planetas e frotas.

**Objetivo central:** cumprir uma condição configurada: conquista, pontuação, neutralização militar, domínio econômico ou combinação de objetivos.

Regras:
- cada planeta tem economia e especialização próprias;
- rotas e cargueiros sustentam colônias;
- frotas podem dividir-se em forças de ataque, defesa e logística;
- a perda de um planeta não elimina automaticamente o participante;
- a vitória exige atingir objetivos de escala sistêmica.

Variantes:
- conquista total;
- controle de capitais;
- domínio de rotas;
- superioridade econômica;
- pontuação por objetivos.

### 4.4 Sobrevivência cósmica

**Formato:** cooperativo, competitivo ou assimétrico.

**Objetivo central:** sobreviver ou evacuar antes de uma ameaça ambiental.

Ameaças possíveis:
- instabilidade estelar;
- supernova;
- expansão de uma estrela;
- chuva de asteroides;
- colisões;
- tempestades energéticas;
- colapso orbital;
- ameaça militar externa.

O cenário define quais ameaças são previsíveis e quais informações estão disponíveis. O jogador deve poder preparar-se; a dificuldade vem da pressão de tempo e recursos, não de eventos sem aviso.

Variantes:
- cooperativa: todos precisam cumprir metas coletivas;
- corrida de evacuação: vence quem evacuar mais ativos;
- sabotagem: um lado tenta atrasar o outro;
- resistência: sobreviver até a ameaça terminar.

### 4.5 Campanha

**Formato:** sequência de missões com consequências persistentes.

A campanha pode combinar:
- vitórias militares;
- objetivos de conquista;
- pesquisa;
- diplomacia;
- sobrevivência;
- escolhas narrativas.

Cada missão define seus objetivos principais e secundários. O resultado altera relações, recursos disponíveis, território, tecnologias e condições de missões posteriores.

Uma derrota não precisa encerrar a campanha. Pode gerar retirada, perda territorial, novos objetivos ou uma missão de recuperação, conforme a narrativa.

### 4.6 Partida livre

**Formato:** sandbox com regras configuráveis.

O jogador escolhe:
- número de facções;
- tamanho do mapa;
- recursos iniciais;
- velocidade econômica;
- condições de vitória habilitadas;
- limite de turnos;
- diplomacia e alianças;
- eventos cósmicos;
- nível da IA;
- regras de eliminação e rendição.

As regras escolhidas devem ser exibidas antes do início e permanecer registradas no resumo da partida.

## 5. Objetivos secundários

Objetivos secundários oferecem vantagens sem substituir a condição principal.

Exemplos:
- explorar um sistema desconhecido;
- manter uma rota comercial;
- capturar um asteroide rico em Metal;
- proteger uma estação;
- destruir um radar inimigo;
- escoltar um cargueiro;
- concluir uma pesquisa intermediária;
- recuperar destroços;
- estabelecer contato com uma facção neutra.

Recompensas possíveis:
- recursos;
- Dados científicos;
- visão ou informação;
- posição orbital;
- influência diplomática;
- pontuação;
- acesso temporário a uma rota.

Objetivos secundários devem ter custo de oportunidade. Não oferecer recompensas tão grandes que ignorá-los seja sempre um erro.

## 6. Pontuação e avaliação

Quando um modo usar pontuação, os critérios precisam ser públicos.

Categorias possíveis:
- controle territorial;
- objetivos cumpridos;
- economia sustentável;
- exploração;
- desempenho militar;
- logística e proteção;
- pesquisa;
- diplomacia.

A pontuação econômica deve avaliar produção líquida e sustentabilidade, não apenas estoque. A pontuação militar deve considerar objetivos e eficiência, não somente número de unidades destruídas.

A tela de resultados apresenta:
- pontuação total;
- pontuação por categoria;
- objetivos concluídos;
- perdas e ativos preservados;
- turnos ou tempo de partida;
- motivo exato da vitória ou derrota.

## 7. Limites de partida e desempates

Cada modo deve ter limite de turnos ou duração opcional. O limite deve ser configurável em partida livre e definido pelo cenário nos modos competitivos.

Quando o limite termina:
1. verificar se alguém já cumpriu uma condição principal;
2. aplicar pontuação do modo, se houver;
3. comparar objetivos prioritários;
4. comparar controle de objetivos estratégicos;
5. comparar integridade e ativos essenciais, apenas se o modo definir esse critério;
6. declarar empate se os critérios restantes forem iguais.

Não usar saldo de recursos como desempate universal. Isso favoreceria estilos econômicos mesmo em modos cujo objetivo é militar ou territorial.

### 7.1 Impasse

Para reduzir partidas sem progresso:
- objetivos podem mudar de valor ou localização por cenário;
- rotas e recursos podem tornar-se disputados;
- limites de turno encerram partidas competitivas;
- objetivos podem exigir manutenção, criando pressão para agir;
- sistemas de pontuação podem recompensar avanço real, não permanência passiva.

Não forçar eventos aleatórios destrutivos apenas para encerrar uma partida. A pressão de fim de jogo deve estar prevista nas regras.

## 8. Rendição, retirada e alianças

### 8.1 Rendição

Um participante pode oferecer rendição quando as regras permitirem. Os termos podem incluir:
- cessar-fogo;
- transferência de um objetivo;
- desmobilização;
- reparações;
- retirada de território;
- capitulação total.

Em modos simples, a rendição encerra a participação e registra derrota. Em campanha, pode gerar consequências narrativas.

### 8.2 Retirada

Retirada é uma decisão tática ou operacional. Não equivale a derrota automática. Uma frota pode abandonar um sistema para preservar unidades e continuar lutando em outro local.

### 8.3 Vitória em equipe

Em modos por equipes, a vitória pertence à equipe conforme a condição principal. Um aliado eliminado pode continuar contribuindo por meio de informações, recursos ou unidades, se as regras permitirem. A eliminação de um membro não deve encerrar automaticamente a equipe.

### 8.4 Diplomacia e vitória compartilhada

Em modos com diplomacia, é possível definir vitória compartilhada para alianças ou coalizões. O lobby deve indicar se:
- aliados vencem juntos;
- apenas o líder da coalizão vence;
- a aliança é temporária;
- cada facção continua buscando vitória individual.

A regra não pode mudar retroativamente depois que a partida começou.

## 9. Como a IA escolhe uma condição de vitória

A IA deve selecionar objetivos de acordo com:
- doutrina e personalidade;
- condições do mapa;
- recursos disponíveis;
- forças próprias e rivais;
- relações diplomáticas;
- progresso dos adversários;
- tempo restante;
- custo e risco de cada caminho.

Ela não deve perseguir todas as condições ao mesmo tempo. Deve escolher um objetivo principal, manter alternativas viáveis e reavaliar quando a situação mudar.

Exemplos:
- uma facção industrial pode buscar domínio econômico, mas converter sua produção em frota se ameaçada;
- uma facção científica pode perseguir projeto tecnológico e negociar tempo para concluí-lo;
- uma facção militarista pode buscar neutralização de forças ou conquista de capital;
- uma facção diplomática pode formar coalizão para vencer por controle compartilhado;
- uma facção fortificada pode resistir até cumprir objetivo de sobrevivência ou pontuação.

A IA deve conhecer as regras públicas de vitória, mas não as informações ocultas dos adversários. Deve entender o progresso observável dos rivais e reagir a ele.

## 10. Interface de objetivos

Antes da partida, apresentar:
- condição principal;
- condições alternativas habilitadas;
- objetivos secundários;
- limite de turnos ou tempo;
- regras de desempate;
- regras de rendição e equipe;
- modificadores do cenário.

Durante a partida, apresentar:
- progresso do objetivo;
- requisitos ainda pendentes;
- objetivos contestados;
- ameaças à vitória;
- estimativa de tempo ou turnos, quando possível;
- ações que podem interromper o progresso.

A interface deve diferenciar claramente:
- condição de vitória;
- objetivo secundário;
- bônus;
- informação de cenário;
- condição de derrota.

Não esconder uma condição de vitória habilitada. Em campanhas, objetivos secretos podem existir, mas as regras de descoberta e conclusão devem ser justas e coerentes com a narrativa.

## 11. Balanceamento e contrajogo

Toda condição de vitória precisa responder a quatro perguntas:
1. O que o jogador precisa fazer?
2. Quanto tempo e recursos isso exige?
3. Como o adversário percebe a ameaça?
4. Como o adversário pode reagir?

Uma rota não é saudável se for impossível de interromper depois de iniciada, ou se exigir que o oponente adivinhe uma condição secreta sem pistas.

A vitória econômica deve ser contestável por bloqueio e conquista. A tecnológica deve expor instalações e rotas. A diplomática deve depender de apoio real. A territorial deve exigir presença e suprimento. A militar deve oferecer oportunidades de retirada e defesa.

## 12. Implementação por fases

### P0 — Duelo planetário
- condição única de vitória por núcleo;
- derrota e tela de resultados;
- verificação determinística após resolução;
- suporte offline contra IA.

### P1 — Pontuação e objetivos simples
- limite de turnos;
- objetivos secundários;
- pontuação pública;
- desempate;
- variantes de duelo.

### P2 — Conquista orbital
- captura e contestação;
- controle por turnos;
- objetivos orbitais;
- vitória por domínio de posições.

### P3 — Guerra de sistemas
- múltiplos planetas;
- objetivos de conquista;
- domínio econômico;
- neutralização militar;
- pontuação de sistema.

### P4 — Diplomacia e sobrevivência
- vitória compartilhada;
- coalizões;
- objetivos diplomáticos;
- ameaças ambientais e evacuação.

### P5 — Campanha e cenários personalizados
- objetivos encadeados;
- consequências persistentes;
- missões assimétricas;
- regras configuráveis e editor de cenários, se viável.

## 13. Critérios de aceitação

1. O jogador sabe como vencer antes de a partida começar.
2. O modo verifica a condição de vitória no momento correto.
3. Não há dependência da ordem de processamento para decidir vencedores.
4. Objetivos de controle podem ser contestados.
5. O progresso de vitória é visível e atualizado.
6. Modos com pontuação exibem critérios e desempates.
7. A derrota de um planeta não elimina uma facção quando ainda há meios válidos de continuar.
8. A IA persegue objetivos compatíveis com suas capacidades e com o modo.
9. Todas as rotas de vitória habilitadas possuem contrajogo.
10. Partidas competitivas têm um mecanismo claro para terminar.
11. A tela de resultados explica o motivo da vitória ou derrota.
12. Regras de equipe, alianças e vitória compartilhada são definidas antes do início.

## 14. Decisões pendentes

A prototipagem deve determinar:
- valores exatos de controle e pontuação;
- duração ideal de cada modo;
- quantidade de objetivos por mapa;
- condições de vitória permitidas em cada cenário;
- se a diplomacia pode encerrar uma partida competitiva;
- como funcionam rendição e capitulação em partidas por equipe;
- quais condições são válidas para multiplayer;
- como evitar que objetivos secundários dominem a condição principal;
- como o jogo trata desconexão ou abandono, quando multiplayer existir.

## 15. Relação com os demais documentos

- [Conceito Base](CONCEITO_BASE.md)
- [Economia e Progressão](ECONOMIA_E_PROGRESSAO.md)
- [Sistema de Combate](SISTEMA_DE_COMBATE.md)
- [Naves, Frotas e Guerra Orbital](NAVES_FROTAS_E_GUERRA_ORBITAL.md)
- [IA e Facções](IA_E_FACOES.md)
- [Física Planetária](FISICA_PLANETARIA.md)
- [Dinâmica Orbital e Corpos Menores](DINAMICA_ORBITAL_E_CORPOS_MENORES.md)

Este documento define os objetivos e os critérios de encerramento. O Sistema de Combate descreve as ações táticas e a resolução de confrontos; Economia e Progressão descreve os recursos e o desenvolvimento; IA e Facções descreve como os adversários escolhem perseguir esses objetivos.


## Documento complementar: diplomacia e política

As regras de alianças, coalizões, influência, tratados, sanções e operações clandestinas estão detalhadas em [DIPLOMACIA_ESPIONAGEM_E_POLITICA.md](DIPLOMACIA_ESPIONAGEM_E_POLITICA.md). Este documento define quando a diplomacia pode contribuir para uma condição de vitória.


## Documento complementar: eventos dinâmicos

A estrutura de crises, ameaças progressivas, eventos de sobrevivência, evacuação e impactos sobre objetivos está detalhada em [EVENTOS_DINAMICOS.md](EVENTOS_DINAMICOS.md). As condições de vitória continuam sendo definidas por este documento.


## Documento complementar: campanha e missões

A campanha utiliza objetivos de missão, sucesso parcial, retirada, derrota e consequências persistentes conforme [CAMPANHA_MISSOES_E_NARRATIVA.md](CAMPANHA_MISSOES_E_NARRATIVA.md). Este documento continua definindo as condições de vitória e encerramento de cada modo.


## Documento complementar: geração procedural e simulação

Os modos de universo procedural, desafios com seed, validação de objetivos e garantias de alcançabilidade estão definidos em [GERACAO_PROCEDURAL_E_SIMULACAO.md](GERACAO_PROCEDURAL_E_SIMULACAO.md). Este documento continua definindo as condições de vitória e encerramento.

## 7. Contrato de encerramento, empate e eliminação

Cada modo declara no início uma condição principal e as rotas alternativas habilitadas. A verificação ocorre em momentos determinísticos após impactos, atualizações de objetivos, fechamento econômico/tecnológico e limite de rodada. Todos os participantes são avaliados na mesma atualização; a ordem interna de processamento não pode favorecer um lado.

No duelo de aniquilação, o núcleo do planeta-alvo adversário chegar a zero concede vitória. Se os núcleos dos dois lados chegarem a zero no mesmo instante simulado, o resultado é empate. O escudo não é condição de eliminação e não é necessário destruir estruturas individuais.

Em partidas sistêmicas, perder um planeta ou uma frota não elimina automaticamente uma facção. A eliminação ocorre quando não resta ativo nem capacidade válida de continuar competindo segundo as regras do modo.

Quando o limite de rodadas for atingido no duelo clássico, comparar primeiro a porcentagem de integridade do núcleo restante e depois a porcentagem de escudo restante. Se ambos os critérios forem iguais, declarar empate. Recursos acumulados não desempatarão por padrão. Outros modos devem declarar seus próprios critérios antes da partida.

Rendição, retirada e capitulação permanecem resultados distintos de derrota forçada. Rotas alternativas — conquista, economia, tecnologia, diplomacia, sobrevivência/evacuação, pontuação e missão — precisam de critérios verificáveis, contrajogo e regra de empate simultâneo. O contrato transversal está em `ESPECIFICACOES_TECNICAS_CENTRAIS.md`.
