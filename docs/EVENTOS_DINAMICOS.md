# Eventos Dinâmicos e Crises Galácticas

> Documento de design do ASTRAL FRONT. Frequência, duração, intensidade, probabilidades e efeitos numéricos são provisórios e precisam ser testados. Eventos devem respeitar as regras físicas, econômicas, diplomáticas e de combate dos demais documentos.

## 1. Objetivo

Eventos dinâmicos fazem a galáxia parecer um ambiente em transformação. Eles criam problemas, oportunidades e mudanças de contexto que exigem adaptação dos jogadores e das facções controladas pela IA.

Um evento não deve existir apenas para surpreender ou punir. Deve possuir causa ou contexto, sinais observáveis, consequências coerentes e, sempre que possível, decisões que permitam reagir.

O sistema deve:
- gerar variedade entre partidas sem tornar os resultados injustos;
- criar oportunidades além de ameaças;
- conectar fenômenos astronômicos, planetários, econômicos, políticos e militares;
- permitir preparação, mitigação e recuperação;
- afetar facções de maneiras diferentes conforme localização e infraestrutura;
- evitar eventos repetitivos ou excessivamente destrutivos;
- funcionar em partidas competitivas, sandbox e campanha;
- permitir que eventos sejam desativados, ajustados ou roteirizados por cenário.

## 2. Princípios fundamentais

### 2.1 Causa, aviso e consequência

Todo evento relevante deve ter:
1. **Origem:** fenômeno físico, decisão política, atividade econômica, ação militar ou regra de cenário.
2. **Sinal:** informação que pode ser detectada, observada ou investigada.
3. **Janela de reação:** tempo ou oportunidade para preparar uma resposta, quando apropriado.
4. **Resolução:** efeito calculado pelas regras do jogo.
5. **Consequência:** mudança no ambiente, recursos, relações, rotas ou objetivos.

Eventos instantâneos podem existir, mas devem ser raros, proporcionais e adequados ao tipo de ocorrência. Catástrofes capazes de destruir colônias inteiras precisam de sinais prévios ou justificativa explícita do cenário.

### 2.2 Eventos não são punições arbitrárias

A dificuldade deve vir de decisões e circunstâncias, não de perdas aleatórias sem contrajogo. Uma tempestade estelar pode prejudicar sensores e redes elétricas, mas a facção pode investir em proteção, mudar rotas ou reduzir operações.

### 2.3 O mesmo universo, consequências diferentes

Um evento pode atingir várias facções, mas cada uma reage conforme localização, tecnologia, infraestrutura, doutrina e preparação. Uma tempestade pode interromper uma rota comercial de uma facção e criar uma oportunidade de mineração para outra.

### 2.4 Separar evento de regra permanente

Um evento temporário não deve alterar silenciosamente as regras básicas do jogo. Seus efeitos, duração e encerramento precisam ser registrados. Alterações permanentes só ocorrem quando o evento ou cenário as define claramente.

## 3. Estrutura de um evento

Cada evento utiliza uma ficha padronizada:

- identificador e nome;
- categoria;
- origem e condições de ativação;
- região ou corpos afetados;
- escala e intensidade;
- duração e etapas;
- sinais e nível de conhecimento;
- efeitos imediatos;
- efeitos persistentes;
- riscos e oportunidades;
- formas de preparação e resposta;
- regras de encerramento;
- impacto em objetivos e condições de vitória;
- comportamento esperado da IA;
- parâmetros de balanceamento.

A intensidade deve ter faixas legíveis, como baixa, moderada, alta e crítica, em vez de depender de números invisíveis.

## 4. Categorias de eventos

### 4.1 Eventos estelares e astronômicos

Afetam estrelas, sistemas inteiros, órbitas, radiação e condições de navegação.

