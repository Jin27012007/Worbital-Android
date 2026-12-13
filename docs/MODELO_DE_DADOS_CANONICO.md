# ASTRAL FRONT — Modelo de Dados Canônico

> Contrato canônico para representar conteúdo, entidades, relações e estado de partida. **Status: modelo-base consolidado para orientar a implementação e os schemas iniciais.** Ainda não existe código executável.
>
> Este documento não reduz o escopo do jogo. Define uma linguagem de dados comum para que física, combate, economia, exploração, IA, diplomacia, campanha e demais módulos usem as mesmas entidades e referências.

## 1. Objetivos e regras fundamentais

O modelo deve:

1. Dar identidade estável a toda entidade persistente.
2. Separar definições de conteúdo, instâncias de partida e estado transitório.
3. Evitar duplicação de atributos e fontes concorrentes de verdade.
4. Representar relações por IDs, nunca por referências a nós da cena ou posições em arrays.
5. Ser serializável, validável, versionável e adequado a geração procedural.
6. Permitir que sistemas consultem dados sem depender da apresentação.
7. Suportar conteúdo criado manualmente e conteúdo gerado por seed.
8. Permitir extensão por módulos sem quebrar saves antigos.
9. Manter unidades físicas e econômicas explícitas.
10. Permitir testes de schema e integridade antes de iniciar uma partida.

## 2. Três categorias de dados

### 2.1 Definições de conteúdo

Descrevem um tipo reutilizável, não uma ocorrência concreta.

Exemplos:
- definição de planeta;
- classe de estrela;
- tipo de recurso;
- estrutura;
- arma;
- classe de nave;
- tecnologia;
- facção;
- evento;
- cenário;
- regra de modo.

Definições são tratadas como imutáveis durante uma partida. Um planeta danificado não altera a definição do tipo de planeta. Definições podem ser arquivos Godot Resource, com IDs estáveis e validação de conteúdo.

### 2.2 Instâncias de partida

Representam entidades concretas criadas para uma partida.

Exemplos:
- o planeta específico localizado em um sistema;
- a nave pertencente a uma facção;
- a estrutura construída em um slot;
- o tratado firmado entre duas facções;
- o projétil atualmente em voo.

Cada instância possui ID único, referência à definição quando aplicável e relações com outras instâncias.

### 2.3 Estado transitório e derivado

Estado transitório existe durante uma resolução, mas não necessariamente representa uma entidade persistente: contexto de validação, candidatos de IA, prévia de mira, buffers de renderização e resultados intermediários de cálculo.

Estado derivado é reconstruível: gravidade superficial, totais de relatórios, indicadores de HUD, trajetória de prévia, distância orbital calculada e caches.

Não salvar estado derivado como fonte autoritativa. Estado transitório só entra no save se for indispensável para retomar uma operação em andamento; os contratos operacionais preferem salvar em pontos seguros.

## 3. Convenções globais

### 3.1 IDs e namespaces

IDs são strings estáveis, únicas e não localizadas.

Convenção para definições:
- `planet.terrestrial.standard`
- `star.main_sequence.yellow`
- `resource.metal`
- `structure.basic_reactor`
- `weapon.kinetic_cannon`
- `ship.orbital_frigate`
- `technology.ballistics.advanced_trajectory`
- `faction.archetype.expansionist`

Convenção para instâncias:
- IDs únicos no escopo da partida, como `ent_000001`;
- IDs gerados proceduralmente podem usar namespace determinístico e índice estável;
- o método de geração deve evitar colisões e não pode depender da ordem incidental de iteração.

Regras:
- ID não é nome exibido.
- ID não muda com tradução, balanceamento ou renomeação visual.
- IDs removidos não devem ser reutilizados em conteúdo novo.
- referências quebradas são erro de validação, não motivo para escolher outra entidade por aproximação.
- arrays podem ordenar entidades para apresentação, mas índices nunca são identidade.

### 3.2 Convenção de nomes e localização

