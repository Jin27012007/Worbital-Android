# IA, Facções e Diversidade Estratégica

> Documento de design do ASTRAL FRONT. Sistemas, números e limites descritos como provisórios devem ser validados em protótipos e testes de partidas.

## 1. Objetivo de design

A inteligência artificial deve permitir partidas com estilos de jogo muito diferentes. A variedade não pode depender apenas de trocar nomes, cores, bônus ou níveis de agressividade. Cada facção precisa tomar decisões diferentes sobre como sobreviver, crescer, obter vantagem e vencer.

A IA deve conseguir:
- desenvolver economias especializadas ou equilibradas;
- expandir rapidamente ou consolidar poucos mundos;
- investir em pesquisa, indústria, defesa, mobilidade ou poder militar;
- vencer por pressão militar, superioridade tecnológica, controle territorial, desgaste, logística ou objetivos específicos do modo;
- formar frotas e composições com funções distintas;
- negociar, cooperar, ameaçar, trair ou evitar conflitos conforme seus interesses;
- mudar de plano quando a estratégia atual deixar de ser viável;
- explorar oportunidades do mapa sem conhecer informações que ainda não descobriu.

A meta não é fazer toda IA jogar perfeitamente. É criar adversários legíveis, coerentes, adaptáveis e com fraquezas exploráveis.

## 2. Princípios fundamentais

### 2.1 Estratégia emerge de decisões, não de bônus

Uma facção industrial deve ser industrial porque prioriza infraestrutura, capacidade de produção e logística — não porque recebe recursos gratuitos. Uma facção agressiva deve pressionar cedo porque aceita riscos e investe em força militar — não porque suas armas causam dano extra sem justificativa.

Bônus específicos de facção podem existir futuramente, mas devem ser pequenos, explícitos e incapazes de substituir decisões estratégicas.

### 2.2 Identidade sem rigidez

Cada IA começa com uma doutrina, preferências e tolerâncias a risco. Essas características influenciam suas escolhas, mas não funcionam como uma sequência obrigatória de ações.

Exemplo: uma facção expansionista pode começar colonizando, mas interromper a expansão quando a manutenção das colônias ameaçar sua economia. Uma facção científica pode construir uma frota de ataque para impedir que um rival destrua seu centro de pesquisa.

### 2.3 Informação justa

A IA só pode agir com base em:
- informações públicas;
- planetas, unidades e estruturas que tenha detectado;
- relatórios recebidos por aliados;
- estimativas derivadas de observações anteriores.

Ela não pode consultar diretamente recursos ocultos, ordens do jogador, posições não detectadas ou resultados futuros de projéteis. Dificuldade maior melhora planejamento e interpretação de dados conhecidos, não concede onisciência.

### 2.4 Fraquezas reais

Toda estratégia deve abrir oportunidades de contra-ataque. Uma frota poderosa pode consumir recursos demais; uma economia extensa pode ser difícil de defender; uma defesa concentrada pode deixar rotas vulneráveis; uma corrida tecnológica pode atrasar a produção militar.

A IA precisa ter compromissos e custos visíveis.

## 3. Arquitetura de decisão

A IA será dividida em camadas para facilitar implementação, depuração e expansão.

### 3.1 Camada de percepção

Mantém o que a facção sabe:
- sistemas estelares e corpos celestes descobertos;
- planetas e estruturas detectados;
- movimentos de frotas observados;
- força militar estimada dos rivais;
- relações diplomáticas e tratados conhecidos;
- ameaças, rotas e oportunidades identificadas.

Cada informação deve ter origem e idade. Relatórios antigos perdem confiabilidade. A IA pode suspeitar de uma ameaça, mas deve distinguir suspeita de certeza.

### 3.2 Camada de avaliação estratégica

Calcula prioridades e avalia objetivos concorrentes:
- sobrevivência;
- segurança territorial;
- estabilidade econômica;
- expansão;
- pesquisa;
- superioridade militar;
- controle de rotas;
- influência diplomática;
- objetivos específicos do modo de jogo.