**Atividade estelar elevada**
- Origem: aumento de atividade magnética ou emissão de partículas.
- Sinais: observações estelares, alertas de sensores e anomalias de radiação.
- Efeitos: interferência em sensores, comunicações e estruturas expostas; risco maior para unidades sem proteção.
- Respostas: abrigar unidades, desligar sistemas sensíveis, usar blindagem, mudar rotas ou aguardar.
- Oportunidades: coleta de dados científicos e estudo de fenômenos estelares.

**Tempestade de partículas**
- Origem: ejeção de material ou atividade estelar intensa.
- Efeitos: redução temporária de alcance ou confiabilidade de sensores, interferência em comunicações e maior consumo de sistemas protegidos.
- Contrajogo: previsão, proteção, redundância e rotas alternativas.
- Não deve remover unidades do mapa ou causar destruição automática sem um cenário especial.

**Instabilidade estelar**
- Origem: condição rara de uma estrela definida pelo cenário ou por simulação simplificada.
- Etapas: sinais iniciais, agravamento, janela de evacuação ou preparação e resolução.
- Efeitos possíveis: radiação, alteração de condições planetárias, perturbação orbital e perda de instalações desprotegidas.
- A supernova ou colapso estelar deve ser um evento excepcional, não uma ocorrência comum em partidas padrão.

**Supernova**
- Evento de campanha ou cenário especial, com preparação longa e consequências sistêmicas.
- Pode tornar regiões inabitáveis, destruir ou transformar corpos próximos, criar detritos e alterar rotas.
- Não simular cada fragmento individualmente. Utilizar zonas de perigo e resultados físicos simplificados.
- Pode gerar oportunidades de exploração de remanescentes, mas somente após a região tornar-se segura.

**Colapso em objeto compacto**
- Pode produzir estrela de nêutrons ou buraco negro conforme o cenário.
- Altera gravidade, órbitas e riscos de navegação na região.
- Deve seguir as regras de dinâmica orbital e não criar atração instantânea ilimitada.
- A aproximação de objetos e unidades deve ser comunicada por indicadores de risco.

**Anomalia gravitacional**
- Origem: corpo massivo, fenômeno raro ou instalação experimental.
- Efeitos: perturbação de trajetórias, alteração de rotas e risco de aproximação.
- Oportunidades: pesquisa, manobras especiais ou exploração.
- O evento não deve invalidar retroativamente trajetórias já resolvidas.

### 4.2 Eventos planetários e geológicos

Afetam superfície, atmosfera, recursos e instalações.

**Atividade vulcânica**
- Pode aumentar temperatura, liberar materiais, danificar estruturas expostas e alterar regiões construíveis.
- Pode também revelar depósitos ou tornar certos recursos mais acessíveis.
- Construções adaptadas e instalações de contenção reduzem consequências.

**Terremoto ou instabilidade tectônica**
- Pode danificar estruturas em regiões específicas, criar fissuras ou expor recursos.
- O risco depende da geologia e da localização das estruturas.
- Reforços e planejamento de construção reduzem perdas.

**Tempestade atmosférica**
- Afeta sensores, transporte atmosférico, estruturas expostas e operações de superfície.
- A intensidade depende da atmosfera e do perfil planetário.
- Abrigos e estruturas apropriadas oferecem proteção.

**Glaciação ou congelamento**
- Pode reduzir acesso a recursos superficiais, alterar condições de construção e exigir energia adicional.
- Em certos mundos, pode revelar depósitos ou facilitar extração especializada.

**Seca, perda de oceano ou mudança climática**
- Evento de longo prazo, mais apropriado para campanha e sobrevivência.
- Pode reduzir disponibilidade de água ou condições de habitabilidade, se esses sistemas existirem no cenário.
- Exige medidas de adaptação e pode alterar o valor estratégico do planeta.

**Impacto de meteoroide**
- Aproximação anunciada quando detectável.
- Pode criar cratera, danificar estruturas localizadas, gerar destroços ou revelar recursos.
- O tamanho e a composição definem o efeito.
- O jogador pode interceptar, desviar ou preparar a região, conforme tecnologia disponível.

### 4.3 Eventos orbitais e de corpos menores

