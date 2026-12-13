# ASTRAL FRONT — Schemas Formais e Resources Godot

> **Status:** especificação de implementação proposta. Traduz o Modelo de Dados Canônico em contratos tipados para Godot 4 e GDScript. Os exemplos são modelos de referência, não código já integrado ou testado. A versão exata do Godot será fixada quando o projeto executável for criado.

Este documento não reduz o escopo do jogo. Define a primeira base tipada para as entidades fundamentais e um padrão extensível para todos os demais sistemas.

## 1. Autoridade e objetivo

A ordem de autoridade é:
1. MODELO_DE_DADOS_CANONICO.md define conceitos, identidade, relações e semântica.
2. Este documento define schemas lógicos, tipos, obrigatoriedade, validação e mapeamento para Godot.
3. CONTRATOS_OPERACIONAIS.md define quando e por quais operações o estado pode mudar.
4. O código futuro implementa esses contratos; não pode redefinir silenciosamente suas regras.

Em caso de conflito, o Modelo de Dados Canônico prevalece para semântica e os Contratos Operacionais prevalecem para ordem de execução e mutação.

## 2. Regras de implementação

- Usar GDScript tipado.
- Usar Resource para definições e configurações de conteúdo reutilizáveis, tratadas como imutáveis durante uma partida.
- Usar classes de estado mutáveis para instâncias concretas da partida.
- Usar RefCounted para objetos de domínio que não precisem de ciclo de vida de Node.
- Não usar Node, NodePath, nome de cena ou índice de array como identidade persistente.
- Referenciar entidades por IDs, nunca por referências a nós.
- Não usar Dictionary sem validação como contrato principal de domínio.
- Não usar Variant para campos de domínio conhecidos.
- Não guardar dano, saldo, posição dinâmica ou progresso em Resource compartilhado.
- A UI consulta projeções e não altera diretamente o estado autoritativo.
- Dados derivados são reconstruíveis e não substituem a fonte de verdade.
- A movimentação física principal continua no simulador determinístico próprio, não no motor de física em tempo real da engine.

## 3. Convenções de tipos e unidades

| Conceito | Tipo lógico | Representação inicial |
|---|---|---|
| ID de definição | string namespaced | StringName |
| ID de instância | string única na partida | StringName |
| Versão de schema | inteiro positivo | int |
| Tick de simulação | inteiro não negativo | int de 64 bits quando necessário |
| Quantidade física | real finito | float validado |
| Vetor de mundo | UW | Vector2 |
| Ângulo interno | radianos | float |
| Estado enumerado | enum registrado | enum GDScript |
| Referência opcional | ID ou vazio | StringName vazio |
| Coleção | lista tipada | Array[T] |

Regras numéricas:
- Rejeitar NaN, infinito e valores fora dos limites declarados.
- Física usa UW, UM, UW/s, UW/s² e segundos simulados.
- Ângulos internos são radianos; graus são apenas apresentação.
- Tempo determinístico persistente usa ticks inteiros de 1/60 s.
- Probabilidades ficam no intervalo [0, 1].
- Precisão de recursos é definida por cada Resource de recurso.
- A política final de ponto flutuante ou quantização depende dos testes de determinismo entre dispositivos.

## 4. Definições e instâncias

### 4.1 Definições de conteúdo

São Resources sem estado particular de partida. Exemplos: StarDefinition, PlanetDefinition, ResourceDefinition, FactionArchetype, WeaponDefinition e StructureDefinition.

Campos comuns obrigatórios:
- definition_id: ID namespaced e único;
- schema_version: inteiro positivo;
- name_key: chave de localização;
- description_key: chave de localização;
- tags: lista de IDs registrados, sem duplicatas;
- campos específicos do tipo.

Referências a outras definições precisam existir no catálogo.

### 4.2 Instâncias de partida

São classes mutáveis do domínio. Campos comuns, quando aplicáveis:
- entity_id: ID único na partida;
- entity_type: tipo registrado;
- definition_id: referência à definição de origem;
- created_at_tick: tick não negativo;
- lifecycle_state: estado permitido pelo tipo;
- owner_faction_id: ID de facção ou vazio;
- custom_data_version: versão explícita para extensões específicas.

