# ASTRAL FRONT — Contratos Operacionais

> Documento normativo de implementação. Fecha os contratos entre Turn Manager, relógios, comandos, eventos, módulos de domínio e persistência. **Status: contratos operacionais consolidados para orientar a implementação.** Ainda não existe código executável.
>
> Este documento complementa `ARQUITETURA_TECNICA.md` e `ESPECIFICACOES_TECNICAS_CENTRAIS.md`. Não reduz o escopo do jogo. Parâmetros de balanceamento continuam configuráveis; os protocolos e a ordem de execução descritos aqui não são opcionais por módulo.

## 1. Autoridade e princípios

1. O estado da partida é alterado somente por operações aceitas pelo Application Layer e executadas pelos módulos de domínio.
2. A interface, a IA e futuras entradas de rede enviam comandos; nenhuma delas altera diretamente entidades.
3. Uma ação aceita é atômica: ou todas as validações passam e a transação é aplicada integralmente, ou nada muda.
4. Uma ação rejeitada não consome ação, recursos, munição, tempo de turno ou orçamento.
5. Cada turno aceito consome exatamente uma ação principal, inclusive Passar.
6. O tempo estratégico só avança em pontos definidos pelo Turn Manager. Nenhum módulo mantém relógio estratégico independente.
7. Projéteis ativos, corpos orbitais e demais fenômenos físicos avançam no mesmo intervalo simulado.
8. Eventos registram fatos já ocorridos. Não são comandos e não podem ser usados como atalho para mutações arbitrárias.
9. A mesma sequência de comandos válidos, estado inicial, conteúdo e seed deve produzir a mesma sequência de eventos e o mesmo estado final na mesma versão de simulação.
10. A versão de regras, conteúdo e configuração de cenário faz parte da identidade reproduzível de uma partida.

## 2. Vocabulário e relógios

- **Turno:** oportunidade de um participante executar uma ação principal.
- **Rodada:** ciclo completo em que todos os participantes ativos recebem um turno.
- **Ação principal:** comando aceito que ocupa o turno, inclusive Passar.
- **Tempo de turno (T_turn):** duração fixa de tempo estratégico/físico avançada após cada ação aceita. É parâmetro de cenário centralizado, igual para os participantes do mesmo modo, salvo regra explícita.
- **Passo físico:** 1/60 segundo de simulação, usado para integração RK4 e atualização sincronizada dos corpos.
- **Tempo simulado:** relógio monotônico da partida, expresso em segundos internos.
- **Fase:** estado operacional do Turn Manager, não uma unidade de tempo.

O tempo real do aparelho, o FPS e o tempo que o jogador demora para escolher uma ação não alteram T_turn. O jogo pode pausar a apresentação enquanto aguarda entrada, mas o relógio simulado fica parado.

T_turn permanece configurável e precisa ser calibrado em testes. Para preservar o passo fixo, o cenário define `turn_physics_ticks` como inteiro positivo e calcula `T_turn = turn_physics_ticks / 60` segundos. Não usar passo fracionário no fechamento do turno. Não inventar um valor universal em scripts. O cenário armazena a quantidade de ticks e a inclui no save.

## 3. Máquina de estados da partida

Estados de alto nível:

1. `INITIALIZING`: valida cenário, regras, participantes, conteúdo e seed.
2. `TURN_START`: define participante ativo, número do turno e orçamento de uma ação principal.
3. `AWAITING_COMMAND`: recebe consultas e comandos do participante ativo.
4. `VALIDATING_COMMAND`: valida identidade, fase, propriedade, requisitos, custos e limites.
5. `COMMITTING_ACTION`: aplica atomicamente a ação e publica seus eventos imediatos.
6. `ADVANCING_TIME`: avança T_turn em passos físicos fixos, com corpos e projéteis sincronizados.
7. `RESOLVING_STEP_EVENTS`: resolve colisões e eventos físicos do passo em ordem determinística.
8. `CHECKING_TERMINATION`: verifica objetivos, eliminação, vitória, derrota e empate.
9. `TURN_END`: registra fim do turno e seleciona o próximo participante.
10. `ROUND_UPKEEP`: executa uma única vez após todos os participantes ativos completarem seus turnos.
11. `MATCH_FINISHED`: congela comandos de jogo e apresenta o resultado.
12. `ERROR_RECOVERY`: interrompe avanço inseguro, preserva último snapshot válido e registra diagnóstico.

