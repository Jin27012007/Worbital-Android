# ASTRAL FRONT — Especificações Técnicas Centrais

> Documento de planejamento transversal. Consolida propostas para escala física, simulação de projéteis e colisões, defesa e reparo, encerramento de partidas e comportamento da IA. **Status: regras técnicas aprovadas para orientar a implementação.** Os valores de escala e balanceamento permanecem sujeitos a calibração e testes; isso não reabre as decisões estruturais registradas aqui.
>
> Este documento define contratos comuns. Os documentos especializados continuam responsáveis pelos catálogos completos de armas, propriedades planetárias, economia, facções e modos.

## 1. Princípios de implementação

1. O mesmo estado inicial e os mesmos comandos devem produzir o mesmo resultado.
2. Prévia de trajetória, disparo real e análise tática da IA usam o mesmo simulador.
3. Jogador e IA obedecem às mesmas regras, custos, limites, tempos e informações disponíveis.
4. Parâmetros físicos e de balanceamento ficam em arquivos/configurações centrais, nunca duplicados em scripts.
5. A simulação usa tempo de jogo fixo e não depende da velocidade de renderização ou do tempo real que o jogador leva para decidir.
6. A interface converte unidades físicas para pixels; pixels nunca entram nos cálculos físicos.
7. Toda ação que possa encerrar uma partida é resolvida e verificada numa ordem determinística.

## 2. Escala física e unidades

### 2.1 Sistema de unidades

Adotar unidades internas abstratas, consistentes entre si:

| Grandeza | Unidade interna | Símbolo |
|---|---|---|
| Distância/posição | Unidade de Mundo | UW |
| Massa | Unidade de Massa | UM |
| Tempo | segundo de simulação | s |
| Velocidade | UW por segundo | UW/s |
| Aceleração | UW por segundo ao quadrado | UW/s² |
| Força | UM·UW/s² | — |
| Energia | unidade de energia do jogo | UE |
| Ângulo | radiano internamente; grau na interface | rad/° |

A escala é deliberadamente abstrata. Não assumir que 1 UW equivale a um quilômetro, nem converter valores astronômicos reais sem uma decisão explícita de escala. O renderer define a conversão UW→pixels, que pode mudar sem alterar a simulação.

### 2.2 Referência de cenário

Usar um planeta de referência para normalizar geração e balanceamento. Massa, raio, distância orbital, velocidade de projétil e massa estelar são parâmetros de cenário, não constantes espalhadas pelo código.

Cada corpo celeste deve armazenar, no mínimo:
- identificador estável;
- massa gravitacional;
- raio físico de colisão;
- posição e velocidade no instante simulado;
- parâmetros orbitais, quando sua órbita for controlada;
- propriedades visuais separadas das propriedades físicas.

A massa e o raio devem ser coerentes: densidade média é derivada de massa e volume. Gravidade superficial decorre de massa e raio, não de um bônus arbitrário independente.

### 2.3 Constante gravitacional e faixas

A constante gravitacional interna é um parâmetro global de cenário, calibrado junto com massas, distâncias e velocidade dos projéteis. Não fixar números finais antes de testar a escala completa. A configuração inicial deve incluir cenários de teste de:
- trajetória quase retilínea a grande distância;
- desvio mensurável ao passar perto de um planeta;
- captura/colisão com corpo quando a trajetória cruza sua superfície;
- estabilidade numérica em aproximação rasante;
- tiro que não encontra corpo antes do limite de simulação.

Velocidade, aceleração, raio e massa precisam usar a mesma escala em todas as armas e corpos. Unidades incompatíveis devem ser detectáveis por validações e testes.

## 3. Trajetórias e colisões

### 3.1 Fontes gravitacionais

Durante o voo, o projétil recebe a soma vetorial das contribuições da estrela e dos planetas existentes no sistema. A posição dos planetas é atualizada pelo relógio orbital analítico em cada instante simulado. Não existe troca abrupta de modelo ao entrar ou sair de uma esfera de influência.

No modelo orbital atual, as órbitas dos planetas permanecem controladas e analíticas: a gravidade planetária afeta projéteis, mas não perturba a órbita dos próprios planetas nem gera uma simulação N-body entre corpos celestes.