Cada definição com texto visível possui chaves de localização, como `name_key`, `description_key` e, quando necessário, `lore_key`. O texto traduzido fica em catálogo de localização separado.

Nomes procedurais de planetas, estrelas, facções e personagens podem ser armazenados como dados da instância, com idioma e origem de geração identificáveis. O nome não substitui o ID.

### 3.3 Tipos numéricos e unidades

- Física: UW, UM, segundos simulados, UW/s, UW/s² e radianos, conforme especificações técnicas centrais.
- Interface: pode exibir graus, unidades aproximadas e formatos localizados; nunca alimentar a simulação com valores convertidos de UI.
- Recursos: usar valores numéricos com precisão definida por tipo de recurso. Recursos discretos como unidades de munição são inteiros; Energia, Metal, Cristal e Dados científicos podem aceitar frações somente se o balanceamento justificar e a precisão for centralizada.
- Contagens, slots, turnos, ticks e quantidades indivisíveis são inteiros.
- Probabilidades são valores normalizados no intervalo [0, 1].
- Duração de simulação é armazenada em ticks inteiros de 1/60 s sempre que fizer parte da simulação determinística.
- Não misturar graus com radianos, pixels com UW, nem segundos reais com ticks simulados.
- Na serialização, números devem usar representação canônica validada; não depender de texto localizado, separador decimal regional ou notação ambígua.

A escolha de ponto flutuante, ponto fixo ou quantização para cada campo físico será implementada e validada por testes determinísticos. O modelo não promete equivalência bit a bit entre arquiteturas antes dessa comprovação.

### 3.4 Campos comuns de uma instância

Toda instância persistente deve possuir, conforme aplicável:

| Campo | Tipo | Uso |
|---|---|---|
| `id` | string | Identidade única |
| `entity_type` | enum/string registrada | Tipo canônico |
| `definition_id` | string opcional | Definição de conteúdo usada |
| `owner_faction_id` | string ou null | Proprietário atual |
| `created_at_tick` | inteiro | Tick de criação na simulação |
| `lifecycle_state` | enum | Estado: ativo, inativo, destruído, armazenado, removido etc. |
| `tags` | lista de IDs | Classificação adicional controlada |
| `custom_data` | objeto versionado opcional | Extensão específica validada |

Não repetir campos comuns em cada módulo com nomes e semânticas diferentes. Nem todo tipo usa todos os campos: propriedade não se aplica a uma estrela neutra, por exemplo.

## 4. Relações e composição

Relações são explícitas e usam IDs:

- Galáxia contém sistemas estelares.
- Sistema estelar contém uma estrela e corpos orbitais.
- Planeta pode conter luas e estruturas.
- Facção controla participantes, colônias, naves e ativos.
- Frota agrupa naves por composição e ordens.
- Tratado relaciona duas ou mais facções.
- Pesquisa desbloqueia definições de conteúdo.
- Missão referencia objetivos e entidades relevantes.
- Evento pode afetar entidades e agendar consequências.

Uma relação deve declarar sua cardinalidade e regras de integridade. Por exemplo, um planeta pertence a exatamente um sistema estelar; uma nave pode pertencer a no máximo uma frota operacional ao mesmo tempo; uma estrutura instalada ocupa exatamente um slot.

Não manter a mesma relação como listas independentes em dois objetos sem uma regra única de atualização. Quando a relação for bidirecional por conveniência, um lado é autoritativo e o outro é índice derivado reconstruível.

### 4.1 Composição em vez de herança profunda

Usar poucas classes-base e composição por componentes de domínio. Evitar árvores extensas como `Entity → CelestialBody → Planet → HabitablePlanet → IndustrialPlanet`.

Um planeta pode combinar componentes de:
- corpo celeste;
- órbita;
- propriedades físicas;
- atmosfera;
- superfície;
- recursos naturais;
- colonização;
- controle político;
- infraestrutura.

A presença de um componente é explícita. Um asteroide não precisa carregar campos de atmosfera, população ou pesquisa que não fazem sentido para ele.