Afetam trajetórias, rotas, cinturões e acesso a recursos.

**Aproximação de asteroide**
- Pode cruzar uma rota ou ameaçar uma região.
- Oferece oportunidade de mineração, captura ou desvio.
- A previsão depende de sensores e qualidade dos dados.

**Fragmentação de corpo menor**
- Pode criar detritos e novos alvos de mineração.
- A região fica temporariamente perigosa para navegação.
- Não representar cada fragmento como unidade física independente; usar zonas e grupos de detritos.

**Cometa ativo**
- Pode liberar gás e poeira, alterar visibilidade ou gerar recursos raros.
- Sua órbita cria uma janela temporária de exploração.
- Aproximações e riscos precisam ser exibidos no mapa.

**Perturbação orbital**
- Pode resultar de impacto, perda de massa estelar ou aproximação de corpo massivo.
- Altera trajetórias e pode ameaçar luas, satélites ou rotas.
- A resolução deve usar o modelo orbital simplificado do jogo, com limites claros.

**Cinturão instável**
- Aumenta risco de navegação e pode modificar acesso a recursos.
- Escolta, reconhecimento e rotas alternativas reduzem o risco.
- Não deve funcionar como barreira intransponível sem indicação no mapa.

### 4.4 Eventos econômicos e logísticos

Afetam produção, transporte, escassez e manutenção.

**Descoberta de depósito**
- Revela uma fonte de Metal ou Cristal em planeta, lua ou corpo menor.
- Pode iniciar disputa territorial ou corrida de mineração.
- O depósito possui quantidade e rendimento limitados, se o cenário assim definir.

**Esgotamento de depósito**
- Reduz a produção local ao longo do tempo.
- A facção precisa investir em novas fontes, comércio, reciclagem ou expansão.
- A interface deve indicar estimativa de reservas quando houver dados suficientes.

**Interrupção logística**
- Causada por bloqueio, desastre, perda de cargueiros ou instalação.
- Suspende entregas e pode gerar déficit em colônias dependentes.
- Rotas alternativas, escolta e estoques de segurança permitem resposta.

**Crise de manutenção**
- Surge quando uma facção mantém mais estruturas ou naves do que consegue sustentar.
- Não é uma punição aleatória: é consequência de déficit ou falha logística.
- Pode reduzir prontidão, produção ou eficiência até a recuperação.

**Oportunidade comercial**
- Uma região apresenta demanda temporária por um recurso ou capacidade.
- Facções podem lucrar com entregas e contratos.
- Não criar recursos ou créditos gratuitos; a recompensa vem de contratos, objetivos ou regras econômicas explícitas.

**Greve ou paralisação industrial**
- Expansão futura ligada a política interna e população.
- Deve ter causas identificáveis, como condições econômicas, segurança ou decisões administrativas.
- Não implementar antes de existir sistema interno capaz de sustentar o evento.

### 4.5 Eventos diplomáticos e políticos

Afetam relações, tratados, coalizões e legitimidade.

**Crise de fronteira**
- Duas facções reivindicam ou disputam uma região.
- Pode gerar negociações, mobilização militar, arbitragem ou guerra.
- A crise precisa registrar o território e as reivindicações envolvidas.

**Quebra de tratado**
- Ocorre quando uma facção viola uma cláusula verificável.
- Pode reduzir confiança, encerrar acordos e criar oportunidade de sanções ou coalizões.
- A consequência depende da gravidade e da prova disponível.

**Escândalo de espionagem**
- Evidências de operação clandestina são descobertas ou divulgadas.
- Pode provocar investigação, sanções, expulsão de agentes ou retaliação.
- Suspeita não equivale a autoria confirmada.

**Mudança de liderança**
- Evento de campanha ou política interna futura.
- Pode alterar doutrina, prioridades e acordos, sem apagar automaticamente o histórico da facção.
- A mudança deve ter causa narrativa ou política.