Transições proibidas devem ser recusadas pelo Turn Manager. A interface apenas reflete a fase atual.

## 4. Ordem normativa de um turno

Para cada participante ativo, executar exatamente esta sequência:

1. **Abrir turno:** definir participante, número do turno, fase e orçamento de uma ação principal.
2. **Aguardar comando:** permitir consultas sem alteração e receber um comando.
3. **Validar comando:** conferir partida ativa, participante correto, fase, command_id, revisão do estado, entidade e propriedade, requisitos, alcance, custos, limites e orçamento.
4. **Rejeitar ou aceitar:** se inválido, devolver erro tipado sem mutação e continuar aguardando. Se válido, reservar/verificar os custos e aplicar a transação integralmente.
5. **Registrar ação:** consumir uma ação principal, incrementar a revisão autoritativa e registrar o comando aceito e seus eventos.
6. **Avançar tempo:** avançar exatamente T_turn. Dividir o intervalo em passos de 1/60 s; o último passo pode ser fracionário apenas se T_turn não for múltiplo de 1/60, mantendo a mesma regra em todas as execuções. Preferencialmente calibrar T_turn como múltiplo do passo.
7. **Atualizar corpos:** em cada subinstante RK4, calcular posições analíticas de todos os corpos orbitais relevantes.
8. **Atualizar fenômenos ativos:** integrar todos os projéteis ativos no mesmo passo; processar movimento de naves e outros fenômenos temporizados conforme o contrato do respectivo módulo.
9. **Resolver colisões:** detectar colisões contínuas; identificar o instante mais próximo. Colisões no mesmo instante simulado são agrupadas e resolvidas como lote simultâneo, sem vantagem pela ordem de iteração.
10. **Publicar resultados:** registrar impactos, dano, interceptações, expirações e efeitos resultantes, com ordem de sequência estável.
11. **Verificar encerramento:** após o lote de efeitos do mesmo instante, verificar condições de vitória e empate. Se a partida terminar, interromper o restante do turno e não iniciar manutenção de rodada.
12. **Fechar turno:** registrar o estado estável, alternar para o próximo participante ativo ou iniciar fechamento de rodada.

O participante adversário só recebe seu turno depois que o intervalo T_turn do participante atual termina. A escolha do jogador não consome tempo real simulado. Projéteis disparados em turnos anteriores continuam avançando durante todos os intervalos T_turn.

### 4.1 Ação que cria um projétil

Um disparo cria o projétil no instante simulado atual, com posição, velocidade e parâmetros derivados do comando validado. O projétil participa imediatamente do intervalo T_turn que sucede o disparo. Portanto, ele pode colidir antes do próximo participante agir. A ação de disparar não espera o projétil completar toda a trajetória.

### 4.2 Ações imediatas

Reparar, construir, iniciar pesquisa, emitir ordem ou passar são aplicados no instante de confirmação, antes do avanço T_turn. Efeitos que dependem de fechamento de rodada aguardam ROUND_UPKEEP. Construção instantânea do recorte inicial entra em operação após a transação; módulos futuros podem definir filas e tempos próprios, respeitando a mesma ordem global.

### 4.3 Participantes eliminados

Se um participante for eliminado durante a resolução, ele deixa a ordem de turnos. O próximo participante válido é escolhido pela ordem estável da partida. Se restar um único participante elegível, avaliar vitória imediatamente. Em modos de equipes ou alianças, usar as regras de eliminação do modo, não uma suposição global.

## 5. Ordem normativa do fechamento de rodada

ROUND_UPKEEP ocorre uma vez depois que todos os participantes ainda ativos concluírem um turno completo. A ordem é fixa:

1. **Eventos de fronteira:** processar eventos agendados para o instante de fechamento, incluindo eventos ambientais e mudanças de cenário.
2. **Produção bruta:** calcular e creditar produção de recursos de planetas, estruturas, colônias, rotas e outras fontes.
3. **Consumo obrigatório e manutenção:** cobrar energia, combustível, suprimentos, manutenção e custos recorrentes; aplicar desligamentos ou degradação conforme regras do módulo.
4. **Recarga de escudos:** aplicar recarga elegível, após o custo de manutenção, respeitando o requisito de uma rodada completa sem dano e a disponibilidade de Energia.
5. **Progresso de construção e pesquisa:** avançar filas e projetos com os recursos e condições válidos; conclusão libera efeitos a partir da rodada seguinte, salvo regra explícita de conteúdo.
6. **Recargas e temporizadores:** atualizar cooldowns, duração de efeitos, janelas de detecção e prazos cuja regra diga explicitamente “por rodada”.
7. **Atualização de objetivos:** atualizar controle territorial, pontuação, progresso de missão, tratados e condições sustentadas por rodada.
8. **Eventos derivados:** avaliar gatilhos causados pelos resultados anteriores e agendar efeitos para o instante definido, sem reentrância ilimitada na mesma fase.
9. **Verificação final:** verificar vitória, derrota, empate, limite de rodadas e eliminação.
10. **Avançar rodada:** incrementar o contador e abrir o turno do primeiro participante ativo da próxima rodada.

Nenhum módulo pode executar produção, pesquisa, recarga ou manutenção fora da sua etapa designada. Se um módulo precisar de uma atualização adicional, deve propor uma fase explícita neste contrato antes de implementá-la.

### 5.1 Escudo e dano na rodada

Qualquer dano recebido durante a rodada R marca o escudo como danificado em R e impede recarga no fechamento de R. Se a rodada R+1 inteira terminar sem novo dano, a recarga pode ocorrer no fechamento de R+1. Novo dano reinicia a espera. A recarga ocorre depois dos custos obrigatórios e nunca ultrapassa o máximo.

### 5.2 Recursos insuficientes

Custos de manutenção são avaliados por entidade e prioridade configurada pelo módulo. A regra deve declarar previamente o que desliga ou degrada quando falta recurso. Não permitir saldo negativo acidental. A produção bruta é creditada antes da manutenção, tornando o resultado independente da ordem de iteração das estruturas.

## 6. Contrato de comandos

### 6.1 Envelope obrigatório

Todo comando de jogo usa um envelope lógico com:

| Campo | Tipo | Regra |
|---|---|---|
| `schema_version` | inteiro | versão do protocolo de comando |
| `match_id` | string | partida de destino |
| `command_id` | string | identificador único e idempotente |
| `issuer_id` | string | participante/ator que emite |
| `expected_state_revision` | inteiro | revisão autoritativa observada pelo emissor |
| `turn_number` | inteiro | turno em que o comando foi criado |
| `command_type` | string | tipo registrado no catálogo de comandos |
| `payload` | objeto | parâmetros tipados específicos do comando |

Não usar nome de exibição ou índice de array como identidade. Campos desconhecidos em versão incompatível devem gerar erro de protocolo, não ser interpretados silenciosamente.

### 6.2 Catálogo e payloads

Cada tipo de comando define payload, pré-condições, custos, efeito e eventos possíveis. Exemplos:

- `combat.fire`: `weapon_instance_id`, `origin_entity_id`, `angle_rad`, `power`, `target_hint_id?`.
- `planet.repair_core`: `planet_id`, `requested_amount` ou opção de reparo definida pelo conteúdo.
- `construction.build`: `planet_id`, `structure_definition_id`, `slot_id`.
- `research.start_or_advance`: `planet_id`, `technology_id`.
- `turn.pass`: payload vazio.

A UI pode enviar valores de mira e seleção; o domínio recalcula trajetória, custos e validade. Não confiar em valores calculados pela interface.

### 6.3 Validação e transação

A validação ocorre em duas partes:

1. **Validação estrutural:** protocolo, versão, campos, tipos, IDs e fase.
2. **Validação de domínio:** permissão, propriedade, pré-requisitos, alcance, recursos, munição, limites, cooldown e regras do modo.

Após validação, a transação deve:
- revalidar os recursos no estado atual;
- aplicar todos os débitos e alterações;
- consumir o orçamento de ação;
- incrementar state_revision uma única vez por comando aceito;
- registrar resultado e eventos na sequência;
- retornar confirmação.