## 5. Catálogo de definições de conteúdo

Cada pacote de conteúdo tem:
- `content_id`;
- `content_version`;
- `schema_version`;
- dependências de outros pacotes;
- lista de definições;
- hashes/checksums para validação;
- compatibilidade declarada com a versão de regras.

Categorias canônicas:

| Categoria | Exemplos | Conteúdo principal |
|---|---|---|
| Cosmologia | galáxia, sistema, estrela | regras de geração e propriedades |
| Corpos | planeta, lua, asteroide, cometa | composição, massa, raio, aparência-base |
| Recursos | Energia, Metal, Cristal, Dados científicos | unidade, armazenamento, usos |
| Estruturas | reator, mina, laboratório, radar | custo, slots, produção, requisitos |
| Armas | canhão, laser, míssil | parâmetros, custo, munição, comportamento |
| Naves | cargueiro, fragata, interceptor | casco, mobilidade, módulos, carga |
| Tecnologias | ramos e pesquisas | pré-requisitos, custo, desbloqueios |
| Facções | arquétipos, doutrinas, personalidades | preferências, relações iniciais, regras |
| Eventos | eventos e cadeias | gatilhos, escolhas, consequências |
| Missões | objetivos e campanhas | condições, recompensas, consequências |
| Modos | duelo, conquista, sobrevivência | participantes, regras e vitória |

Uma definição não pode apontar para um ID inexistente. O carregador valida dependências, tipos, valores, limites e referências antes de permitir iniciar a partida.

## 6. Modelo canônico do universo

### 6.1 Galáxia

A instância de galáxia contém:
- `id`;
- `seed`;
- `generator_version`;
- `generation_config_id`;
- `star_system_ids`;
- `discovery_state`;
- `created_at_tick`.

A galáxia não guarda cópias das entidades dos sistemas; guarda referências estáveis. A geração deve ser reproduzível pela seed e versão do gerador, mas o save também preserva o estado atual das entidades descobertas e alteradas.

### 6.2 Sistema estelar

Campos:
- `id`;
- `galaxy_id`;
- `star_id`;
- `body_ids`;
- `system_position` em coordenadas de mapa galáctico;
- `system_seed`;
- `system_state` e informações de descoberta.

Um sistema pode ter uma ou mais estrelas se o gerador e as regras do modo permitirem. A primeira configuração jogável pode restringir a uma estrela sem limitar o schema.

### 6.3 Estrela

Definição física:
- classe espectral;
- massa (UM);
- raio (UW);
- luminosidade/energia estelar em unidade de jogo definida;
- temperatura;
- idade e estágio evolutivo, quando modelados;
- propriedades de atividade e eventos.

Instância:
- `id`;
- `definition_id`;
- `system_id`;
- `mass`;
- `radius`;
- `temperature`;
- `luminosity`;
- `position`;
- `rotation_state), se a rotação for simulada;
- `activity_state).

Valores derivados, como gravidade superficial e zona de influência visual, não são duplicados como atributos autoritativos.

### 6.4 Corpo celeste genérico

Atributos comuns:
- massa e raio;
- posição e velocidade quando o modelo de movimento exigir;
- rotação e inclinação;
- estado físico;
- definição de composição;
- referência ao sistema;
- relação orbital opcional.

O tipo de corpo determina quais componentes são obrigatórios. Estrela, planeta, lua, asteroide, cometa, planetoide e estação orbital não devem ser forçados a compartilhar todos os campos.

### 6.5 Órbita

A órbita é uma entidade/componente separado do corpo.

