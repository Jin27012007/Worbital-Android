# Economia e Progressão

> Documento de design do ASTRAL FRONT. Custos, taxas, capacidades e durações numéricas são parâmetros provisórios para prototipagem, não valores finais de balanceamento.

## 1. Objetivos do sistema

A economia deve transformar recursos em escolhas estratégicas. O jogador precisa decidir entre crescer agora, preparar uma vantagem futura, proteger o que já possui ou assumir riscos para conquistar algo maior.

O sistema deve:
- sustentar partidas curtas e campanhas longas;
- permitir economias especializadas e economias equilibradas;
- criar custos reais para expansão, pesquisa, guerra e manutenção;
- tornar planetas diferentes economicamente relevantes;
- permitir comércio, bloqueio, escassez, recuperação e recuperação após derrotas;
- impedir crescimento ilimitado sem infraestrutura;
- oferecer informações claras sobre produção, consumo, reservas e previsões;
- funcionar para jogadores humanos e IA sob as mesmas regras.

A economia não deve ser um conjunto de barras que aumentam automaticamente. Cada recurso precisa ter origem, uso, gargalos e decisões associadas.

## 2. Recursos centrais

O escopo inicial mantém quatro recursos.

| Recurso | Função | Fontes principais | Usos principais |
|---|---|---|---|
| Energia | Sustenta sistemas ativos e operações | Reatores, geração planetária e instalações especiais | Armas, escudos, sensores, estruturas e operações |
| Metal | Base da indústria física | Minas, asteroides, planetoides, reciclagem e comércio | Construções, naves, reparos, munição e infraestrutura |
| Cristal | Material raro de alta tecnologia | Depósitos especiais, corpos ricos em cristal, objetivos e comércio | Tecnologias avançadas, módulos, armas especiais e estruturas avançadas |
| Dados científicos | Representa conhecimento acumulado | Laboratórios, pesquisa de campo, exploração e objetivos | Desbloqueios e desenvolvimento tecnológico |

Dados científicos não são uma matéria-prima física e não devem ser usados para pagar manutenção ou munição. São progresso de pesquisa. Energia, Metal e Cristal são recursos materiais.

Não haverá moeda premium na economia central. Uma moeda comercial adicional só deve ser considerada se um protótipo demonstrar uma necessidade real que os recursos existentes não resolvam.

## 3. Produção, consumo e armazenamento

### 3.1 Ciclo econômico

Em cada atualização econômica:
1. verificar estruturas operacionais, danos e bloqueios;
2. calcular produção bruta;
3. descontar manutenção e consumo obrigatório;
4. aplicar bônus e penalidades válidos;
5. atualizar armazenamento;
6. descartar excedentes apenas quando a capacidade estiver cheia;
7. atualizar previsões e alertas.

A ordem exata deve ser única e consistente para jogadores e IA. A interface mostra separadamente produção bruta, consumo, saldo e excedente perdido.

### 3.2 Capacidade

Energia, Metal e Cristal possuem limites de armazenamento. Depósitos, reatores e estruturas apropriadas aumentam a capacidade do recurso correspondente.

Dados científicos acumulam progresso e não ocupam armazenamento físico. Ainda assim, tecnologias e projetos podem ter pré-requisitos que limitam o ritmo de pesquisa.

Armazenamento cheio não deve interromper silenciosamente a produção. O jogo precisa avisar qual recurso está no limite e quanto seria desperdiçado na próxima atualização.

### 3.3 Consumo prioritário

Quando Energia é insuficiente, os sistemas devem seguir prioridades configuráveis:
1. suporte vital ou estabilidade essencial do planeta, se o cenário usar esse sistema;
2. defesa automática e proteção de estruturas críticas;
3. manutenção de sensores e logística essencial;
4. estruturas econômicas;
5. sistemas militares não essenciais.

O jogador pode alterar prioridades em instalações compatíveis. A falta de Energia deve produzir consequências previsíveis, não desligar estruturas aleatoriamente.

## 4. Planetas como economias diferentes

Planetas devem ter características econômicas próprias, derivadas de tamanho, composição, temperatura, atmosfera, gravidade, recursos e condições orbitais.

Características relevantes:
- potencial de geração energética;
- abundância e profundidade de depósitos metálicos;
- presença e concentração de Cristal;
- facilidade de construção;
- espaço ou número de locais apropriados para estruturas;
- custo de manutenção ambiental;
- risco geológico, orbital ou estelar;
- acessibilidade por rotas e naves.