**Formação de coalizão**
- Facções se unem diante de ameaça ou oportunidade.
- Pode alterar equilíbrio de poder e objetivos diplomáticos.
- A coalizão precisa seguir as regras do documento de diplomacia.

**Conferência de paz**
- Pode surgir após guerra prolongada, mudança no equilíbrio ou objetivo alcançado.
- Permite propor cessar-fogo e termos.
- Não força aceitação: cada parte avalia os custos e benefícios.

### 4.6 Eventos militares e de segurança

Afetam frotas, instalações e conflitos.

**Desaparecimento de frota**
- Uma frota deixa de transmitir ou não chega ao destino.
- Pode resultar de anomalia, sabotagem, combate ou falha logística, conforme o cenário.
- A causa permanece desconhecida até investigação; não revelar automaticamente informação secreta.

**Alerta de mobilização**
- Sensores identificam concentração ou deslocamento de forças.
- Gera informação estimada, não certeza sobre intenção.
- Pode provocar reforço, negociação ou mobilização.

**Piratas ou forças independentes**
- Grupos neutros atacam rotas ou instalações vulneráveis.
- Podem ser combatidos, evitados, contratados ou negociados, conforme cenário.
- Devem ter escala compatível com a partida e não surgir como inimigo infinito.

**Motim ou deserção**
- Expansão futura que depende de moral, suprimento e política interna.
- Não deve ocorrer aleatoriamente sem sinais ou condições que o justifiquem.

**Armas experimentais fora de controle**
- Evento raro ligado a tecnologia avançada.
- Pode danificar instalações, criar zona perigosa ou exigir operação de contenção.
- O risco deve ser conhecido antes de desenvolver ou ativar a tecnologia, quando a causa for previsível.

### 4.7 Eventos de exploração e descoberta

Criam objetivos não militares e novas oportunidades.

**Sinal desconhecido**
- Detectado por sensores, sondas ou ruínas.
- Pode levar a descoberta científica, perigo, recurso ou contato com outra facção.
- O conteúdo só é revelado após investigação apropriada.

**Ruínas ou instalação abandonada**
- Pode conter dados, tecnologia, materiais ou armadilhas.
- Exige reconhecimento e operação de exploração.
- A recompensa não deve superar automaticamente o custo e o risco.

**Fenômeno raro**
- Uma anomalia, região de radiação ou estrutura natural oferece oportunidade científica.
- Pode ser explorada por tempo limitado.
- O resultado depende de tecnologia e preparação.

**Contato desconhecido**
- Pode revelar uma facção, entidade ou presença não identificada, se o universo do jogo incluir isso.
- Deve ser introduzido por cenário ou geração procedural coerente, não por aparição arbitrária.

## 5. Escala e duração

Eventos podem afetar diferentes escalas:

- **Local:** uma estrutura, frota, região ou depósito.
- **Planetária:** um planeta e suas instalações.
- **Orbital:** uma órbita, lua, cinturão ou conjunto de rotas.
- **Sistêmica:** vários corpos em torno de uma estrela.
- **Regional:** vários sistemas conectados.
- **Galáctica:** evento raro de campanha ou cenário especial.

Duração:
- instantâneo: resolve em uma atualização;
- breve: afeta poucos ciclos;
- prolongado: persiste por vários ciclos;
- faseado: evolui por etapas;
- permanente: altera o cenário até ser reparado ou transformado.

A duração deve ser definida na ficha do evento. Eventos prolongados precisam de indicadores de progresso e encerramento.

## 6. Geração e seleção de eventos

A seleção de eventos deve considerar:
- tipo e estabilidade do sistema;
- características físicas dos planetas;
- presença de luas, asteroides e cometas;
- atividade das facções;
- fase da partida;
- eventos recentes;
- intensidade desejada pelo modo;
- regras de cenário e semente procedural.

Não selecionar eventos apenas por sorteio uniforme. Um planeta sem atmosfera não deve receber tempestade atmosférica; uma estrela estável não deve entrar em colapso sem condição de cenário; um evento de população não deve ocorrer se não houver sistema populacional.