### 3.2 Lei gravitacional

Para cada corpo fonte, calcular a aceleração vetorial newtoniana simplificada:

- vetor relativo = posição do corpo − posição do projétil;
- módulo da aceleração proporcional a G × massa / distância²;
- direção apontada para o centro do corpo;
- aceleração total = soma das contribuições de todas as fontes habilitadas.

O cálculo deve ser protegido contra distância nula, valores não finitos e avaliação dentro do raio físico de um corpo. O projétil deve colidir com a superfície antes que a integração tente atravessar o corpo. Não usar singularidade numérica nem permitir aceleração infinita.

### 3.3 Integrador e relógio

Proposta:
- passo físico fixo de 1/60 segundo de simulação;
- integrador Runge–Kutta de quarta ordem (RK4) para a posição e velocidade do projétil;
- posições dos corpos-fonte avaliadas nos tempos intermediários do integrador, de acordo com suas órbitas analíticas;
- limite máximo de duração e distância de voo configurado por arma/cenário;
- acumulação de tempo determinística, sem depender do FPS.

RK4 foi escolhido por oferecer boa precisão para trajetórias curvas com poucos corpos e quantidade limitada de projéteis. Se os testes de desempenho em Android demonstrarem custo excessivo, comparar com Verlet/symplectic integrator antes de trocar o método. A prévia e a execução real devem chamar a mesma função e compartilhar o mesmo passo.

### 3.4 Colisão contínua

Não testar colisão apenas na posição final do passo: isso permite que projéteis rápidos atravessem corpos pequenos (*tunneling*).

Entre a posição anterior e a nova posição do projétil, testar a interseção do segmento percorrido com o círculo/esfera de colisão de cada corpo, considerando o movimento do corpo durante o mesmo intervalo. Se houver mais de uma interseção no passo, resolver primeiro a que ocorrer no menor tempo fracionário.

A colisão:
1. encerra o projétil uma única vez;
2. registra corpo atingido, instante, posição e velocidade de impacto;
3. resolve o efeito da arma;
4. executa a verificação de vitória/derrota/empate;
5. remove o projétil da simulação ativa.

A estrela também é corpo sólido e pode destruir o projétil sem causar dano a um participante. Corpos sólidos não podem ser atravessados.

### 3.5 Trajetória prevista

A prévia usa o mesmo integrador, passo, massas, órbitas, colisões e limites da execução real. O resultado deve ser idêntico quando o estado não mudar entre prévia e confirmação.

A interface distingue:
- trajetória calculada;
- incerteza real da arma, se houver dispersão;
- corpos detectados;
- estimativa de impacto;
- informação desconhecida por falta de sensores.

Não adicionar erro aleatório escondido. Se uma arma tiver dispersão, usar um modelo explícito e reproduzível, com seed registrada.

## 4. Escudos, dano, reparo e recuperação

### 4.1 Camadas no combate planetário básico

Cada planeta possui:
- escudo: proteção recuperável;
- núcleo: integridade crítica que define a derrota no duelo de aniquilação;
- estruturas: no estágio básico, não recebem dano individual nem são desativadas por impacto.

A ordem é escudo primeiro e núcleo depois. Dano excedente atravessa o escudo e reduz o núcleo. Não há recuperação passiva do núcleo.

### 4.2 Recuperação de escudo

Proposta:
- o escudo só começa a recarregar depois de passar uma rodada completa sem receber dano;
- a recarga acontece no fechamento da rodada;
- a recarga consome Energia;
- se não houver Energia suficiente, a recarga é reduzida proporcionalmente ou não ocorre, conforme regra única de configuração;
- o escudo nunca ultrapassa seu máximo;
- receber novo dano reinicia o período de espera.

A taxa por rodada e o consumo de Energia ficam na configuração de balanceamento. A recarga não deve tornar inútil o dano persistente: o intervalo de espera e o custo precisam permitir pressão ofensiva.

### 4.3 Reparo manual