Não criar uma superclasse universal com dezenas de campos opcionais. Usar tipos-base pequenos e composição por componentes.

## 5. Schemas fundamentais

### 5.1 Estrela — definição

Tipo Resource: StarDefinition.

| Campo | Tipo | Obrigatório | Regra |
|---|---|---:|---|
| definition_id | ID | Sim | Namespace star.* |
| schema_version | int | Sim | >= 1 |
| name_key | StringName | Sim | Chave válida |
| spectral_class | enum | Sim | Classe registrada |
| base_mass_um | float | Sim | Finito e > 0 |
| base_radius_uw | float | Sim | Finito e > 0 |
| base_temperature_k | float | Sim | Finito e > 0 |
| base_luminosity | float | Sim | Finito e >= 0 |
| activity_profile_id | ID | Não | Deve existir quando preenchido |

### 5.2 Estrela — instância

Tipo de estado: StarState.

| Campo | Tipo | Obrigatório | Regra |
|---|---|---:|---|
| entity_id | ID | Sim | Único |
| definition_id | ID | Sim | StarDefinition existente |
| system_id | ID | Sim | Sistema existente |
| mass_um | float | Sim | > 0 |
| radius_uw | float | Sim | > 0 |
| temperature_k | float | Sim | > 0 |
| luminosity | float | Sim | >= 0 |
| position_uw | Vector2 | Sim | Componentes finitos |
| rotation_state | componente | Não | Se rotação for simulada |

Gravidade superficial e outros valores calculados são derivados.

### 5.3 Planeta — definição

Tipo Resource: PlanetDefinition.

| Campo | Tipo | Obrigatório | Regra |
|---|---|---:|---|
| definition_id | ID | Sim | Namespace planet.* |
| schema_version | int | Sim | >= 1 |
| name_key | StringName | Sim | Chave válida |
| base_mass_um | float | Sim | > 0 |
| base_radius_uw | float | Sim | > 0 |
| composition_profile_id | ID | Sim | Perfil existente |
| atmosphere_profile_id | ID | Não | Ausência permitida |
| surface_profile_id | ID | Sim | Perfil existente |
| resource_profile_id | ID | Não | Perfil de recursos naturais |
| rotation_period_ticks | int | Não | > 0 quando presente |
| tags | Array[StringName] | Não | Sem duplicatas |

A geração procedural pode criar overrides de instância dentro dos limites do perfil e da versão do gerador.

### 5.4 Planeta — instância

Tipo de estado: PlanetState, composto por componentes.

| Campo | Tipo | Obrigatório | Regra |
|---|---|---:|---|
| entity_id | ID | Sim | Único |
| definition_id | ID | Sim | PlanetDefinition existente |
| system_id | ID | Sim | Sistema existente |
| orbit_id | ID | Sim | Órbita existente vinculada ao planeta |
| mass_um | float | Sim | > 0 |
| radius_uw | float | Sim | > 0 |
| composition_profile_id | ID | Sim | Perfil válido |
| atmosphere_state | componente | Não | Compatível com perfil |
| surface_state | componente | Sim | Estado físico da superfície |
| natural_resource_state | componente | Não | Depósitos e recursos |
| colony_state | componente | Não | Apenas quando colonizado |
| position_uw | Vector2 | Derivado | Calculada no tick atual |

Temperatura, pressão, gravidade e fase orbital devem ter fonte autoritativa definida pelo módulo responsável. Não manter cópias divergentes em planeta, UI e sistema orbital.

### 5.5 Órbita

Tipos sugeridos: OrbitModelDefinition (Resource) e OrbitState (instância).