As prioridades são pesos dinâmicos, não uma lista fixa. A ameaça de invasão pode elevar a defesa; a escassez de metal pode suspender a construção de naves; uma oportunidade de colonização pode ser ignorada se a logística estiver saturada.

### 3.3 Camada de planejamento

Transforma prioridades em planos de médio prazo. Um plano contém:
- objetivo;
- motivo;
- recursos necessários;
- etapas;
- prazo ou condição de revisão;
- riscos aceitos;
- critérios de sucesso;
- condições para cancelar ou substituir o plano.

Exemplo: estabelecer uma colônia em um planeta metálico. A IA precisa localizar o alvo, verificar a rota, reservar recursos, preparar transporte e escolta, fundar a colônia e decidir se deve defendê-la ou usá-la como ponto logístico.

### 3.4 Camada operacional

Executa ações concretas:
- construir ou melhorar estruturas;
- alocar recursos;
- pesquisar tecnologias;
- produzir naves;
- compor e movimentar frotas;
- explorar sistemas;
- atacar, defender ou recuar;
- iniciar negociações.

A camada operacional deve respeitar custos, pré-requisitos, tempos de construção e limites reais do jogo.

### 3.5 Camada tática

Durante combates, escolhe:
- alvos;
- armas e munições disponíveis;
- ângulos e trajetórias;
- prioridade entre dano, defesa e controle;
- uso de interceptadores e contramedidas;
- dispersão ou concentração da frota;
- momento de avançar, recuar ou proteger unidades danificadas.

A IA deve considerar a prévia balística e os mesmos limites físicos apresentados ao jogador. Não deve acertar automaticamente nem ignorar obstáculos.

## 4. Doutrinas estratégicas

As doutrinas definem tendências de decisão. Uma facção pode combinar uma doutrina principal com uma secundária, e pode alterar suas prioridades quando a situação exigir.

| Doutrina | Prioridades | Comportamento provável | Vulnerabilidade |
|---|---|---|---|
| Expansionista | Colonização, alcance e recursos | Ocupa sistemas e cria rotas para novas colônias | Frentes extensas e difíceis de defender |
| Industrial | Produção, metal e logística | Constrói infraestrutura e sustenta forças numerosas | Crescimento militar inicial mais lento |
| Científica | Pesquisa e eficiência | Busca tecnologias e vantagens especializadas | Pode ficar vulnerável antes de concluir pesquisas |
| Militarista | Frota, armas e pressão | Mantém forças prontas e procura conflitos favoráveis | Alto custo de manutenção |
| Fortificada | Defesa e sobrevivência | Concentra recursos em posições difíceis de conquistar | Mobilidade e expansão limitadas |
| Mercantil | Rotas, comércio e acordos | Procura parceiros, recursos e vantagens econômicas | Depende de rotas e relações estáveis |
| Tecnológica | Sistemas avançados e qualidade | Investe em unidades e estruturas sofisticadas | Menor volume de produção |
| Predatória | Oportunismo e pilhagem | Ataca alvos isolados e explora fraquezas | Pode criar muitos inimigos |
| Diplomática | Alianças e influência | Evita guerras desnecessárias e constrói coalizões | Pode ser pressionada por rivais que não respeitam acordos |
| Adaptativa | Flexibilidade | Reavalia continuamente o melhor caminho | Pode dispersar investimentos se mudar de plano em excesso |

As doutrinas não são classes fechadas. Por exemplo, uma facção industrial-militar pode produzir uma frota numerosa; uma científica-fortificada pode defender poucos planetas com tecnologia avançada; uma mercantil-expansionista pode colonizar para controlar rotas comerciais.

## 5. Personalidade e tolerância a risco

Personalidade não deve ser confundida com doutrina. A doutrina responde ao que a facção busca; a personalidade influencia como ela reage e aceita riscos.