Se qualquer etapa falhar antes do commit, reverter integralmente. Não debitar primeiro e validar depois. Eventos de sucesso só são publicados após o commit.

### 6.4 Idempotência e rejeições

O mesmo `command_id` recebido novamente não pode executar a ação duas vezes. Retornar o resultado original se já foi processado. Um novo comando deve ter novo ID.

Códigos mínimos de rejeição:
- `ERR_MATCH_NOT_ACTIVE`
- `ERR_WRONG_PHASE`
- `ERR_NOT_ACTIVE_PARTICIPANT`
- `ERR_STALE_STATE`
- `ERR_DUPLICATE_COMMAND` (quando não for possível retornar o resultado anterior)
- `ERR_INVALID_PAYLOAD`
- `ERR_ENTITY_NOT_FOUND`
- `ERR_NOT_OWNER`
- `ERR_REQUIREMENT_NOT_MET`
- `ERR_INSUFFICIENT_RESOURCE`
- `ERR_OUT_OF_RANGE`
- `ERR_COOLDOWN`
- `ERR_ACTION_BUDGET_EXHAUSTED`
- `ERR_LIMIT_REACHED`
- `ERR_MATCH_FINISHED`

Rejeições não alteram revisão, recursos, orçamento, relógio ou log de eventos de domínio. Podem gerar logs técnicos fora do estado da partida.

## 7. Consultas

Consultas não alteram estado, não consomem turno e não publicam eventos de domínio. Exemplos:
- obter estado público de planeta/frota;
- listar comandos possíveis;
- consultar custos e pré-requisitos;
- calcular prévia de trajetória;
- consultar objetivos e condições de vitória;
- obter relatórios econômicos e populacionais;
- consultar mapa e informações detectadas.

Toda consulta que envolva informação de facção deve receber o contexto de percepção do solicitante. A consulta não pode revelar dados ocultos apenas porque existem no estado autoritativo. A prévia de trajetória é uma simulação sem commit e não cria projétil.

## 8. Contrato de eventos

### 8.1 Envelope

Todo evento de domínio contém:

| Campo | Tipo | Regra |
|---|---|---|
| `schema_version` | inteiro | versão do protocolo |
| `event_id` | string | ID único |
| `match_id` | string | partida |
| `sequence` | inteiro crescente | ordem total dentro da partida |
| `simulation_time` | número | instante simulado em segundos |
| `round_number` | inteiro | rodada |
| `turn_number` | inteiro | turno |
| `phase` | string | fase que originou o fato |
| `event_type` | string | nome tipado |
| `source_entity_id?` | string | entidade de origem |
| `target_entity_id?` | string | entidade afetada |
| `payload` | objeto | dados do fato ocorrido |

Exemplos: `turn.action_committed`, `projectile.spawned`, `projectile.impact_resolved`, `planet.shield_damaged`, `planet.shield_recharged`, `economy.production_credited`, `research.completed`, `faction.eliminated`, `match.finished`.

### 8.2 Ordenação de eventos simultâneos

Eventos recebem sequência monotônica. Para eventos em instantes diferentes, prevalece o tempo simulado. No mesmo instante:
1. agrupar efeitos físicos que devem ser simultâneos;
2. ordenar entidades por ID estável apenas para serialização e apresentação;
3. aplicar o lote sem favorecer participante por ordem de array;
4. publicar eventos derivados numa ordem estável por categoria e ID;
5. verificar condições de vitória após o lote completo.

Não usar ordem de conexão de sinais, ordem de dicionário ou ordem incidental de nós para decidir resultado.

### 8.3 Efeitos de eventos

O estado autoritativo é atualizado pela transação/sistema responsável antes da publicação. Consumidores de eventos atualizam projeções, relatórios, notificações, objetivos ou sistemas explicitamente designados. Não permitir que dois assinantes apliquem o mesmo dano ou débito novamente.

Eventos persistidos formam um registro diagnóstico e de reprodução. O projeto não depende de event sourcing puro: snapshots autoritativos continuam sendo a fonte de carregamento, e o log permite auditoria/replay e localização de divergências.

### 8.4 Eventos agendados

Eventos futuros são armazenados numa fila ordenada por:
1. instante simulado de execução;
2. fase de execução;
3. prioridade explícita do tipo;
4. ID do evento.