Campos possíveis:
- `parent_body_id`;
- `orbit_model` (circular analítico, elíptico analítico ou outro modelo aprovado);
- `semi_major_axis` em UW;
- `eccentricity`;
- `inclination_rad`;
- `ascending_node_rad`;
- `argument_of_periapsis_rad`;
- `mean_anomaly_at_epoch_rad`;
- `epoch_tick`;
- `orbital_period_ticks) ou parâmetro equivalente;
- parâmetros adicionais exigidos pelo modelo.

Para órbita circular, armazenar raio orbital, fase inicial, velocidade angular/periodicidade e época. Posição e velocidade são derivadas analiticamente a partir do tempo autoritativo. Não armazenar simultaneamente posição orbital e elementos orbitais como duas fontes de verdade.

Órbitas controladas analiticamente continuam obedecendo ao contrato de dinâmica orbital. Se no futuro for introduzida perturbação N-body, será um novo modelo de órbita versionado, não uma alteração silenciosa do significado dos campos existentes.

### 6.6 Planeta

A instância de planeta referencia componentes:
- `celestial_body`;
- `orbit`, quando estiver em órbita;
- `physical_profile`;
- `atmosphere_profile), quando existir;
- `surface_profile`;
- `natural_resource_deposits`;
- `colonization_state);
- `ownership_state);
- `infrastructure_state).

Dados físicos:
- massa, raio, densidade derivada;
- gravidade superficial derivada;
- temperatura média e distribuição quando modelada;
- pressão atmosférica;
- composição e estado da superfície;
- água, gelo, oceanos e atividade geológica conforme o perfil;
- inclinação axial, rotação e estações quando simuladas;
- distância orbital e insolação derivadas da órbita e estrela.

Dados de jogo:
- núcleo e integridade, se aplicável ao modo;
- escudo e estado de recarga;
- slots e estruturas;
- recursos armazenados e produção;
- depósitos naturais e quantidade restante;
- população, colônias e controle;
- especialização/doutrina;
- estado ambiental, dano e modificadores temporários.

Não misturar perfil físico natural com infraestrutura construída. Terraformação pode alterar propriedades ambientais autoritativas ao longo do tempo, mas deve registrar processo, custo e histórico; não reescrever a definição original do planeta.

### 6.7 Corpos menores

Asteroides, cometas e planetoides usam o modelo genérico de corpo celeste com componentes específicos:
- forma aproximada;
- composição;
- massa e raio;
- órbita;
- depósitos minerais;
- atividade/coma para cometas, se aplicável;
- possibilidade de mineração, ocupação ou colisão.

Não criar uma classe de corpo menor com campos planetários vazios. Estações e estruturas artificiais em órbita são entidades construídas, não corpos naturais.

## 7. Modelo canônico de facções e controle

### 7.1 Facção

A instância de facção contém:
- `id`;
- `definition_id` ou arquétipo;
- `display_name`;
- `color_id` ou paleta de apresentação;
- `leader_id), quando aplicável;
- `doctrine_ids`;
- `personality_profile_id`;
- `controlled_colony_ids`;
- `fleet_ids);
- `known_entity_ids);
- `diplomatic_state`;
- `research_state);
- `elimination_state).

A lista de ativos controlados pode ser um índice derivado das relações de propriedade. A fonte autoritativa da propriedade deve ser definida pelo tipo de ativo e não duplicada sem sincronização.

### 7.2 Participante

Participante é a entidade que recebe turnos ou controla uma facção:
- `id`;
- `faction_id);
- `controller_type` (human, local_ai, remote_controller quando suportado);
- `seat_order`;
- `active_state);
- `difficulty_profile_id), se IA;
- `input_state) transitório, não salvo como regra do mundo.

Uma facção pode persistir mesmo quando um participante humano sai, conforme regras do modo. Participante e facção não são sinônimos.

### 7.3 Propriedade e controle

Distinguir:
- **proprietário:** facção que possui legalmente a entidade;
- **controlador:** facção que exerce controle operacional;
- **ocupante:** força que ocupa temporariamente;
- **aliado:** relação política, não propriedade.

Esses campos são independentes quando o sistema permitir ocupação, bloqueio, tutela, rebelião ou disputa. Não usar um único `owner_id` para representar todos esses estados.

## 8. Economia e infraestrutura

### 8.1 Definição de recurso