Eixos de personalidade:
- cautelosa ↔ ousada;
- paciente ↔ imediatista;
- cooperativa ↔ desconfiada;
- disciplinada ↔ oportunista;
- conservadora ↔ experimental;
- conciliadora ↔ confrontadora.

Esses eixos afetam decisões observáveis. Uma IA cautelosa exige vantagem maior antes de atacar. Uma ousada aceita perdas para conquistar um objetivo estratégico. Uma paciente pode adiar uma guerra até concluir sua preparação. Uma oportunista pode atacar uma frota danificada mesmo que não estivesse procurando conflito.

A personalidade não deve impedir decisões racionais. Uma IA agressiva ainda pode recuar quando a derrota for praticamente certa.

## 6. Estratégias econômicas

A IA deve escolher como distribuir recursos de acordo com seu plano e com as condições dos planetas.

### 6.1 Economia equilibrada
Mantém produção diversificada, reservas e capacidade de resposta. É estável, mas raramente domina uma área cedo.

### 6.2 Industrialização concentrada
Investe em poucos planetas com alta produção e logística. Depende de proteger esses centros e manter rotas de suprimento.

### 6.3 Expansão econômica
Prioriza novas colônias, extração e controle de recursos. Cresce em escala, mas aumenta custos de transporte e defesa.

### 6.4 Economia de guerra
Converte grande parte da produção em naves, armas e reparos. Deve ter dificuldade para sustentar esse ritmo indefinidamente.

### 6.5 Economia tecnológica
Investe em pesquisa e estruturas científicas. Pode obter eficiência ou sistemas avançados, mas precisa sobreviver durante o investimento.

### 6.6 Economia de escassez
Adapta-se a poucos recursos, recicla, importa ou conquista o que falta. Deve ser capaz de abandonar projetos inviáveis em vez de bloquear sua economia.

A IA precisa calcular reservas mínimas para manutenção, reparo e emergências. Não deve gastar todos os recursos em uma única construção enquanto deixa frotas sem suprimento.

## 7. Expansão, exploração e colonização

A decisão de colonizar deve considerar mais que a habitabilidade ou a quantidade de recursos.

Critérios de avaliação:
- recursos e especialização do planeta;
- distância e custo de viagem;
- tempo até estabelecer a colônia;
- defesa natural e exposição a rotas inimigas;
- presença de luas, planetoides e cinturões úteis;
- custo de estruturas iniciais;
- capacidade de abastecimento;
- valor estratégico da posição;
- risco de provocar uma guerra;
- necessidade de guarnição.

A IA pode adotar estratégias diferentes:
- expansão ampla, ocupando muitos mundos;
- expansão seletiva, escolhendo poucos alvos valiosos;
- expansão em cadeia, usando colônias como pontos logísticos;
- contenção, bloqueando rotas e passagens;
- consolidação, fortalecendo o território existente antes de crescer;
- exploração indireta, usando sondas e reconhecimento antes de comprometer recursos.

A colonização deve ser cancelada ou adiada quando o custo superar o benefício esperado.

## 8. Pesquisa e desenvolvimento

A IA escolhe pesquisas com base em necessidades, não em uma ordem universal.

Perfis possíveis:
- artilharia e dano;
- defesa e resistência;
- mobilidade e propulsão;
- sensores e reconhecimento;
- indústria e economia;
- logística e manutenção;
- tecnologias especializadas de ambiente;
- sistemas avançados e experimentais.

A escolha deve considerar o que os rivais demonstraram. Se um adversário utiliza armas de longo alcance, a IA pode pesquisar sensores, mobilidade ou defesa apropriada. Não deve conhecer tecnologias secretas sem evidência.

Uma IA pode interromper uma pesquisa quando surgir uma emergência, mas deve considerar o custo perdido e o tempo já investido.

## 9. Construção de frotas e doutrinas militares

A composição da frota deve refletir objetivos, orçamento, inimigos conhecidos e distância operacional.