Reparar é uma ação principal. No combate planetário básico:
- recupera uma quantidade limitada de integridade do núcleo;
- custa Metal e Energia;
- não pode elevar o núcleo acima do máximo;
- não pode ser executado se o núcleo já chegou a zero;
- tem limite de eficiência por ação e intervalo de reutilização por planeta;
- o custo e a quantidade recuperada são exibidos antes da confirmação;
- não repara escudo diretamente: escudo segue sua própria regra de recarga.

Reparo não pode devolver gratuitamente toda a integridade perdida nem criar um ciclo infinito em que o dano nunca progride. Os limites exatos devem ser testados em partidas longas.

### 4.4 Expansão para naves e estruturas

Quando casco, módulos e estruturas individuais forem habilitados, cada categoria terá suas próprias camadas e regras de reparo. Uma nave de reparo ou oficina poderá recuperar casco e módulos conforme capacidade, tempo, suprimento e segurança. Não aplicar automaticamente a regra de reparo do núcleo planetário a todas as entidades.

## 5. Vitória, derrota, eliminação e empate

### 5.1 Regra principal configurável

Cada modo define uma condição principal e, quando aplicável, condições alternativas visíveis no início da partida. Objetivos secundários só encerram a partida se o modo os declarar como condições de vitória.

A verificação acontece após impactos, atualizações de objetivos, fechamento econômico/tecnológico e limite de rodada. A ordem é idêntica para todos os participantes.

### 5.2 Duelo de aniquilação

No duelo clássico:
- vitória quando o núcleo do planeta-alvo adversário chega a zero;
- derrota quando o próprio núcleo chega a zero;
- o escudo não é condição de eliminação;
- a destruição de estruturas não é necessária.

Se os núcleos dos dois lados chegarem a zero no mesmo instante simulado, o resultado é empate. Não usar a ordem interna de processamento para favorecer um lado.

### 5.3 Partidas de escala sistêmica

Em partidas com vários planetas, frotas e colônias, perder um planeta ou uma frota não elimina automaticamente o participante.

A eliminação ocorre quando o participante não possui mais nenhum ativo ou capacidade válida que permita continuar competindo segundo as regras do modo. O modo deve definir quais ativos contam: planetas habitáveis sob controle, instalações de comando, frotas sobreviventes capazes de fundar/recuperar uma posição, ou aliados com obrigação de continuidade. Não contar unidades sem autonomia ou ativos já condenados como possibilidade fictícia de retorno.

### 5.4 Empates e limite de partida

Empate ocorre quando:
- condições decisivas opostas são cumpridas no mesmo instante e o modo não define prioridade;
- todos os participantes restantes são eliminados simultaneamente;
- o limite de rodada é atingido e os critérios de desempate do modo não distinguem um vencedor;
- o cenário termina sem que qualquer participante possa alcançar uma condição de vitória.

Se houver limite de rodadas, o modo define antes da partida uma classificação de desempate. Para um duelo planetário, proposta: núcleo restante em porcentagem, depois escudo restante em porcentagem; se ainda iguais, empate. Recursos acumulados não devem desempatar por padrão, pois favorecem uma estratégia econômica sem relação necessária com o objetivo militar.

Rendição, retirada e capitulação são resultados distintos de derrota forçada e devem ser registrados separadamente.

### 5.5 Rotas alternativas

O sistema deve suportar as rotas já definidas em CONDICOES_DE_VITORIA_E_MODOS.md: conquista, economia, tecnologia, diplomacia, sobrevivência/evacuação, pontuação e missão. Cada rota precisa de:
- condição objetiva e mensurável;
- período ou etapas de sustentação, quando necessário;
- informação clara para todos os participantes;
- contrajogo identificável;
- regra de empate se mais de um participante concluir a condição na mesma atualização.

## 6. IA — arquitetura e decisão

### 6.1 Princípios

A IA usa regras e avaliação de utilidade, sem serviço externo e sem acesso a informações ocultas. Dificuldade altera qualidade do planejamento, horizonte de busca e tolerância a risco; não concede recursos, dano, precisão ou visão extras.

Toda ação passa pelo mesmo validador de comandos usado pelo jogador. A IA não pode executar ações ilegais nem obter a trajetória real de um projétil antes de calculá-la.