Um planeta não deve ser simplesmente melhor em tudo. Um mundo rico em Metal pode ser pobre em Cristal; um mundo científico pode ter baixa produção industrial; um mundo energético pode ser difícil de colonizar.

### 4.1 Especialização planetária

A especialização representa a função econômica predominante de um planeta, não uma classe imutável.

| Perfil | Função | Benefício operacional | Custo ou vulnerabilidade |
|---|---|---|---|
| Industrial | Metal, manufatura e reparo | Maior capacidade de produção física | Exige energia e proteção |
| Energético | Geração e armazenamento | Sustenta sistemas e instalações | Pode depender de condições locais e reatores |
| Científico | Pesquisa e exploração | Produz Dados científicos com eficiência | Menor retorno imediato em recursos físicos |
| Militar | Construção e apoio de frotas | Facilita produção e manutenção militar | Consome recursos continuamente |
| Logístico | Armazenamento e transporte | Melhora distribuição e alcance operacional | É pouco eficiente sem rotas e atividade |
| Fortificado | Defesa e resistência | Protege centros econômicos e rotas | Ocupa recursos que poderiam expandir produção |

O jogador pode desenvolver um planeta em direção a outro perfil. A mudança exige tempo, construções e oportunidade perdida; não deve ser uma troca gratuita a cada turno.

### 4.2 Recursos locais e importados

A produção local é a base da autonomia planetária. Recursos transportados chegam por rotas e dependem de cargueiros, capacidade de carga, tempo e segurança.

Uma colônia isolada pode continuar produzindo o que possui localmente, mas não pode fabricar livremente tudo que depende de importações. A interface deve identificar estruturas paradas por falta de recurso, energia, pré-requisito ou rota.

## 5. Estruturas econômicas

As estruturas econômicas devem ter custo de construção, tempo, consumo, produção, capacidade, manutenção, requisitos e vulnerabilidade.

Categorias iniciais:
- Reator: gera e armazena Energia.
- Mina: extrai Metal de depósitos locais.
- Extrator de corpos menores: obtém recursos de asteroides ou planetoides acessíveis.
- Refinaria: melhora rendimento ou processa recursos quando a composição local permite.
- Depósito: aumenta armazenamento de Metal ou Cristal.
- Laboratório: gera Dados científicos.
- Centro logístico: organiza transporte, distribuição e suprimento.
- Estaleiro: constrói naves e possui fila e capacidade próprias.
- Oficina: realiza reparos e fabrica munição ou componentes.
- Defesa orbital: protege instalações e rotas.

A lista e os custos já apresentados no Conceito Base continuam sendo referência inicial. Este documento amplia as regras econômicas, mas não substitui a ficha individual de cada estrutura.

### 5.1 Filas e capacidade

Construções e produção militar utilizam filas. Cada instalação possui capacidade limitada e pode trabalhar em paralelo apenas quando a regra da estrutura permitir.

O jogador pode:
- adicionar projetos;
- reordenar a fila;
- pausar um projeto;
- cancelar um projeto;
- reservar recursos para uma ordem prioritária.

Ao cancelar, parte dos recursos pode ser recuperada conforme o estágio de construção. O valor exato deve ser informado antes da confirmação. Recursos já consumidos em etapas concluídas não retornam integralmente.

## 6. Manutenção e custo de escala

A expansão deve aumentar poder, mas também gerar obrigações.

Possíveis fontes de manutenção:
- naves e frotas;
- estruturas avançadas;
- instalações militares;
- colônias com infraestrutura incompleta;
- rotas logísticas ativas;
- sistemas de defesa e sensores de alto consumo.

A manutenção pode consumir Energia, Metal ou capacidade logística conforme o sistema. Evitar cobrar uma taxa genérica de tudo sem explicar o motivo.

Quando a facção não consegue pagar manutenção:
1. reservas são consumidas;
2. operações não essenciais podem ser reduzidas;
3. produção ou prontidão de unidades pode cair;
4. estruturas podem entrar em modo econômico;
5. unidades sem suprimento podem perder eficiência ou autonomia.

O jogo deve avisar antes de uma crise previsível. A falta de manutenção não deve destruir instantaneamente uma frota ou colônia sem oportunidade de reação.

## 7. Comércio, transferência e bloqueio

Comércio e transporte devem ser sistemas relacionados, mas distintos.

### 7.1 Transferência interna

Entre planetas da mesma facção, o jogador define origem, destino, recurso e quantidade. A transferência exige capacidade de transporte, rota e tempo.