Um evento criado durante uma fase não pode reentrar indefinidamente nessa mesma fase. Seu contrato deve dizer se executa imediatamente após a transação, no próximo passo físico, no fechamento da rodada ou em instante futuro.

## 9. IDs, revisão e determinismo

- IDs persistentes são únicos na partida e nunca reutilizados.
- Entidades geradas proceduralmente recebem IDs derivados de namespace/índice estável ou de alocador determinístico.
- Cada transação autoritativa concluída incrementa `state_revision` uma vez: commit de comando, conclusão do intervalo físico do turno, lote de eventos de fronteira e fechamento de rodada. Consultas e rejeições não incrementam. Passos internos de RK4 pertencem à mesma transação de avanço do turno; não incrementam a revisão individualmente.
- Eventos recebem `sequence` crescente e nunca são renumerados dentro de uma partida.
- Iterações que afetam estado usam ordenação explícita por prioridade e ID.
- Fluxos RNG são separados por finalidade e seus estados são salvos.
- Não usar relógio do sistema, ordem de threads, FPS, hash não determinístico ou aleatoriedade global em regra de jogo.
- A simulação de partida é serial; paralelismo pode ser usado para consultas sem efeitos, geração de apresentação ou cálculos que retornem resultados aplicados em ordem determinística.
- A garantia inicial é reprodução idêntica na mesma versão de regras, conteúdo e plataforma de execução. Reprodutibilidade bit a bit entre arquiteturas diferentes precisa ser comprovada por testes; não prometer antes dessa validação. Se necessária, a implementação deverá adotar quantização numérica ou representação determinística adicional.

## 10. Contrato de persistência

### 10.1 Pontos seguros

O save só é permitido em pontos estáveis:
- fase `AWAITING_COMMAND`, antes de receber o próximo comando;
- início de `ROUND_UPKEEP`, antes de começar a manutenção;
- após `ROUND_UPKEEP`, antes de abrir o próximo turno.

Nunca salvar no meio de uma transação, entre subetapas RK4, durante resolução de lote simultâneo ou enquanto uma mutação parcial estiver pendente.

Projéteis em voo não impedem salvamento num ponto seguro: salvar sua posição, velocidade, estado, parâmetros, instante simulado e dados necessários para continuar a integração. O relógio orbital, estado dos corpos e timers precisam representar o mesmo instante.

### 10.2 Conteúdo obrigatório

O snapshot deve incluir:
- `save_schema_version`, versão do jogo, versão de regras e versão/ID do pacote de conteúdo;
- `match_id`, modo, cenário, opções e participantes;
- seed raiz e estado de cada fluxo RNG;
- relógio simulado, T_turn, passo físico, rodada, turno, fase e participante ativo;
- `state_revision`, próximo número de sequência de evento e resultados de comandos idempotentes ainda relevantes;
- todas as entidades autoritativas, IDs e relações;
- recursos, integridade, escudos, cooldowns, filas, ordens, relações, objetivos e estado da IA;
- projéteis e fenômenos ativos, incluindo posição, velocidade, parâmetros, idade, vida restante e estado de colisão;
- fila de eventos agendados;
- histórico de dano necessário para recarga de escudo;
- log de eventos ou checkpoint/referência que permita diagnóstico e replay.

A seed reconstrói o cenário inicial, não substitui o estado atual. Não regenerar recursos, planetas ou entidades ao carregar uma partida existente.

### 10.3 Formato e integridade

Formato lógico inicial: snapshot versionado com campos explícitos e tipos estáveis; usar JSON UTF-8 como formato de inspeção/intercâmbio inicial, desde que a serialização de números e IDs seja validada. Dados binários grandes podem ser armazenados em blocos separados com manifesto e checksum.

Cada save deve incluir checksum SHA-256 do conteúdo canônico sem o próprio campo de checksum. Ao carregar, validar checksum, versão, IDs, referências, limites e invariantes de domínio antes de ativar a sessão.

### 10.4 Gravação segura