Modelos de frota possíveis:
- patrulha leve: reconhecimento, interceptação e resposta rápida;
- escolta: proteção de cargueiros e unidades vulneráveis;
- força de assalto: concentração de dano para atacar posições;
- frota de linha: naves resistentes e combate prolongado;
- grupo de bombardeio: ataque a instalações e superfícies;
- frota de cerco: pressão sobre planetas fortificados;
- força de defesa orbital: proteção de sistemas importantes;
- força expedicionária: combate, transporte, reparo e abastecimento;
- frota de interdição: controle de rotas e perseguição;
- frota de engodo: unidades baratas para revelar defesas ou dividir forças inimigas.

A IA não deve produzir sempre a mesma proporção de classes. Deve identificar a função que falta e ajustar a composição.

### 9.1 Avaliação de ameaça

A IA estima:
- número e classe de naves detectadas;
- dano provável e alcance observado;
- defesas e instalações conhecidas;
- distância e tempo de reforço;
- condição das próprias unidades;
- suprimento e capacidade de reparo;
- rotas de retirada.

A estimativa deve conter incerteza. Um relatório de reconhecimento incompleto não pode virar conhecimento perfeito.

### 9.2 Decisões de combate

A IA deve escolher entre atacar, defender, recuar, reforçar, perseguir ou evitar o confronto. A decisão depende do objetivo estratégico, não apenas da força bruta comparada.

Ela pode aceitar perder uma posição para preservar a frota, ou sacrificar unidades para ganhar tempo e proteger um planeta mais importante. Essas decisões precisam ter uma justificativa estratégica rastreável.

## 10. Diplomacia e relações

A diplomacia deve criar decisões com consequências duradouras.

Ações possíveis:
- estabelecer contato;
- propor não agressão;
- formar aliança;
- oferecer ou solicitar comércio;
- compartilhar informações;
- solicitar passagem;
- exigir concessões;
- ameaçar;
- declarar guerra;
- propor paz;
- aceitar rendição;
- romper tratados.

### 10.1 Memória diplomática

Cada facção mantém histórico de:
- guerras e batalhas;
- ataques surpresa;
- tratados cumpridos ou quebrados;
- comércio e ajuda recebida;
- colônias disputadas;
- ameaças e concessões;
- comportamento de aliados em conflitos.

A confiança não deve ser apenas um número arbitrário. Deve ser influenciada por acontecimentos identificáveis e decair gradualmente quando não há novas interações relevantes.

### 10.2 Interesses e alianças

Alianças podem surgir por ameaça compartilhada, comércio, proximidade, ideologia ou necessidade militar. Aliados não precisam concordar em tudo. Podem recusar guerras que não atendam aos seus interesses.

Uma facção pode manter neutralidade, apoiar um aliado, formar uma coalizão ou mudar de lado após quebra de tratado. Traição deve ter custos diplomáticos e consequências previsíveis, não acontecer aleatoriamente sem motivo.

### 10.3 Guerra e paz

Antes de declarar guerra, a IA avalia:
- objetivo político e militar;
- capacidade de vencer;
- custo econômico;
- risco de intervenção de terceiros;
- fronteiras e rotas;
- reservas e reforços;
- condições de paz possíveis.

A guerra deve ter objetivos limitados. A IA pode buscar um planeta, uma rota, reparações ou a neutralização de uma ameaça, em vez de lutar até a destruição total do rival.

## 11. Adaptação e mudança de estratégia

A IA reavalia seus planos em momentos definidos: fim do turno, descoberta relevante, perda de planeta, mudança diplomática, bloqueio logístico ou derrota importante.

Um plano pode:
- continuar;
- ser acelerado;
- ser reduzido;
- ser pausado;
- ser substituído;
- ser cancelado.

Para evitar comportamento errático, a IA deve ter custo de mudança. Investimentos já feitos, recursos reservados e compromissos diplomáticos contam contra abandonar um plano sem motivo suficiente.

A adaptação não significa trocar de doutrina a cada turno. A identidade geral permanece, mas a estratégia concreta pode mudar.

## 12. Modos de jogo e objetivos

A IA precisa compreender as condições de vitória de cada modo.