Rotas podem ser:
- manuais, para uma entrega específica;
- recorrentes, com quantidade ou condição;
- prioritárias, para abastecer uma colônia ou frota;
- emergenciais, que desviam carga disponível.

A IA deve usar as mesmas regras e capacidades.

### 7.2 Comércio externo

O comércio entre facções pode permitir:
- compra e venda de recursos;
- troca direta de recursos;
- fornecimento recorrente;
- acordos de preço ou quantidade por período;
- troca por informações ou concessões, se o modo permitir.

O valor de troca deve considerar escassez, oferta, demanda, distância, risco e relações diplomáticas. Não é necessário simular um mercado complexo no primeiro protótipo.

### 7.3 Bloqueios e interrupções

Uma rota pode ser interrompida por:
- frota hostil;
- perda de cargueiros;
- instalação destruída;
- perigo orbital ou ambiental;
- falta de capacidade ou combustível, se implementado.

Bloqueio deve afetar entregas e abastecimento, não apagar instantaneamente os recursos armazenados no planeta.

## 8. Reciclagem, destroços e recuperação

A economia deve permitir recuperação parcial após perdas.

Fontes:
- desmontagem voluntária de estruturas;
- recuperação de destroços;
- salvamento de naves danificadas;
- reaproveitamento de instalações capturadas;
- extração de materiais de corpos destruídos, quando fizer sentido.

Recuperar deve exigir tempo, capacidade e segurança. Não deve devolver todos os recursos investidos nem tornar a destruição economicamente irrelevante.

Uma facção em desvantagem pode recuperar materiais e reconstruir gradualmente, mas não deve receber recursos gratuitos por estar perdendo.

## 9. Pesquisa e progressão tecnológica

A pesquisa abre novas possibilidades e especializações. Não deve ser apenas uma sequência de aumentos numéricos.

### 9.1 Ramos

Manter os quatro ramos definidos no conceito:
- Indústria: extração, refinamento, manufatura, depósitos e reciclagem.
- Energia: geração, armazenamento, condução, escudos e armas energéticas.
- Artilharia: armas, munições, alcance, controle de tiro e sistemas de bombardeio.
- Defesa e sensores: blindagem, interceptação, radar, detecção e proteção.

Mobilidade e logística podem aparecer como subáreas ou tecnologias distribuídas entre os ramos, sem exigir um quinto ramo antes do protótipo.

### 9.2 Níveis

| Nível | Papel | Característica |
|---|---|---|
| I — Básico | Fundamentos | Estruturas e sistemas essenciais |
| II — Desenvolvido | Especialização inicial | Melhorias e novas funções |
| III — Avançado | Vantagens estratégicas | Sistemas especializados e combinações |
| IV — Experimental | Alto impacto e risco | Tecnologias raras, caras e com contrajogo |

O nível IV não deve ser obrigatório para vencer. Deve oferecer opções poderosas, mas caras, especializadas e vulneráveis a contramedidas.

### 9.3 Laboratórios e ritmo de pesquisa

Laboratórios geram Dados científicos ao longo do tempo. A produção depende de operação, energia, condição do planeta e eventuais bônus.

Uma facção pode manter:
- uma pesquisa principal;
- projetos secundários limitados por instalações ou modo de jogo;
- pesquisa de campo por exploração e objetivos.

A quantidade de pesquisas simultâneas deve criar uma escolha real. Não deve ser possível pesquisar todos os ramos no ritmo máximo sem investimento relevante.

### 9.4 Pré-requisitos e escolhas

Tecnologias possuem pré-requisitos explícitos. O jogador deve visualizar:
- custo total;
- tempo estimado;
- tecnologias necessárias;
- instalações exigidas;
- efeitos e limitações;
- alternativas que serão adiadas.

Trocar de pesquisa não deve apagar todo o progresso sem aviso. O modelo de pausa e retomada é preferível para projetos normais; projetos experimentais podem exigir custos adicionais para retomada, se houver justificativa clara.

## 10. Progressão dentro de uma partida

A partida deve ter fases emergentes, não turnos rigidamente cronometrados.

### Abertura
- estabelecer geração e armazenamento;
- garantir produção básica de Metal;
- explorar informações próximas;
- decidir primeira especialização;
- evitar investir em estruturas que não serão sustentadas.

### Desenvolvimento
- ampliar produção e pesquisa;
- colonizar ou fortificar;
- criar rotas;
- escolher uma doutrina militar;
- identificar recursos estratégicos e rivais.

### Especialização
- investir em tecnologias e frotas com funções claras;
- desenvolver centros industriais, científicos ou militares;
- controlar rotas e posições importantes;
- responder às escolhas dos rivais.

