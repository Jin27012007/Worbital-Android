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
- gravidade estelar simplificada durante o voo do projétil;
- escudo e núcleo como alvos de dano;
- uma ação principal por jogador por rodada;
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
2. **Resolução da ação:** concluir imediatamente o disparo, reparo ou ação escolhida.
3. **Avanço orbital:** avançar as posições dos planetas em um intervalo fixo de um turno.
4. **Verificação de fim:** verificar vitória, derrota, empate ou limite de rodada.
5. **Próximo lado:** entregar o turno ao adversário.
6. **Fechamento da rodada:** depois que os dois lados agirem, atualizar recursos, recargas e efeitos periódicos; então iniciar a rodada seguinte.

**Regra importante:** os planetas avançam depois de cada ação de jogador, não depois da rodada completa. Portanto, cada lado toma sua decisão diante de uma configuração orbital diferente: o segundo jogador recebe o turno após o avanço provocado pela ação do primeiro. A produção de recursos e as atualizações periódicas acontecem apenas depois que ambos concluírem seus turnos, preparando a economia para a rodada seguinte.

## 4. Ações e disparos

Cada jogador recebe **uma ação principal por turno**. No MVP, as ações disponíveis são:

- **Disparar:** escolher ângulo e potência, visualizar a trajetória prevista e confirmar o tiro.
- **Reparar:** recuperar uma quantidade limitada de integridade do núcleo, se houver recurso e se o limite de reparo permitir.
- **Passar:** encerrar o turno sem executar outra ação.

Construir, pesquisar, ativar escudos manualmente, mover unidades e comandar frotas não fazem parte do MVP.

O disparo é resolvido imediatamente antes de passar o controle ao adversário. Enquanto o projétil está em voo:
- a simulação física usa passos fixos;
- o estado orbital dos planetas fica congelado;
- a câmera pode acompanhar o projétil;
- a ação só termina quando houver colisão, saída da região válida ou expiração;
- o resultado real deve chamar o mesmo modelo matemático usado pela prévia de mira.

Isso evita que o jogador tenha de esperar vários turnos para descobrir o resultado do tiro e impede que a posição orbital mude no meio da trajetória. É uma abstração tática deliberada, não uma simulação de tempo astronômico contínuo.

## 5. Modelo orbital do MVP

- Uma estrela central e dois planetas.
- Órbitas circulares, coplanares e com velocidade angular constante.
- Os planetas não colidem nem perturbam gravitacionalmente um ao outro no MVP.
- As posições orbitais são calculadas analiticamente a partir de fase inicial, raio orbital e tempo orbital acumulado; não usar integração física para manter as órbitas circulares.
- O tempo orbital avança uma vez depois de cada ação de jogador, ou seja, duas vezes por rodada completa.
- O disparo usa a posição dos corpos no instante em que o jogador confirma a ação. Depois da resolução da ação, o sistema avança o tempo orbital antes de entregar o turno ao próximo lado.
- A estrela é a única fonte de gravidade considerada na trajetória do projétil no MVP. Gravidade planetária e assistência gravitacional ficam para uma expansão posterior.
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
- passo fixo inicial de 1/60 s para integração do projétil;
- integrador inicial semi-implícito de Euler;
- colisão do projétil com corpos representados por volumes esféricos/circulares simplificados, com teste contínuo entre posições consecutivas para reduzir tunneling.

A constante gravitacional e as massas serão calibradas para a escala do cenário. Não copiar constantes astronômicas reais sem converter a escala: o objetivo é um modelo estável e legível, não uma simulação científica de precisão.

A trajetória deve ter limite máximo de tempo e região de validade. Se o projétil não colidir antes desses limites, o disparo termina como erro/tiro perdido. Esses limites precisam ser parâmetros centralizados, não números repetidos em scripts diferentes.

## 7. Combate e dano

No MVP:
- cada planeta possui um escudo e um núcleo com integridade;
- o dano reduz primeiro o escudo;
- dano excedente, ou dano após o escudo acabar, atinge o núcleo;
- o núcleo chegar a zero encerra a partida imediatamente;
- não há dano localizado, crateras funcionais, atmosfera, incêndio, fragmentação ou destruição individual de edifícios;
- a prévia informa trajetória estimada e alvo provável, mas não promete dano exato quando houver variáveis de impacto.

Os valores de vida, escudo, dano, custo e reparo serão centralizados em uma configuração de balanceamento e tratados como parâmetros provisórios até testes.

## 8. Economia mínima

A economia do MVP deve ser pequena o suficiente para apoiar decisões táticas sem criar uma segunda camada de jogo antes de o combate funcionar.

Proposta:
- começar apenas com **Energia** e **Metal**;
- Energia sustenta ações ou estruturas econômicas futuras; Metal paga reparos e futuras construções;
- no primeiro protótipo, a economia pode ser reduzida a saldo inicial, produção fixa por rodada e custo de reparo;
- a produção periódica é creditada no fechamento da rodada, depois que ambos os jogadores agirem, e fica disponível no início da rodada seguinte;
- não introduzir Cristal ou Dados científicos até existir uma mecânica do MVP que realmente os consuma;
- nenhum recurso pode ser debitado se a ação falhar na validação;
- custos e rendimentos devem existir em uma única configuração de dados.

Se o protótipo de combate ficar mais claro sem economia, a primeira versão de teste poderá usar reparo limitado sem custo. A economia mínima só deve ser ativada quando não atrapalhar a validação do tiro.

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
| Disparo | Resolve imediatamente; órbitas congeladas durante o voo | Pendente |
| Ações | Disparar, reparar ou passar; construir/pesquisar fora do MVP | Pendente |
| Corpos do MVP | Uma estrela e dois planetas; sem luas/asteroides | Pendente |
| Dano | Escudo e núcleo; sem dano estrutural localizado | Pendente |
| Gravidade do projétil | Apenas estrela no MVP | Pendente |
| Partida inicial | Um jogador contra IA local; sem online | Pendente |
| Save | Um slot local com seed e estado completo | Pendente |
| Engine e versão | Godot 4; patch exato a fixar antes da implementação | Pendente |
| Aparelho Android mínimo | Definir por teste de referência antes da otimização | Pendente |

## 14. Próxima etapa após aprovação

Depois que as regras pendentes forem aprovadas ou corrigidas:
1. atualizar este documento para status **Aprovado para MVP**;
2. ajustar os documentos especializados que contradizem as decisões;
3. escolher e fixar a versão exata do Godot 4;
4. criar o projeto executável vazio, com renderer Mobile e orientação horizontal;
5. testar a exportação e execução em um aparelho Android real.

Não iniciar geração procedural, frotas, diplomacia, campanha ou economia completa antes de o MVP passar pelos critérios de aceitação.