Cada recurso possui:
- `id`;
- `name_key`;
- `unit_kind` (discreto ou fracionário);
- `precision);
- `is_physical_stock);
- `storage_policy);
- `allowed_sources);
- `allowed_sinks).

Conjunto conceitual previsto:
- `resource.energy`;
- `resource.metal`;
- `resource.crystal`;
- `resource.science_data`.

Dados científicos são progresso/estoque tecnológico, não necessariamente matéria física. A definição pode impor regras de armazenamento diferentes das matérias-primas.

### 8.2 Carteira e ledger

Cada entidade econômica mantém saldo por ID de recurso. Alterações devem gerar lançamentos:
- `transaction_id`;
- `resource_id`;
- `amount);
- `source_entity_id);
- `destination_entity_id);
- `reason_code);
- `simulation_tick);
- `command_id) ou `event_id).

O ledger é diagnóstico e permite auditar produção, consumo, transferência, perda e custo. O saldo autoritativo é mantido pela carteira; o ledger não pode reaplicar lançamentos ao ser lido.

### 8.3 Estrutura

Definição de estrutura:
- slots e categorias compatíveis;
- custo por recurso;
- requisitos tecnológicos e de infraestrutura;
- produção/consumo/manutenção;
- efeitos e modificadores;
- integridade/casco quando a categoria admitir dano;
- limites de construção;
- tags funcionais.

Instância:
- `id`;
- `definition_id`;
- `planet_id) ou entidade hospedeira;
- `slot_id);
- `owner_faction_id);
- `lifecycle_state);
- `integrity), se aplicável;
- `operational_state);
- `cooldowns);
- `construction_progress), quando houver fila;
- `local_storage), se definido.

O slot é uma entidade/identificador pertencente ao hospedeiro. Não armazenar a mesma estrutura em dois slots.

### 8.4 Depósitos naturais

Um depósito tem:
- `id`;
- `resource_id);
- `body_id);
- `remaining_amount);
- `concentration);
- `depth);
- `accessibility);
- `extraction_modifiers).

O depósito natural não é saldo de inventário. Extração transfere quantidade do depósito para uma carteira, obedecendo capacidade, tempo, tecnologia e estrutura.

## 9. Combate, armas e projéteis

### 9.1 Definição de arma

Campos comuns:
- `id`;
- `weapon_category);
- `damage_profile_id);
- `range_limits);
- `energy_cost);
- `ammunition_definition_id), se houver;
- `cooldown_ticks);
- `fire_constraints);
- `projectile_definition_id) ou perfil de feixe;
- `targeting_rules);
- `technology_requirements);
- `counterplay_tags).

A definição contém parâmetros-base. Melhorias tecnológicas e modificadores de doutrina são aplicados por uma função central, produzindo parâmetros efetivos para a ação; não editar a definição compartilhada.

### 9.2 Perfil de dano

Dano é definido por tipos e regras:
- tipo de dano;
- quantidade-base;
- penetração;
- área/raio;
- efeitos secundários;
- interação com escudo, casco, blindagem e núcleo.

Não presumir que todo dano é um único número universal. O sistema de combate define como cada perfil interage com cada camada defensiva.

### 9.3 Projétil

Instância de projétil em voo:
- `id`;
- `definition_id);
- `owner_faction_id);
- `source_entity_id);
- `weapon_instance_id), quando aplicável;
- `position_uw);
- `velocity_uw_per_second);
- `spawn_tick);
- `age_ticks);
- `remaining_lifetime_ticks);
- `collision_state);
- `effective_parameters_snapshot);
- `random_stream_state), se dispersão explícita for usada.

Parâmetros efetivos precisam ser congelados no lançamento quando mudanças posteriores de tecnologia ou equipamento não devam alterar um projétil em voo. O contrato da arma declara quais valores são fotografados no disparo e quais efeitos são consultados dinamicamente.

Prévia de mira não é instância de projétil persistente: é resultado de consulta ao mesmo simulador com dados de entrada equivalentes.

## 10. Naves, frotas e logística

### 10.1 Nave

Definição de classe:
- casco máximo;
- escudo e defesa;
- mobilidade, aceleração e velocidade;
- sensores e assinatura;
- capacidade de carga;
- combustível/energia;
- slots de módulos;
- armamentos;
- custos de construção e manutenção;
- tags e requisitos.

Instância:
- `id`;
- `definition_id);
- `owner_faction_id);
- `controller_faction_id), quando diferente;
- `fleet_id) opcional;
- `position), `velocity) ou estado de rota;
- `hull_current);
- `shield_current);
- `module_instance_ids);
- `cargo_manifest);
- `fuel_current);
- `orders);
- `status).