### Fase decisiva
- converter vantagens acumuladas em objetivos;
- sustentar ofensivas e defesas;
- administrar perdas e manutenção;
- negociar, conquistar ou assegurar condições de vitória.

Uma partida pode permanecer em uma fase por muito tempo ou voltar a uma etapa anterior após uma derrota. Não impor uma progressão linear artificial.

## 11. Progressão entre partidas e campanha

É necessário separar progressão persistente de vantagem competitiva.

### 11.1 Partidas competitivas e livres

Em partidas competitivas, todos começam sob condições equivalentes definidas pelo cenário. Tecnologias, recursos e estruturas de partida são reiniciados conforme as regras do lobby.

A progressão permanente não deve conceder poder bruto a jogadores experientes. Desbloqueios persistentes podem liberar opções cosméticas, cenários, facções ou variantes com regras simétricas.

### 11.2 Campanha

Na campanha, podem persistir:
- descobertas e mapas;
- reputação e relações entre facções;
- tecnologias autorizadas pela narrativa;
- decisões políticas;
- consequências de missões;
- recursos estratégicos entre operações, se o cenário justificar.

A persistência deve ser limitada por regras narrativas e de balanceamento. Não transportar automaticamente toda a economia de uma missão para outra se isso eliminar desafios futuros.

### 11.3 Metaprogressão opcional

Desbloqueios fora da partida devem ampliar variedade, não criar uma escada de poder obrigatória. Evitar bônus permanentes de dano, produção ou resistência que coloquem novatos em desvantagem em partidas iguais.

## 12. Recuperação e prevenção de impasses

Uma economia pode entrar em crise, mas o jogador deve ter alternativas.

Ferramentas de recuperação:
- reduzir consumo de estruturas;
- pausar construções;
- desmontar instalações;
- transferir recursos;
- negociar;
- reabrir rotas;
- abandonar colônias inviáveis;
- recuperar destroços;
- reorganizar frotas e manutenção.

A IA também deve reconhecer uma economia insustentável e corrigir o plano.

Evitar situações em que:
- todas as ações exigem um recurso que o jogador não pode mais obter;
- a última fonte de Metal pode ser perdida sem alternativa;
- uma estrutura consome mais do que a colônia pode produzir indefinidamente;
- uma fila bloqueada impede qualquer ação de recuperação.

O cenário pode criar crises severas, mas deve comunicar as causas e oferecer pelo menos uma resposta possível, salvo condições de derrota deliberadas.

## 13. Interface econômica

O HUD e as telas planetárias devem mostrar:
- saldo atual de cada recurso;
- capacidade e espaço disponível;
- produção por ciclo;
- consumo e manutenção;
- previsão de saldo após a próxima atualização;
- origem de cada ganho e despesa;
- filas de construção, fabricação e pesquisa;
- recursos reservados;
- gargalos e estruturas paradas;
- rotas e entregas em trânsito.

Alertas importantes:
- armazenamento prestes a atingir o limite;
- déficit previsto;
- falta de energia;
- manutenção não coberta;
- rota interrompida;
- projeto sem recurso;
- colônia economicamente dependente;
- pesquisa parada ou sem pré-requisito.

A interface deve distinguir valor atual de previsão. Estimativas de chegada ou produção não podem parecer garantias quando dependem de rotas perigosas ou estruturas vulneráveis.

## 14. Economia da IA

A IA deve utilizar os mesmos custos, limites, manutenção, tempos e informações do jogador.

Ela deve:
- calcular reservas para manutenção e emergências;
- identificar recursos que limitam sua economia;
- comparar importar, extrair ou conquistar;
- evitar construir capacidade que não consegue abastecer;
- especializar planetas conforme recursos e posição;
- priorizar rotas de alto valor;
- ajustar pesquisa à ameaça e à doutrina;
- reduzir gastos quando entrar em déficit;
- abandonar projetos que não consegue sustentar;
- considerar o custo econômico de iniciar ou prolongar uma guerra.

A IA não deve receber recursos extras ocultos para compensar uma estratégia ruim. Dificuldade pode melhorar previsão e planejamento, conforme o documento de IA e Facções.

## 15. Parâmetros de balanceamento

Os seguintes valores devem ser medidos em protótipos, não fixados por intuição:
- produção por tipo de depósito;
- consumo por estrutura e nave;
- capacidade de armazenamento;
- custo e duração de construções;
- custo e tempo de fabricação de naves;
- custo de manutenção por classe;
- taxa de reciclagem;
- geração de Dados científicos;
- duração média de cada fase da partida;
- custo e benefício de colonização;
- valor de comércio e custo de transporte.