### 6.1 Orçamento de eventos

Cada partida possui um orçamento de intensidade. Eventos menores podem ocorrer com maior frequência; crises de grande escala são raras e precisam de espaço para reação.

O orçamento considera:
- quantidade de eventos ativos;
- gravidade acumulada;
- proximidade temporal entre crises;
- número de facções afetadas;
- capacidade atual de recuperação.

Evitar empilhar vários eventos críticos sobre a mesma facção sem uma regra de cenário que justifique a pressão.

### 6.2 Intervalo e repetição

O sistema deve manter histórico para evitar repetição excessiva do mesmo evento ou categoria. Eventos similares podem retornar, mas precisam variar em localização, intensidade, consequências ou oportunidade.

Um evento encerrado não deve ser reativado imediatamente apenas por sorteio. Usar intervalos de segurança e condições de recorrência.

## 7. Previsão, sensores e incerteza

A informação disponível depende da natureza do evento e dos recursos de observação.

Níveis de conhecimento:
- **não detectado:** nenhum aviso disponível;
- **indício:** sinais incompletos;
- **detectado:** ocorrência identificada;
- **estimado:** região, intensidade ou duração aproximadas;
- **confirmado:** parâmetros relevantes observados;
- **monitorado:** evolução acompanhada continuamente.

A falta de aviso só é aceitável para eventos realmente difíceis de detectar ou ações clandestinas. Eventos astronômicos de grande escala devem oferecer sinais observáveis, ainda que a previsão tenha margem de erro.

Sensores, sondas, laboratórios e tecnologia podem melhorar:
- antecedência;
- precisão;
- alcance;
- identificação da causa;
- estimativa de intensidade;
- previsão de trajetória.

A IA deve usar o mesmo nível de informação que estaria disponível a uma facção na mesma situação.

## 8. Resposta e mitigação

Respostas possíveis:
- reforçar estruturas;
- proteger sensores e redes;
- alterar rotas;
- retirar unidades;
- evacuar instalações;
- armazenar recursos;
- ativar escudos;
- construir infraestrutura de contenção;
- pesquisar tecnologia apropriada;
- negociar passagem e ajuda;
- interromper projetos;
- explorar uma oportunidade antes que desapareça.

Nem todo evento precisa ser evitável. O objetivo é permitir reduzir danos, preservar ativos ou obter algum benefício por preparação.

A resposta possui custo de oportunidade: recursos usados para prevenção não podem ser usados em expansão ou guerra.

## 9. Cadeias de eventos

Eventos podem criar consequências que geram novos eventos, desde que a cadeia seja causal e compreensível.

Exemplo: atividade estelar elevada → sensores degradados → perda de informação sobre uma rota → cargueiro atrasado → colônia entra em déficit → negociação emergencial com outra facção.

Outro exemplo: impacto de asteroide → depósito exposto → corrida de mineração → disputa territorial → crise diplomática → mobilização militar.

As cadeias devem ter limites:
- número máximo de etapas automáticas;
- possibilidade de interromper a cadeia;
- registro da causa original;
- prevenção de ciclos infinitos;
- efeitos proporcionais;
- oportunidade de resposta em cada etapa importante.

## 10. Eventos e IA

A IA deve:
- detectar eventos conforme seus sensores;
- distinguir fatos, estimativas e hipóteses;
- avaliar risco para seus ativos;
- reservar recursos para respostas prioritárias;
- evacuar ou proteger quando necessário;
- aproveitar oportunidades econômicas e científicas;
- negociar ajuda ou passagem;
- adaptar planos de guerra e expansão;
- evitar sacrificar ativos por eventos de baixo valor;
- reconhecer quando não há resposta economicamente viável.

As doutrinas influenciam prioridades. Uma facção científica pode explorar anomalias; uma industrial pode priorizar depósitos expostos; uma fortificada investe em proteção; uma mercantil pode oferecer transporte e suprimentos.