### 10.2 Frota

Frota contém:
- `id`;
- `owner_faction_id);
- `ship_ids);
- `commander_id), quando houver;
- `formation_id);
- `current_order);
- `destination_id);
- `supply_state);
- `morale_or_cohesion), se o modo usar;
- `last_known_contact_state).

A composição real é a lista de naves individuais. Totais de casco, poder de fogo, carga e velocidade são derivados. Uma frota não duplica o estado das naves.

### 10.3 Ordens e rotas

Uma ordem possui ID, emissor, alvo/destino, tipo, parâmetros, tick de emissão, estado, prioridade e condição de cancelamento. Rotas são sequências de pontos/entidades ou segmentos calculados; ETA e risco são derivados do estado atual e das regras de viagem.

## 11. Pesquisa, IA e conhecimento

### 11.1 Tecnologia

Definição:
- `id`;
- `branch_id);
- `tier);
- `costs);
- `prerequisite_ids);
- `unlock_ids);
- `effects);
- `research_duration_ticks) ou regra de progresso por rodada;
- `exclusive_group_id), se houver.

Estado de pesquisa de uma facção:
- tecnologias concluídas;
- projetos ativos e progresso;
- laboratórios/fontes de pesquisa elegíveis;
- modificadores aplicados;
- histórico de conclusão.

Pesquisa concluída pertence à facção ou ao escopo definido pelo modo, não automaticamente a um planeta individual. Laboratórios são fontes de contribuição; a regra de escopo precisa ser única e explícita.

### 11.2 Conhecimento e percepção

Conhecimento é separado do mundo real:
- `observer_faction_id);
- `known_entity_id);
- `knowledge_level) (desconhecido, detectado, identificado, inspecionado);
- `last_observed_tick);
- `confidence);
- `known_fields);
- `source) (sensor, aliado, evento, missão).

A IA recebe uma projeção de conhecimento limitada, nunca a referência direta ao estado oculto do mundo. Informações estimadas guardam confiança e instante da observação.

### 11.3 Perfil de IA

Definições de IA incluem:
- doutrina estratégica;
- traços de personalidade;
- prioridades;
- tolerância a risco;
- preferências diplomáticas;
- critérios de construção/pesquisa;
- orçamento de busca por dificuldade;
- parâmetros de avaliação.

Estado da IA por partida:
- objetivos atuais;
- memória de decisões relevantes;
- hipóteses e estimativas;
- plano corrente;
- estado de RNG, se aplicável;
- dados necessários para continuar de forma reproduzível.

A IA não possui recursos, precisão ou informação privilegiados. Suas decisões resultam em comandos normais.

## 12. Diplomacia, eventos e campanha

### 12.1 Relação diplomática

Relação entre facções deve ter um único registro canônico por par não ordenado, salvo relações direcionais específicas. Campos possíveis:
- facção A e B;
- valor de relação;
- estado de guerra/paz;
- tratados ativos;
- confiança;
- tensão;
- histórico de incidentes;
- garantias e obrigações.

Tratado é entidade própria:
- participantes;
- cláusulas;
- data/tick de início e término;
- condições de violação;
- estado;
- consequências.

Espionagem é uma operação com agente, alvo, objetivo, custo, duração, risco, detecção e resultado. Não representar uma operação em andamento apenas como um booleano de “espionado”.

### 12.2 Evento