### 6.2 Escolha da ação

Em cada turno:
1. atualizar percepção com informações conhecidas e sua idade;
2. avaliar ameaças imediatas e objetivos do modo;
3. gerar ações legais candidatas;
4. estimar custo, benefício, risco e oportunidade perdida;
5. pontuar as candidatas por utilidade;
6. escolher a melhor ação viável;
7. registrar a razão principal da decisão para depuração.

A pontuação combina, com pesos configuráveis:
- risco de derrota imediata;
- chance de causar dano relevante;
- defesa de ativos importantes;
- necessidade de recursos;
- avanço de objetivo de vitória;
- custo de oportunidade;
- coerência com doutrina e personalidade.

Se duas ações tiverem pontuação equivalente, usar desempate determinístico baseado em prioridade configurada e identificador da ação, não sorte oculto.

### 6.3 Escolha de arma, alvo e mira

A IA:
- elimina armas sem munição, energia, alcance ou requisito;
- avalia alvos conhecidos e legalmente atacáveis;
- considera chance de impacto, dano esperado, camada de defesa, custo, recarga e risco de atingir corpo/objetivo indesejado;
- simula uma grade limitada de ângulos e potências com o mesmo previsor usado pelo jogador;
- escolhe a trajetória de maior utilidade, não necessariamente a de maior dano bruto;
- pode preferir um disparo defensivo, barato ou de pressão se isso favorecer o plano;
- nunca recebe acerto garantido.

A resolução e a prévia usam o mesmo estado e o mesmo algoritmo. A IA não pode consultar resultados futuros para corrigir a mira.

### 6.4 Construção

A IA avalia construções pela necessidade atual e pelo plano estratégico:
- Reator quando energia disponível ou projetada é insuficiente para operações prioritárias;
- Mina quando Metal ameaça limitar reparo, defesa ou expansão;
- Laboratório quando há recursos e tempo para obter benefício tecnológico;
- defesa quando há ameaça detectada ou valor estratégico alto a proteger;
- estruturas ofensivas quando existe alvo, alcance e orçamento para utilizá-las.

A IA reserva recursos para emergências e não constrói algo sem capacidade de operar. Deve respeitar espaço, custo, pré-requisito, manutenção e limite de estruturas.

### 6.5 Pesquisa

A IA seleciona pesquisa com base em:
- ameaça observada e tecnologias demonstradas pelo rival;
- fraqueza atual da própria facção;
- doutrina e condição de vitória habilitada;
- custo, tempo e benefício provável;
- pré-requisitos e disponibilidade de laboratório;
- risco de interromper ou adiar a pesquisa.

Exemplos: pesquisar proteção quando recebe pressão de artilharia; artilharia quando precisa romper defesas; indústria quando a economia restringe produção; sensores quando não consegue obter informação suficiente.

A IA não conhece tecnologia secreta nem composição oculta de inimigos. Pode mudar de projeto diante de emergência, contabilizando o investimento já feito.

### 6.6 Personalidade e dificuldade

Doutrina determina prioridades gerais; personalidade altera tolerância a risco, paciência e preferência por experimentação. Nenhuma personalidade pode forçar uma ação obviamente suicida sem que exista um objetivo estratégico explícito.

Níveis de dificuldade podem variar:
- quantidade de candidatos de mira avaliados;
- profundidade de planejamento;
- frequência de reavaliação;
- precisão das estimativas com informação incompleta;
- capacidade de coordenar ações entre planetas e frotas.

Não variar custos, produção, dano ou informação básica por dificuldade, salvo opção explícita de cenário.

### 6.7 Transparência e testes

Cada ação importante da IA deve poder gerar um registro de diagnóstico: objetivo, opções avaliadas, custo, risco, pontuação e motivo da escolha. A interface do jogador não precisa mostrar todos os cálculos, mas o sistema de depuração deve permitir inspecioná-los.

## 7. Testes de aceitação