1. Criar snapshot imutável em ponto seguro.
2. Serializar para arquivo temporário no mesmo diretório do destino.
3. Reabrir e validar o arquivo temporário, incluindo checksum.
4. Preservar a última versão válida como backup.
5. Substituir o destino pelo temporário por operação de renomeação/substituição segura suportada pela plataforma.
6. Confirmar sucesso e atualizar metadados do slot.

Se qualquer etapa falhar, manter o save anterior intacto, informar erro e registrar diagnóstico. Nunca apagar o arquivo válido antes de validar o novo. O comportamento de rename/replace deve ser testado no Android real.

### 10.5 Carregamento e migração

Carregar primeiro para uma sessão temporária. Validar versão, conteúdo, IDs, referências, recursos, fase, projéteis e invariantes. Só substituir a sessão ativa após validação completa.

Migrações são sequenciais e explícitas, uma versão por vez. Criar backup antes de migrar. Se conteúdo obrigatório estiver ausente ou uma migração não puder preservar invariantes, abortar e manter o original. Não “consertar” silenciosamente uma partida removendo entidades ou concedendo recursos.

## 11. Erros e recuperação

- Erro de comando: rejeitar somente o comando; partida permanece na fase de entrada.
- Erro recuperável de apresentação: registrar, reconstruir a projeção a partir do estado autoritativo.
- Erro de gravação: preservar último save válido.
- Erro de carregamento: não substituir a sessão ativa.
- Erro durante simulação que comprometa determinismo ou integridade: interromper avanço, registrar fase, revisão, último evento e snapshot seguro; não continuar com estado parcialmente resolvido.
- Falha de aplicação: ao reiniciar, carregar o último snapshot seguro e, se houver log confiável após ele, reproduzir apenas comandos confirmados, nunca comandos rejeitados ou entrada não confirmada.

## 12. Testes de aceitação dos contratos

### Turnos e relógios
- ação rejeitada não avança relógio;
- cada comando aceito consome uma ação;
- Passar avança exatamente T_turn;
- cada ação aceita avança órbitas e projéteis pelo mesmo T_turn;
- tempo real de espera e FPS não alteram o estado;
- ROUND_UPKEEP ocorre uma vez, após todos os participantes ativos.

### Colisões e simultaneidade
- projéteis ativos avançam juntos;
- colisões simultâneas são resolvidas em lote;
- troca de ordem de arrays não altera vencedor ou dano;
- após o lote de um instante, vitória/empate é verificada antes de avançar o tempo.

### Comandos e eventos
- comando inválido não altera estado, recursos, revisão ou orçamento;
- repetição do mesmo command_id não duplica efeito;
- command_id diferente com revisão obsoleta é rejeitado;
- evento tem sequência única e ordenação reproduzível;
- assinantes não reaplicam mutações já confirmadas.

### Persistência
- salvar e carregar preserva estado e continuação de projéteis em voo;
- interrupção durante gravação mantém ao menos o save anterior válido;
- checksum inválido impede carregamento;
- migração falha sem alterar o arquivo original;
- salvar em fase proibida é recusado.

### Determinismo
- mesma seed, conteúdo, configuração e comandos aceitos produzem mesmos snapshots e eventos na plataforma-alvo;
- testes detectam o primeiro evento divergente;
- nenhuma regra depende do FPS, relógio do dispositivo ou ordem incidental de nós.

## 13. Decisões configuráveis que não são contratos pendentes

Os seguintes valores permanecem calibráveis sem reabrir a arquitetura:
- duração T_turn;
- taxas de produção e manutenção;
- custos e rendimentos;
- cooldowns e duração de efeitos;
- limites de projéteis e entidades ativas;
- prioridades específicas de manutenção por classe;
- tamanho máximo de save e política de retenção de backups.

Qualquer alteração que mude a ordem de fases, semântica de comandos, atomicidade, simultaneidade, pontos seguros ou conteúdo obrigatório do save exige revisão deste documento e dos testes correspondentes.

## 14. Próximo marco técnico

Com estes contratos fechados, o próximo marco documental é definir o modelo de dados canônico das entidades e dos arquivos de conteúdo. Em seguida, criar o projeto Godot vazio e implementar a infraestrutura mínima: bootstrap, sessão, Turn Manager, comando de teste, registro de eventos, snapshot/save e testes determinísticos. Só depois conectar a física e o combate.