Definição de evento contém gatilhos, condições, escolhas e efeitos permitidos. Instância agendada contém:
- `id`;
- `event_definition_id);
- `scheduled_tick);
- `execution_phase);
- `priority);
- `target_entity_ids);
- `payload_snapshot);
- `status).

Efeitos de evento devem resultar em comandos internos validados ou transações de domínio tipadas. Eventos não recebem permissão para editar qualquer campo arbitrário.

### 12.3 Campanha e missão

Campanha:
- arcos;
- nós de missão;
- dependências;
- estado de progresso;
- decisões persistentes;
- consequências;
- finais possíveis.

Missão:
- `id);
- `definition_id);
- `objective_instance_ids);
- `participant_ids);
- `state);
- `start_tick);
- `deadline_tick), se houver;
- `reward_spec);
- `consequence_spec).

Objetivo:
- tipo;
- entidades relacionadas;
- condição de progresso;
- valor atual e alvo;
- estado;
- política de conclusão/falha.

## 13. Modos e condições de vitória

A definição de modo declara:
- participantes e equipes;
- entidades iniciais;
- condições de vitória habilitadas;
- condições de derrota/eliminação;
- limite de turnos/rodadas;
- regras de empate;
- ações permitidas;
- visibilidade de informações;
- parâmetros de cenário;
- regras especiais.

A instância da partida armazena o modo selecionado e seu estado corrente. A verificação de vitória consulta os dados do modo e os estados das entidades; não deve haver uma condição global fixa aplicada a todos os modos.

## 14. Estado canônico da partida

A raiz de uma partida deve conter referências e estado global:

- `match_id);
- `schema_version);
- `ruleset_version);
- `content_manifest);
- `mode_definition_id);
- `scenario_definition_id);
- `seed_root);
- `rng_stream_states);
- `simulation_clock);
- `turn_state);
- `state_revision);
- `next_event_sequence);
- `participants);
- `factions);
- `entity_registry);
- `scheduled_events);
- `objectives);
- `match_result);
- `diagnostic_checkpoint).

A raiz não deve conter cópias completas dos mesmos objetos em várias listas. O registro de entidades guarda instâncias por ID; coleções específicas são índices/relações validadas.

## 15. Exemplos de estruturas serializadas

Os exemplos abaixo são esquemáticos e ilustram nomes/relacionamentos. Não são ainda o schema final de implementação nem um formato de save compatível.

### 15.1 Definição de estrutura

```json
{
  "schema_version": 1,
  "definition_id": "structure.basic_reactor",
  "entity_type": "structure_definition",
  "name_key": "structure.basic_reactor.name",
  "slot_categories": ["planet_surface"],
  "costs": [
    {"resource_id": "resource.metal", "amount": 30}
  ],
  "production": [
    {"resource_id": "resource.energy", "amount_per_round": 8}
  ],
  "maintenance": [],
  "prerequisite_ids": [],
  "tags": ["economy", "power"]
}
```

### 15.2 Instância de planeta

```json
{
  "id": "ent_000021",
  "entity_type": "planet",
  "definition_id": "planet.terrestrial.standard",
  "system_id": "ent_000001",
  "orbit_id": "ent_000022",
  "owner_faction_id": "faction_player_01",
  "physical_state": {
    "mass_um": 1000.0,
    "radius_uw": 10.0,
    "temperature_k": 285.0,
    "atmospheric_pressure": 1.0
  },
  "combat_state": {
    "core_integrity": 100,
    "shield_integrity": 50,
    "last_damage_round": -1
  },
  "economy_state": {
    "balances": {
      "resource.energy": 20,
      "resource.metal": 50,
      "resource.crystal": 0,
      "resource.science_data": 0
    }
  },
  "structure_ids": []
}
```

### 15.3 Comando de construção

```json
{
  "schema_version": 1,
  "match_id": "match_0001",
  "command_id": "cmd_000045",
  "issuer_id": "participant_01",
  "expected_state_revision": 12,
  "turn_number": 7,
  "command_type": "construction.build",
  "payload": {
    "planet_id": "ent_000021",
    "structure_definition_id": "structure.basic_reactor",
    "slot_id": "slot_000003"
  }
}
```

Os envelopes de comando e evento são normatizados em CONTRATOS_OPERACIONAIS.md; os exemplos aqui não substituem aquele contrato.

## 16. Validação e invariantes

Antes de iniciar uma partida, validar:
- IDs únicos e namespaces válidos;
- todas as referências apontam para entidades/definições existentes;
- tipos e unidades compatíveis;
- massas, raios, durações, probabilidades e capacidades dentro dos limites;
- relações com cardinalidade correta;
- slots sem ocupação duplicada;
- uma nave não pertence simultaneamente a duas frotas;
- saldo de recurso respeita política de armazenamento e não fica negativo sem regra explícita;
- órbitas têm parâmetros válidos para o modelo escolhido;
- definições não contêm estado de instância;
- instâncias não sobrescrevem definições compartilhadas;
- conteúdo exige versões de schema compatíveis;
- regras do modo têm condições de vitória e desempate definidos.

Durante a partida, validar invariantes após transações em builds de desenvolvimento e em testes. Invariante violado interrompe a operação e gera diagnóstico; não aplicar correção silenciosa.

## 17. Extensão e compatibilidade

- Campos novos devem ter significado explícito e tipo definido.
- Campos obrigatórios novos exigem migração ou valor padrão versionado.
- Campos removidos não podem ser reutilizados com outro significado.
- Definições referenciadas por saves devem permanecer disponíveis ou possuir migração explícita.
- Pacotes de conteúdo declaram versão e dependências.
- Dados específicos de mods/conteúdo adicional ficam em namespace próprio e passam por validação.
- Não aceitar `custom_data` como local para armazenar qualquer coisa sem schema: extensões precisam declarar versão e validador.

## 18. Organização de arquivos de conteúdo

Estrutura prevista:

```text
res://
  data/
    manifest/
      core_content_manifest.tres
    definitions/
      cosmology/
      celestial_bodies/
      resources/
      structures/
      weapons/
      damage_profiles/
      ships/
      modules/
      technologies/
      factions/
      doctrines/
      personalities/
      events/
      missions/
      modes/
      scenarios/
    localization/
      pt_BR/
      en/
    balance/
      global_balance.tres
      combat_balance.tres
      economy_balance.tres
      simulation_balance.tres