- Duelo planetário: sobreviver, controlar o campo e destruir ou neutralizar o adversário.
- Conquista orbital: dominar posições, rotas e instalações estratégicas.
- Guerra de sistemas: expandir, defender colônias e manter logística.
- Sobrevivência cósmica: administrar ameaças ambientais e recursos limitados.
- Campanha: cumprir objetivos narrativos, preservar forças e reagir a eventos.
- Partida livre: definir objetivos próprios de expansão, influência, domínio ou sobrevivência.

O comportamento deve mudar conforme as regras do modo, sem exigir uma IA completamente separada para cada um.

## 13. Dificuldade sem trapaça

A dificuldade deve controlar qualidade de decisão e profundidade de planejamento, não conceder recursos invisíveis.

| Nível | Comportamento |
|---|---|
| Fácil | Planejamento curto, menor capacidade de coordenação e erros ocasionais de prioridade |
| Normal | Avaliação consistente, planos simples e reação adequada a ameaças conhecidas |
| Difícil | Planejamento de médio prazo, composição de forças e diplomacia mais cuidadosas |
| Especialista | Melhor gestão de incerteza, coordenação entre frentes e exploração de oportunidades |

A dificuldade não deve:
- revelar posições ocultas;
- alterar resultados físicos;
- receber recursos sem regra explícita;
- ignorar custos;
- prever ações do jogador;
- escolher sempre a resposta perfeita.

A IA especialista ainda precisa ser derrotável por estratégia, preparação e exploração de suas fraquezas.

## 14. Facções procedurais e variedade entre partidas

A geração de facções pode combinar:
- doutrina principal e secundária;
- eixos de personalidade;
- prioridades econômicas;
- preferências tecnológicas;
- postura diplomática;
- preferência por composição de frota;
- tolerância a perdas;
- objetivos de longo prazo.

A combinação deve ser validada para evitar perfis incoerentes ou impossíveis. Por exemplo, uma facção que evita riscos extremos não deve receber simultaneamente uma lógica que a obrigue a iniciar guerras suicidas.

A geração procedural deve usar uma semente registrada na partida. Isso permite reproduzir uma partida para depuração.

Facções geradas também precisam de limites de variedade: duas facções podem compartilhar uma doutrina, mas devem diferir em pelo menos alguns comportamentos observáveis, objetivos ou prioridades.

## 15. Personalidade expressa no jogo

O jogador deve conseguir compreender o estilo de cada rival por meio de ações e relatórios:
- expansão rápida indica pressão territorial;
- concentração de cargueiros e escoltas sugere preparação logística;
- fortificação de fronteiras indica postura defensiva;
- pesquisa consistente indica investimento tecnológico;
- patrulhas e sondas indicam reconhecimento;
- tratados e comércio recorrentes indicam aproximação diplomática.

A tela de inteligência pode apresentar estimativas como:
- tendência estratégica provável;
- nível de ameaça;
- atividade recente;
- confiança da informação;
- relação diplomática;
- possíveis objetivos observados.

A interface deve diferenciar fatos, estimativas e hipóteses. Não revelar a personalidade completa ou os planos secretos da IA.

## 16. Desempenho e implementação no Android

A IA deve ser econômica em CPU e memória.

Diretrizes:
- decisões estratégicas executadas em etapas, sem recalcular tudo a cada quadro;
- atualização tática apenas quando necessária;
- avaliação de candidatos com filtros baratos antes de cálculos detalhados;
- limite de ações e tempo de processamento por turno;
- cache de rotas, ameaças e avaliações que ainda sejam válidas;
- processamento escalonado de facções distantes ou pouco relevantes;
- logs de decisão ativáveis para depuração.

Não usar redes neurais ou modelos generativos como requisito para a IA principal. Heurísticas, estados, pontuações e planejamento determinístico são mais previsíveis, leves e fáceis de testar. Sistemas mais sofisticados podem ser experimentados depois, sem tornar o jogo dependente de conexão ou serviço externo.