| Campo | Tipo | Obrigatório | Regra |
|---|---|---:|---|
| entity_id | ID | Sim | Único |
| orbit_model | enum | Sim | Modelo implementado |
| parent_body_id | ID | Sim | Corpo central existente |
| orbiter_body_id | ID | Sim | Corpo orbitante existente |
| semi_major_axis_uw | float | Sim | > 0 |
| eccentricity | float | Sim | 0 <= e < 1 para elipse fechada |
| inclination_rad | float | Sim | Finito |
| ascending_node_rad | float | Sim | Finito |
| argument_of_periapsis_rad | float | Sim | Finito |
| mean_anomaly_at_epoch_rad | float | Sim | Finito |
| epoch_tick | int | Sim | >= 0 |
| period_ticks | int | Condicional | > 0 para modelo periódico |

Invariantes:
- Um corpo não pode orbitar a si mesmo.
- A relação pai-filho não pode formar ciclos.
- Um corpo tem no máximo uma órbita primária ativa.
- Os parâmetros devem permitir calcular posição e velocidade em qualquer tick válido.
- Posição e velocidade são derivadas, não uma segunda fonte de verdade.
- A primeira implementação mantém órbitas planetárias analíticas; não introduzir N-body entre planetas implicitamente.

### 5.6 Sistema estelar

Tipo de estado: StarSystemState.

| Campo | Tipo | Obrigatório | Regra |
|---|---|---:|---|
| entity_id | ID | Sim | Único |
| galaxy_id | ID | Sim | Galáxia existente |
| star_id | ID | Sim | Estrela pertencente ao sistema |
| body_ids | Array[ID] | Sim | Sem duplicatas |
| system_seed | int ou string | Sim | Seed estável |
| discovery_state | enum | Sim | Estado registrado |
| map_position | Vector2 | Sim | Coordenada galáctica |

As relações de pertencimento precisam concordar nos índices validados. A estrela principal não pode aparecer duplicada como entidade.

### 5.7 Facção

Tipos: FactionArchetype (Resource) e FactionState (instância).

Definição:
- definition_id, schema_version e name_key;
- doctrine_id;
- personality_profile_id;
- starting_policy_id opcional;
- tags.

Instância:
- entity_id e definition_id;
- participant_id opcional;
- research_state_id;
- diplomatic_state_id;
- ai_state_id opcional;
- lifecycle_state.

A lista de ativos controlados deve ter uma única fonte autoritativa; índices reversos são reconstruíveis. Uma facção não pode ser controlada simultaneamente por jogador e IA no mesmo escopo.

### 5.8 Participante

Tipo de estado: ParticipantState.

Campos:
- entity_id;
- participant_kind: human, local_ai ou tipo futuro registrado;
- faction_id;
- turn_order_index;
- is_active;
- is_eliminated;
- control_profile_id quando aplicável.

Invariantes:
- Cada participante controla a facção indicada conforme as regras do modo.
- Índice de turno é único entre participantes ativos.
- Participante eliminado não recebe novo turno.
- Multiplayer remoto é uma extensão futura, não requisito inicial.

### 5.9 Recursos e carteira

Tipos: ResourceDefinition (Resource), ResourceAmount e ResourceWalletState.

ResourceDefinition:
- definition_id;
- schema_version;
- name_key;
- unit_kind;
- precision_digits;
- is_stockpilable;
- tags.

ResourceWalletState:
- entity_id;
- holder_entity_id;
- balances indexado por ID de recurso;
- capacity_by_resource opcional;
- revision.

Invariantes:
- Saldo não pode ser negativo, salvo dívida explicitamente definida pelo modo.
- Recurso desconhecido ou precisão inválida é erro.
- Toda alteração de saldo gera registro no ledger econômico.
- Ledger é trilha de auditoria; saldo atual é estado autoritativo e deve ser consistente com os lançamentos aplicáveis.

## 6. Componentes de domínio

| Componente | Responsabilidade | Módulo proprietário |
|---|---|---|
| OrbitComponent | Relação e parâmetros orbitais | Orbital Simulation |
| PhysicalProperties | Massa, raio e composição | World/Physics |
| AtmosphereState | Pressão, composição e temperatura | Planetary Physics |
| SurfaceState | Terreno, biomas e dano ambiental | Planetary Physics |
| NaturalResourcesState | Depósitos e extração | Economy |
| ColonyState | População, controle e desenvolvimento | Colonization |
| WalletState | Saldos e capacidade | Economy |
| ConstructionQueue | Construções pendentes | Construction |
| ResearchState | Progresso e desbloqueios | Research |
| CombatState | Núcleo, escudo, dano e cooldowns | Combat |
| FleetMembership | Associação de naves a frotas | Fleets |
| OrderQueue | Ordens persistentes | Application/Domain |
| PerceptionState | Conhecimento observado pela IA | Factions & AI |