```

Regras:
- definições organizadas por categoria;
- nomes de arquivo não substituem IDs internos;
- parâmetros de balanceamento centralizados;
- tradução fora das definições de domínio;
- manifest registra IDs, versões, dependências e checksum;
- assets visuais referenciados por ID/caminho de recurso controlado, sem incorporar caminho de cena ao estado do domínio.

## 19. Critérios de aceitação do modelo

O modelo estará pronto para implementação quando:
1. cada entidade dos sistemas planejados tiver categoria e identidade definida;
2. as relações principais forem verificáveis por IDs;
3. definição, instância e estado derivado estiverem separados;
4. os schemas puderem validar conteúdo antes de carregar uma partida;
5. a geração procedural puder criar instâncias válidas sem depender de cenas;
6. um snapshot puder serializar e restaurar entidades e relações;
7. novos campos puderem ser migrados sem quebrar saves;
8. módulos puderem consultar dados sem acessar a apresentação;
9. o estado de conhecimento da IA não expuser informação oculta;
10. exemplos e testes cobrirem as entidades essenciais.

## 20. Próximo marco

Com o modelo canônico documentado, o próximo passo é converter os contratos em schemas validados e em Resources tipados no Godot, começando por:
- IDs e registro de entidades;
- definições de conteúdo e manifest;
- sessão de partida;
- estrela, planeta e órbita;
- facção e participante;
- recursos e carteira;
- comando, evento e snapshot;
- validação de integridade e testes de serialização.

A implementação deve começar com esses contratos essenciais, mas o modelo já prevê os demais sistemas do escopo completo. Não iniciar cada módulo com formatos de dados próprios e incompatíveis.