## 17. Transparência e depuração

Toda decisão importante deve registrar:
- situação percebida;
- objetivo ativo;
- alternativas avaliadas;
- fatores que influenciaram a escolha;
- custo estimado;
- risco aceito;
- motivo da decisão final.

Esses registros são ferramentas de desenvolvimento e podem alimentar relatórios simplificados dentro do jogo. O jogador não precisa ver os cálculos internos, mas deve conseguir entender comportamentos relevantes.

## 18. Plano de implementação

### Fase 0 — Base funcional
- percepção limitada e memória de informações;
- avaliação de ameaças;
- economia básica;
- construção e pesquisa;
- seleção de ações válidas;
- logs de decisão.

### Fase 1 — Estilos econômicos
- economia equilibrada, industrial, expansionista e de guerra;
- escolha de especialização planetária;
- reservas e prioridades de recursos;
- capacidade de cancelar projetos inviáveis.

### Fase 2 — Exploração e expansão
- sondas e reconhecimento;
- avaliação de planetas;
- colonização e logística;
- proteção de rotas e colônias.

### Fase 3 — Frotas e combate
- composição por função;
- movimentação e posicionamento;
- avaliação de confronto;
- uso de armas e defesas;
- retirada e perseguição.

### Fase 4 — Personalidade e doutrinas
- combinação de doutrinas;
- eixos de personalidade;
- tolerância a risco;
- adaptação sem mudanças erráticas.

### Fase 5 — Diplomacia
- memória de relações;
- tratados e comércio;
- alianças e coalizões;
- guerra, objetivos e paz.

### Fase 6 — Facções procedurais e campanha
- geração de perfis;
- objetivos de longo prazo;
- eventos e rivalidades;
- comportamento específico por modo.

## 19. Testes obrigatórios de diversidade

A IA não será considerada pronta apenas porque consegue construir, colonizar e atacar. Deve passar por testes comparativos.

1. Duas facções com doutrinas diferentes devem produzir padrões observáveis diferentes ao longo de várias partidas.
2. Uma facção expansionista deve saber interromper a expansão quando não consegue sustentar as colônias.
3. Uma facção científica deve conseguir defender seu investimento quando ameaçada.
4. Uma facção militarista deve sofrer consequências econômicas por manter uma força muito grande.
5. Uma facção fortificada deve ser vulnerável a bloqueio, isolamento ou ataques logísticos.
6. Uma facção mercantil deve avaliar quando comércio é melhor que guerra.
7. Uma IA deve conseguir mudar de plano após perder um planeta importante.
8. A IA não pode reagir a unidades que não detectou.
9. A IA não pode gastar recursos inexistentes nem ignorar tempos de construção.
10. Em dificuldades equivalentes, facções diferentes devem continuar vencíveis por estratégias diferentes.
11. A diplomacia deve produzir memória: quebrar um tratado precisa afetar relações futuras.
12. A IA não deve ficar presa repetindo uma ação inválida ou alternando planos sem progresso.

As partidas de teste devem registrar resultados, duração, decisões, recursos, perdas e variedade de estratégias. Ajustes de balanceamento devem se basear em muitas partidas, não em um único confronto.

## 20. Decisões reservadas para prototipagem

- Quantidade máxima de facções ativas por sistema e por partida.
- Frequência de atualização da IA estratégica.
- Modelo numérico de avaliação de ameaças.
- Limites de memória diplomática.
- Regras de comércio e compartilhamento de visão.
- Condições exatas de vitória diplomática, econômica ou territorial.
- Grau de autonomia de aliados controlados pela IA.
- Limites de CPU por turno em aparelhos Android de entrada.

Esses valores não devem ser fixados antes de medir desempenho e observar partidas reais.

## 21. Relação com os demais documentos

- [Conceito Base](CONCEITO_BASE.md)
- [Física Planetária](FISICA_PLANETARIA.md)
- [Dinâmica Orbital e Corpos Menores](DINAMICA_ORBITAL_E_CORPOS_MENORES.md)
- [Sistema de Combate](SISTEMA_DE_COMBATE.md)
- [Naves, Frotas e Guerra Orbital](NAVES_FROTAS_E_GUERRA_ORBITAL.md)