Cada componente tem um único módulo proprietário para mutação. Os demais consultam sua API pública.

## 7. Organização proposta no Godot

Estrutura inicial:

- res://data/definitions/stars/
- res://data/definitions/planets/
- res://data/definitions/resources/
- res://data/definitions/factions/
- res://data/profiles/atmospheres/
- res://data/profiles/surfaces/
- res://data/profiles/compositions/
- res://data/catalogs/content_manifest.tres
- res://scripts/core/validation/
- res://scripts/core/serialization/
- res://scripts/domain/world/
- res://scripts/domain/factions/
- res://scripts/domain/economy/
- res://scripts/domain/combat/
- res://scripts/application/
- res://scripts/infrastructure/
- res://scripts/presentation/
- res://tests/unit/
- res://tests/integration/
- res://tests/fixtures/

Caminhos são organização, não identidade. Mover um arquivo não pode alterar seu ID lógico nem quebrar saves.

### 7.1 Resources iniciais

| Classe | Base | Finalidade |
|---|---|---|
| StarDefinition | Resource | Parâmetros-base de estrela |
| PlanetDefinition | Resource | Parâmetros-base de planeta |
| OrbitModelDefinition | Resource | Modelo orbital |
| ResourceDefinition | Resource | Unidade e precisão do recurso |
| FactionArchetype | Resource | Doutrina e perfil-base |
| ContentManifest | Resource | Catálogo, versões e dependências |
| GenerationConfig | Resource | Parâmetros de geração procedural |

### 7.2 Classes de estado iniciais

| Classe | Base sugerida | Finalidade |
|---|---|---|
| GalaxyState | RefCounted | Seed e sistemas |
| StarSystemState | RefCounted | Estrela e corpos |
| StarState | RefCounted | Estado da estrela |
| PlanetState | RefCounted | Planeta e componentes |
| OrbitState | RefCounted | Associação orbital |
| FactionState | RefCounted | Controle e estado político |
| ParticipantState | RefCounted | Participante e turno |
| ResourceWalletState | RefCounted | Saldos |

Nós de cena podem apresentar entidades, mas não são as próprias entidades.

## 8. Contrato de validação

Criar validadores puros e explícitos, com APIs lógicas equivalentes a:
- validate_definition(resource, catalog);
- validate_entity(state, world_index);
- validate_world(world_state, catalog);
- validate_command(command, match_state);
- validate_save(snapshot, content_manifest).

Cada resultado contém:
- is_valid;
- lista ordenada de ValidationIssue;
- code estável;
- severity: error ou warning;
- path do campo lógico;
- message_key para apresentação;
- contexto técnico para logs.

Erros de lógica não podem depender de texto livre. A ordem das issues deve ser determinística.

Classes de validação:
1. Estrutural: campos, tipos e versões.
2. Numérica: finitude, limites, precisão e unidades.
3. Referencial: IDs existentes.
4. Relacional: cardinalidade, pertencimento, ciclos e exclusividade.
5. Semântica: combinações permitidas pelo domínio.
6. Compatibilidade: versões de schema, conteúdo e save.
7. Operacional: fase, autoridade, custos e orçamento de comandos.

Definição inválida bloqueia o carregamento do pacote. Instância inválida bloqueia a criação/carregamento da partida ou aciona recuperação explícita. Nunca corrigir silenciosamente referência quebrada.

## 9. Serialização e save

Envelope mínimo:
- save_format_version;
- schema_version;
- game_rules_version;
- content_manifest_hash;
- generator_version;
- simulation_version;
- match_id;
- state_revision;
- simulation_tick;
- rng_state;
- world_state;
- participants;
- event_queue e demais dados necessários para retomar em ponto seguro.