Cada estrutura e unidade precisa de uma ficha padronizada para que mudanças de balanceamento não criem custos contraditórios em documentos diferentes.

## 16. Plano de implementação

### P0 — Economia planetária mínima
- Energia, Metal, Cristal e Dados científicos;
- produção e consumo por ciclo;
- capacidade de armazenamento;
- reator, mina, depósito e laboratório;
- HUD com saldo, produção e consumo.

### P1 — Construção e indústria
- filas;
- refinaria e oficina;
- custos e tempos;
- pausar, cancelar e reciclar;
- previsão de recursos.

### P2 — Pesquisa e progressão
- quatro ramos;
- níveis tecnológicos;
- pré-requisitos;
- pesquisa pausável;
- desbloqueios por partida.

### P3 — Logística e manutenção
- transferência de carga;
- rotas recorrentes;
- manutenção de naves;
- abastecimento;
- bloqueios e interrupções.

### P4 — Economia de sistemas
- especialização planetária;
- comércio externo;
- recuperação de destroços;
- colônias dependentes;
- avaliação econômica da IA.

### P5 — Campanha e metaprogressão
- persistência entre missões;
- consequências;
- desbloqueios sem vantagem competitiva;
- balanceamento de progressão longa.

## 17. Critérios de aceitação

A economia estará pronta para avançar quando:
1. o jogador consegue prever produção e consumo do próximo ciclo;
2. nenhuma estrutura consome recursos sem exibir o custo;
3. armazenamento cheio é comunicado e contabilizado;
4. uma colônia depende de rotas quando não produz recursos essenciais;
5. manutenção cria escolhas sem destruir uma frota instantaneamente;
6. existem pelo menos três estratégias econômicas viáveis;
7. especializações planetárias têm benefícios e custos claros;
8. pesquisa abre caminhos distintos sem tornar todos os ramos obrigatórios;
9. uma facção em déficit consegue identificar e executar medidas de recuperação;
10. a IA respeita integralmente as mesmas regras econômicas;
11. partidas competitivas não dependem de bônus permanentes acumulados;
12. a campanha consegue persistir consequências sem eliminar a dificuldade.

## 18. Decisões pendentes

Devem ser resolvidas com protótipos:
- duração de um ciclo econômico em cada modo;
- se Energia é armazenada em todos os modos ou se alguns cenários usam geração por turno;
- capacidade e custo de armazenamento;
- quantidade de filas simultâneas;
- modelo exato de manutenção de estruturas e naves;
- regras de comércio e formação de preços;
- persistência de recursos entre missões;
- tamanho e frequência das crises econômicas;
- valores de produção e custo por planeta.

## 19. Relação com os demais documentos

- [Conceito Base](CONCEITO_BASE.md)
- [Física Planetária](FISICA_PLANETARIA.md)
- [Dinâmica Orbital e Corpos Menores](DINAMICA_ORBITAL_E_CORPOS_MENORES.md)
- [Sistema de Combate](SISTEMA_DE_COMBATE.md)
- [Naves, Frotas e Guerra Orbital](NAVES_FROTAS_E_GUERRA_ORBITAL.md)
- [IA e Facções](IA_E_FACOES.md)

Este documento detalha a economia e a progressão. O Conceito Base continua sendo a visão geral e as fichas de estruturas, armas e naves continuam definindo seus atributos específicos.


## Documento complementar: diplomacia e comércio entre facções

As regras políticas de contratos, comércio externo, tratados, embargos, alianças e sanções estão detalhadas em [DIPLOMACIA_ESPIONAGEM_E_POLITICA.md](DIPLOMACIA_ESPIONAGEM_E_POLITICA.md). Este documento define os custos, recursos, produção e logística que essas relações precisam respeitar.


## Documento complementar: campanha e continuidade

As regras de transferência de recursos, persistência de tecnologias, perdas de frota e recompensas entre operações estão detalhadas em [CAMPANHA_MISSOES_E_NARRATIVA.md](CAMPANHA_MISSOES_E_NARRATIVA.md). Este documento continua definindo produção, consumo, custos e progressão econômica.


## Documento complementar: geração procedural e simulação

A distribuição procedural de depósitos, escassez regional, especializações, economia agregada e simulação estratégica das facções está definida em [GERACAO_PROCEDURAL_E_SIMULACAO.md](GERACAO_PROCEDURAL_E_SIMULACAO.md). Este documento continua definindo os recursos, custos, produção e progressão.