A personalidade influencia tolerância a risco, mas não muda as regras físicas ou dá conhecimento oculto.

## 11. Eventos em cada modo

### Duelo planetário
- poucos eventos;
- efeitos locais e previsíveis;
- possibilidade de desativar eventos em partidas competitivas;
- nenhum evento deve decidir o duelo sem contrajogo.

### Conquista orbital
- aproximação de asteroides;
- perturbações orbitais;
- interferência em sensores;
- oportunidades temporárias de controle e mineração.

### Guerra de sistemas
- eventos planetários, econômicos, diplomáticos e militares;
- crises logísticas;
- mudanças de rota;
- descobertas de recursos;
- eventos regionais raros.

### Sobrevivência cósmica
- eventos encadeados e ameaças progressivas;
- previsão e preparação como mecânicas centrais;
- evacuação, preservação e cooperação.

### Campanha
- eventos roteirizados e procedurais;
- consequências persistentes;
- crises ligadas à narrativa;
- escolhas que alteram missões futuras.

### Partida livre
- controles de frequência, categorias e intensidade;
- opção de eventos aleatórios, programados ou desativados;
- semente registrada para reproduzir a partida.

## 12. Eventos e multiplayer

Para partidas online:
- a seleção e resolução de eventos deve ser autoritativa e determinística;
- a semente e o estado do evento precisam ser sincronizados;
- eventos simultâneos devem ter ordem de resolução definida;
- nenhum cliente pode alterar localmente resultados;
- informações secretas só são enviadas aos participantes autorizados;
- o lobby mostra as regras e categorias de eventos habilitadas.

Eventos aleatórios competitivos devem usar sementes e regras conhecidas pela partida. Em modos ranqueados, recomenda-se eventos desativados ou calendário simétrico e público, salvo decisão explícita do formato.

## 13. Interface e comunicação

O jogador precisa visualizar:
- eventos ativos;
- categoria e escala;
- região afetada;
- origem conhecida;
- intensidade;
- duração ou etapas;
- nível de certeza;
- ativos ameaçados;
- respostas disponíveis;
- consequências previstas;
- histórico de eventos encerrados.

Alertas devem ser priorizados:
1. ameaça imediata a ativos ou condição de vitória;
2. evento que exige decisão dentro de uma janela curta;
3. oportunidade temporária relevante;
4. informação de contexto.

Evitar notificações repetidas a cada ciclo. Atualizar o mesmo alerta quando a situação mudar.

No mapa, usar zonas, trajetórias e indicadores simples. A visualização precisa continuar legível em telas pequenas e não pode depender apenas de cores.

## 14. Salvamento e reprodutibilidade

Cada evento ativo deve salvar:
- identificador;
- semente ou parâmetros de geração;
- origem;
- localização;
- etapa atual;
- intensidade;
- duração restante;
- efeitos já aplicados;
- participantes que detectaram;
- decisões tomadas;
- estado de resolução.

Isso permite carregar partidas sem duplicar efeitos ou resolver o mesmo evento novamente. A semente da partida e o histórico de eventos devem ser suficientes para reproduzir um problema durante depuração, respeitando informações ocultas.

## 15. Limites técnicos para Android

- Atualizar eventos por ciclo ou etapa, não a cada quadro.
- Usar zonas de efeito e grupos de detritos em vez de milhares de objetos físicos.
- Limitar eventos simultâneos ativos por sistema.
- Evitar cadeias recursivas sem limite.
- Reutilizar cálculos de sensores e trajetórias enquanto válidos.
- Separar efeitos visuais de regras de simulação.
- Permitir reduzir partículas, efeitos e animações sem alterar o resultado do jogo.
- Priorizar legibilidade e desempenho em aparelhos de entrada.

## 16. Plano de implementação

### P0 — Estrutura do sistema
- ficha padronizada de evento;
- histórico e estado ativo;
- ativação e encerramento;
- avisos básicos;
- salvamento sem duplicação.