Regras:
- Não serializar nós, sinais ou referências de cena como estado de domínio.
- Serializar IDs e valores primitivos/estruturados com schema explícito.
- Resolver Resources pelo ID e manifest; não duplicar conteúdo em cada instância.
- Reconstruir dados derivados.
- Preservar projéteis ativos, ordens, temporizadores, eventos e RNG quando exigidos pelo ponto de save.
- Validar checksum, versões, IDs e relações antes de substituir o estado ativo.
- Migrações são sequenciais, explícitas e testadas.
- Campos desconhecidos não podem ser descartados silenciosamente.
- Falha de migração mantém o snapshot original intacto.

## 10. Catálogo e carregamento

O carregador deve:
1. Ler manifest e verificar versão/hash.
2. Carregar Resources registrados.
3. Validar unicidade dos IDs.
4. Validar tipos, campos e limites.
5. Resolver referências cruzadas.
6. Verificar dependências e compatibilidade.
7. Construir índices por ID.
8. Expor catálogo somente leitura.
9. Recusar início da partida se houver erro bloqueante.

Não depender de varredura de diretório em cada consulta. Construir índices uma vez e consultá-los por ID.

## 11. Conteúdo mínimo de referência

A primeira fatia jogável precisa de dados reais suficientes para testar infraestrutura:
- uma definição de estrela;
- duas definições ou perfis de planeta;
- um modelo orbital circular;
- facção humana e facção local de IA;
- um participante por facção;
- quatro recursos: Energia, Metal, Cristal e Dados científicos;
- um canhão cinético;
- perfis físicos e de combate mínimos.

Esse conjunto é apenas fixture da primeira fatia, não limite do catálogo final.

## 12. Testes de aceitação

Antes de conectar schemas à simulação, provar que:
1. IDs duplicados são rejeitados.
2. Referências inexistentes são rejeitadas.
3. NaN, infinito e valores fora de limites são rejeitados.
4. Órbitas cíclicas, com pai inexistente ou período inválido são rejeitadas.
5. Instância não altera Resource compartilhado.
6. Índices derivados são reconstruíveis.
7. A mesma entrada gera o mesmo catálogo lógico.
8. Serializar/desserializar preserva estado autoritativo.
9. Migrações são testadas ou falham sem corromper o original.
10. Validação produz códigos e ordem de issues determinísticos.
11. Controle de facção respeita exclusividade do modo.
12. A primeira partida pode ser montada sem cenas ou UI.

## 13. Ordem de implementação

A ordem reduz dependências, não funcionalidades futuras.

**Etapa A — fundação**
1. Enums e aliases de IDs.
2. ValidationIssue, ValidationResult e validadores comuns.
3. ContentManifest e catálogo por ID.
4. Resources de estrela, planeta, órbita, facção e recurso.

**Etapa B — estado do universo**
5. GalaxyState, StarSystemState, StarState, PlanetState e OrbitState.
6. FactionState e ParticipantState.
7. Índices relacionais e invariantes do mundo.

**Etapa C — persistência**
8. DTOs de serialização separados dos objetos internos.
9. Save envelope, validação e checksum.
10. Testes de migração e recuperação.

**Etapa D — primeira fatia integrada**
11. Construir cenário mínimo por dados.
12. Executar órbitas determinísticas.
13. Integrar projétil, trajetória, colisão, dano e turnos.
14. Validar sem depender da interface.

Depois da fundação, os mesmos padrões se estendem a estruturas, economia, naves, frotas, pesquisa, diplomacia, IA, eventos, campanha, exploração e geração procedural.

## 14. Critério de conclusão deste marco documental

Este marco está concluído quando os schemas fundamentais estão definidos; definição e instância estão separadas; Resources e classes de estado estão mapeados; validação, serialização e catálogo têm contratos explícitos; testes estão enumerados; README e arquitetura apontam para este documento.

**Conclusão de implementação:** ainda não aplicável. Este documento não cria Resources, classes GDScript, validadores, cenas ou projeto Godot. A etapa seguinte é criar o projeto executável e implementar a fundação tipada com testes.