### Física e colisões
- repetir o mesmo disparo a partir do mesmo save produz o mesmo impacto;
- prévia e execução real coincidem;
- projétil rápido não atravessa corpos;
- trajetória perto de estrela e planetas é contínua;
- nenhum cálculo gera NaN, infinito ou aceleração singular;
- FPS variável não altera o resultado.

### Escudos e reparo
- escudo não recarrega antes do período de espera;
- recarga consome o recurso correto;
- núcleo não se regenera passivamente;
- reparo respeita custo, limite e intervalo;
- núcleo em zero encerra o duelo sem possibilidade de reparo retroativo.

### Vitória e empate
- destruição de um núcleo encerra duelo;
- destruição simultânea dos dois núcleos resulta em empate;
- perder uma colônia não elimina automaticamente uma facção em modo sistêmico;
- limite de rodada aplica o desempate declarado pelo modo;
- condição de vitória não habilitada não encerra a partida.

### IA
- IA não usa recursos negativos nem ignora pré-requisitos;
- IA não conhece informação não detectada;
- IA pode errar tiros e escolher ações defensivas;
- mira da IA usa o mesmo simulador do jogador;
- mudanças de doutrina alteram prioridades observáveis;
- decisões são reproduzíveis com o mesmo estado e configuração;
- a IA não entra em ciclos de construir/pesquisar sem objetivo ou sem recursos operacionais.

## 8. Decisões ainda pendentes

| Tema | Proposta | Situação |
|---|---|---|
| Unidades internas | UW, UM, segundo de simulação, UW/s e radianos | Aprovado pelo usuário |
| Escala de referência | Normalizada por planeta de referência; sem equivalência real obrigatória | Aprovado pelo usuário |
| Integrador | RK4 com passo fixo de 1/60 s | Aprovado pelo usuário |
| Colisão | Teste contínuo entre posições, com corpos móveis | Aprovado pelo usuário |
| Gravidade | Soma contínua da estrela e planetas; órbitas planetárias controladas | Definido anteriormente |
| Escudo | Recarga após uma rodada completa sem dano, consumindo Energia | Aprovado pelo usuário |
| Núcleo | Sem regeneração passiva; reparo manual limitado | Aprovado pelo usuário |
| Reparo | Ação principal que custa Metal e Energia | Aprovado pelo usuário |
| Vitória no duelo | Núcleo adversário em zero | Aprovado pelo usuário |
| Empate por limite | Núcleo restante, depois escudo; igualdade resulta em empate | Aprovado pelo usuário |
| IA | Regras + pontuação de utilidade + busca limitada de mira | Aprovado pelo usuário |
| Dificuldade | Melhor planejamento, sem bônus ocultos de recursos/dano/visão | Aprovado pelo usuário |

## 9. Próximo passo

Após aprovação, transferir as regras específicas para os documentos responsáveis:
- unidades, gravidade e integração: FISICA_PLANETARIA.md e documento orbital;
- projéteis, colisões, escudos e reparo: SISTEMA_DE_COMBATE.md;
- vitória e empate: CONDICOES_DE_VITORIA_E_MODOS.md;
- escolha de ações, construção e pesquisa: IA_E_FACOES.md;
- relógio e regras transversais: REGRAS_FUNDAMENTAIS_E_MVP.md.

Não implementar os números de balanceamento antes dos testes de escala e trajetória. Primeiro validar consistência física, repetibilidade, custo computacional e legibilidade em tela.

## 10. Consolidação e autoridade

As regras técnicas deste documento foram aprovadas pelo usuário e passam a ser a referência transversal de implementação. Os documentos especializados devem refletir estas regras, sem criar uma segunda versão conflitante.

A aprovação não transforma valores provisórios em constantes finais. Massas, raios, G interno, velocidades, danos, custos, taxas de recarga e limites devem ser calibrados por cenários de teste. Alterações nesses números não mudam o contrato técnico sem revisão explícita.

O projeto será planejado como um jogo espacial complexo. O rótulo MVP usado em documentos antigos descreve apenas um recorte inicial de prototipagem e não representa cancelamento, corte definitivo ou abandono de frotas, exploração, colonização, economia sistêmica, diplomacia, campanha, geração procedural ou multiplayer futuro.