### P1 — Eventos locais
- tempestade de partículas;
- impacto de meteoroide;
- atividade vulcânica;
- descoberta de depósito;
- interrupção logística.

### P2 — Eventos de sistema
- atividade estelar;
- anomalia gravitacional;
- aproximação de cometa ou asteroide;
- perturbação orbital;
- cadeia de eventos limitada.

### P3 — Eventos políticos e militares
- crise de fronteira;
- quebra de tratado;
- mobilização;
- piratas e forças independentes;
- conferência de paz.

### P4 — Eventos raros e campanhas
- instabilidade estelar;
- supernova e colapso;
- sobrevivência e evacuação;
- ruínas e descobertas especiais;
- eventos roteirizados e consequências persistentes.

### P5 — Ferramentas de cenário
- editor ou configuração de eventos;
- calendário;
- intensidade e frequência;
- categorias habilitadas;
- sementes reproduzíveis.

## 17. Critérios de aceitação

1. Todo evento relevante tem origem, efeito e encerramento definidos.
2. Eventos críticos oferecem sinais e oportunidade de resposta quando apropriado.
3. Os efeitos respeitam as características físicas dos corpos afetados.
4. Eventos não criam nem removem recursos sem regra explícita.
5. Eventos não causam cadeias infinitas.
6. O histórico permite entender por que uma crise aconteceu.
7. A IA reage apenas ao que detectou ou inferiu legitimamente.
8. Eventos podem ser desativados ou configurados por modo.
9. Partidas salvas não duplicam efeitos ao carregar.
10. Multiplayer resolve eventos de forma sincronizada e determinística.
11. Eventos não dominam a partida a ponto de anular estratégia.
12. A frequência de eventos não cria pressão impossível sem regra de cenário.

## 18. Decisões pendentes

A prototipagem precisa determinar:
- frequência média por categoria;
- orçamento de intensidade por partida;
- antecedência mínima para eventos críticos;
- quantidade máxima de eventos simultâneos;
- efeitos econômicos e físicos específicos;
- quais eventos são permitidos em modos competitivos;
- como eventos alteram condições de vitória;
- limites de simulação de detritos e zonas de perigo;
- quais cadeias são úteis e quais geram excesso de complexidade.

## 19. Relação com os demais documentos

- [Conceito Base](CONCEITO_BASE.md)
- [Física Planetária](FISICA_PLANETARIA.md)
- [Dinâmica Orbital e Corpos Menores](DINAMICA_ORBITAL_E_CORPOS_MENORES.md)
- [Economia e Progressão](ECONOMIA_E_PROGRESSAO.md)
- [Condições de Vitória e Modos de Jogo](CONDICOES_DE_VITORIA_E_MODOS.md)
- [Diplomacia, Espionagem e Política](DIPLOMACIA_ESPIONAGEM_E_POLITICA.md)
- [IA e Facções](IA_E_FACOES.md)
- [Sistema de Combate](SISTEMA_DE_COMBATE.md)

Este documento define a estrutura e o comportamento dos eventos. A Física Planetária e a Dinâmica Orbital definem os efeitos físicos válidos; Economia e Progressão define os efeitos sobre recursos e logística; Diplomacia define consequências políticas; Condições de Vitória define como os eventos podem alterar objetivos; IA e Facções define como cada adversário reage.


## Documento complementar: campanha e missões

A integração de eventos dinâmicos com briefings, objetivos, complicações e consequências persistentes da campanha está definida em [CAMPANHA_MISSOES_E_NARRATIVA.md](CAMPANHA_MISSOES_E_NARRATIVA.md). Este documento continua definindo a estrutura geral dos eventos.


## Documento complementar: geração procedural e simulação

A seleção contextual de eventos, o diretor de crises, as regras de elegibilidade e a integração com a simulação do universo estão especificados em [GERACAO_PROCEDURAL_E_SIMULACAO.md](GERACAO_PROCEDURAL_E_SIMULACAO.md). Este documento continua definindo os eventos, alertas, respostas e consequências.