Este documento define o comportamento das facções e a tomada de decisão da IA. Os documentos de combate, planetas e frotas continuam responsáveis pelas regras físicas e operacionais que a IA deve respeitar.


## Documento complementar: diplomacia e espionagem

As regras de tratados, comércio entre facções, coalizões, influência, espionagem, contraespionagem e consequências políticas estão detalhadas em [DIPLOMACIA_ESPIONAGEM_E_POLITICA.md](DIPLOMACIA_ESPIONAGEM_E_POLITICA.md). Este documento continua definindo como cada personalidade e doutrina decide utilizar essas ferramentas.


## Documento complementar: eventos dinâmicos

A detecção, avaliação, preparação e resposta das facções a crises e oportunidades está detalhada em [EVENTOS_DINAMICOS.md](EVENTOS_DINAMICOS.md). Este documento define as prioridades e personalidades que orientam as decisões da IA.


## Documento complementar: campanha e narrativa

A participação das facções em missões, seus objetivos persistentes, limites de conhecimento e reações às escolhas do jogador estão integrados em [CAMPANHA_MISSOES_E_NARRATIVA.md](CAMPANHA_MISSOES_E_NARRATIVA.md). Este documento continua definindo a arquitetura de decisão e personalidade da IA.


## Documento complementar: geração procedural e simulação

A criação de perfis de facção, distribuição territorial, relações iniciais, autonomia estratégica e simulação fora de cena está integrada em [GERACAO_PROCEDURAL_E_SIMULACAO.md](GERACAO_PROCEDURAL_E_SIMULACAO.md). Este documento continua definindo a lógica de decisão, personalidade e doutrinas da IA.

## 12. Contrato operacional aprovado da IA

A IA utiliza arquitetura baseada em regras e avaliação de utilidade, sem serviço externo. Em cada turno, atualiza sua percepção, avalia ameaças e objetivos, gera ações legais, estima custo/benefício/risco, pontua as alternativas e escolhe a melhor ação viável. Empates de pontuação são resolvidos deterministicamente.

A IA usa apenas informações públicas, detectadas ou recebidas por aliados. Não consulta recursos ocultos, ordens do jogador, posições não detectadas nem resultados futuros. Jogador e IA passam pelo mesmo validador de ações e obedecem aos mesmos custos, pré-requisitos, limites e tempos.

Para atacar, a IA elimina armas inválidas, avalia alvos conhecidos, estima dano e custo, e busca um conjunto limitado de ângulos e potências com o mesmo simulador de trajetória e colisão utilizado pela prévia do jogador. Não recebe acerto garantido; pode errar, defender ou escolher uma ação econômica se isso tiver maior utilidade estratégica.

A construção é orientada por gargalos e objetivos: Reator para déficit de Energia, Mina para escassez de Metal, Laboratório quando houver recursos e tempo para retorno tecnológico, defesa diante de ameaça conhecida e estruturas ofensivas quando houver oportunidade real de emprego. A IA reserva recursos para emergências e respeita capacidade operacional.

A pesquisa considera ameaça observada, fraquezas próprias, doutrina, condição de vitória, custo, tempo, pré-requisitos e investimento já realizado. Pode mudar de projeto diante de emergência, mas não conhece tecnologia secreta do adversário.

A dificuldade melhora horizonte de planejamento, quantidade de opções avaliadas, estimativas e coordenação. Não concede bônus ocultos de recursos, dano, precisão ou visão. Doutrina e personalidade alteram prioridades e tolerância a risco, sem obrigar decisões irracionais.

As decisões devem produzir registros de diagnóstico com objetivo, alternativas, custo, risco, pontuação e razão da escolha. O contrato técnico e os testes estão em `ESPECIFICACOES_TECNICAS_CENTRAIS.md`.
