# ASTRAL FRONT — Física Planetária

> Documento complementar ao CONCEITO_BASE.md. Define como as propriedades físicas dos planetas afetam sua aparência, superfície, estruturas e combate. Não especifica a simulação orbital completa do sistema estelar, que permanece no documento principal e poderá receber um módulo próprio.

## 1. Objetivo do sistema

Os planetas não devem ser apenas esferas decorativas com barras de vida. Cada mundo precisa ter propriedades físicas reconhecíveis que influenciem decisões de combate e construção.

A física planetária deve cumprir quatro objetivos:
1. Diferenciar planetas sem exigir simulação científica de alta complexidade.
2. Fazer gravidade, atmosfera, rotação e composição terem efeitos compreensíveis.
3. Permitir dano visual e funcional à superfície.
4. Manter desempenho e legibilidade em celulares Android.

**Princípio de design:** simular consequências táticas plausíveis, não reproduzir todos os processos geológicos reais.

## 2. Separação entre sistemas

Este documento trata de:
- massa, raio e gravidade superficial;
- rotação e inclinação axial simplificadas;
- atmosfera e pressão;
- temperatura e condições ambientais;
- composição, crosta, manto e núcleo;
- relevo, crateras e danos na superfície;
- efeitos ambientais sobre armas, estruturas e operações.

Ficam fora deste documento:
- geração e estabilidade das órbitas ao redor da estrela;
- gravidade entre corpos celestes em escala de sistema;
- navegação interplanetária;
- cálculo completo de N corpos;
- deformação volumétrica ou simulação geológica contínua.

A gravidade planetária local poderá afetar projéteis perto da superfície, mas a trajetória orbital de longo alcance continua sendo responsabilidade do simulador de projéteis e do sistema orbital.

## 3. Ficha física de cada planeta

Cada planeta terá uma ficha de propriedades gerada ou definida pelo cenário.

| Propriedade | Faixa de design inicial | Consequência no jogo |
|---|---|---|
| Raio | 0,45 a 2,2 raios de referência | escala visual, área útil e espaço para estruturas |
| Massa | derivada de raio e densidade | gravidade superficial |
| Densidade média | 0,5 a 1,8 da referência | diferencia mundos leves, rochosos e densos |
| Gravidade superficial | calculada a partir de massa e raio | trajetória local, mobilidade de unidades e custo de lançamento |
| Rotação | período de 4 a 72 horas de jogo ou cenário | ciclo de iluminação e orientação da superfície |
| Inclinação axial | 0° a 45° na geração comum | variação sazonal simplificada |
| Pressão atmosférica | 0 a 3 atmosferas de referência | arrasto, proteção e funcionamento de estruturas |
| Temperatura média | faixa definida pelo cenário | ambiente, materiais e produção |
| Campo magnético | ausente, fraco, moderado ou forte | proteção contra radiação e interferência em sensores |
| Água superficial | 0% a 90% de cobertura | distribuição de terreno e identidade visual |
| Composição | perfil de crosta, manto e núcleo | recursos, resistência e efeitos de impactos |

Os intervalos são limites de geração para o jogo, não afirmações sobre a distribuição real de planetas. Valores extremos poderão existir em cenários especiais.

### 3.1 Massa, raio e gravidade

A gravidade superficial não deve ser um modificador arbitrário independente da massa e do raio.

Usar como base:
- gravidade superficial proporcional à massa dividida pelo raio ao quadrado;
- densidade derivada da relação entre massa e volume;
- raio e massa gerados dentro de limites que evitem mundos visualmente enormes com gravidade incoerente.

A interface apresenta gravidade em múltiplos da gravidade de referência, por exemplo 0,7 g ou 1,3 g. Os cálculos internos usam unidades consistentes.

**Efeitos no jogo**
- Gravidade alta: aumenta a curvatura de trajetórias próximas à superfície e exige mais energia para lançamentos de certas unidades.
- Gravidade baixa: facilita lançamentos e saltos, mas pode tornar estruturas e projéteis mais vulneráveis a deslocamentos em eventos específicos.
- Gravidade não deve aumentar automaticamente o dano de todas as armas. O efeito depende do tipo de projétil e do ponto da trajetória.

### 3.2 Rotação e ciclo de iluminação

- Cada planeta gira em torno do próprio eixo.
- A rotação determina dia e noite e a direção aparente da iluminação.
- O ciclo pode ser acelerado em relação ao tempo real para produzir mudanças visíveis durante uma partida.
- A rotação não deve deslocar estruturas de forma imprevisível nem mudar a orientação de mira durante a confirmação de um disparo.
- O jogador pode travar a câmera em uma região enquanto o planeta gira, ou acompanhar a rotação por uma opção de câmera.

**Efeitos de jogo possíveis**
- Painéis solares geram mais Energia no lado iluminado e menos no lado noturno.
- Sensores ópticos podem ter alcance diferente em condições de iluminação, desde que o HUD informe a condição.
- A rotação não altera a disponibilidade de comandos básicos nem deve criar turnos em que um jogador não consiga agir.

### 3.3 Inclinação axial e estações

A inclinação axial pode produzir variações sazonais simplificadas em campanhas longas. No modo de combate curto, a inclinação é principalmente visual e ambiental.

- Inclinação baixa: condições mais estáveis.
- Inclinação moderada: regiões polares e equatoriais variam de temperatura.
- Inclinação alta: contrastes sazonais fortes, reservados para mapas especiais.

Não simular clima global em tempo real na primeira versão.

## 4. Atmosfera e pressão

A atmosfera terá três variáveis distintas:
- **Pressão:** quantidade de atmosfera na superfície.
- **Composição:** gases predominantes e presença de partículas.
- **Densidade local:** efeito combinado de pressão e temperatura em uma região.

Categorias de apresentação:
| Categoria | Pressão de referência | Característica |
|---|---:|---|
| Sem atmosfera | próxima de 0 | sem arrasto atmosférico significativo |
| Rarefeita | abaixo de 0,2 atm | arrasto pequeno e proteção limitada |
| Moderada | 0,2 a 1,2 atm | arrasto e proteção perceptíveis |
| Densa | acima de 1,2 atm | arrasto elevado, maior proteção contra certos impactos |

Os limites são faixas de balanceamento e podem ser ajustados.

**Efeitos sobre projéteis**
- Atmosfera aumenta o arrasto de projéteis que atravessam camadas baixas.
- O efeito depende de velocidade, formato e massa do projétil.
- Projéteis de energia não sofrem o mesmo arrasto de munições físicas, mas podem ser atenuados por partículas ou condições específicas se isso for explicado pela arma.
- Mísseis podem usar propulsão para compensar parte do arrasto.
- A prévia de mira deve incorporar a atmosfera e mostrar quando o resultado for probabilístico.

**Efeitos sobre estruturas**
- Estruturas expostas podem sofrer desgaste ambiental em planetas com atmosfera corrosiva ou partículas abrasivas.
- Instalações fechadas ou protegidas podem reduzir esse desgaste.
- Não aplicar dano ambiental constante em partidas curtas sem aviso e contrajogo.

## 5. Temperatura e ambiente

A temperatura média é uma propriedade de cenário influenciada por distância da estrela, atmosfera e características do planeta. O cálculo astronômico detalhado fica fora do escopo deste documento; o cenário pode fornecer a temperatura inicial.

Faixas de ambiente para design:
| Ambiente | Faixa ilustrativa | Efeitos de jogo |
|---|---:|---|
| Criogênico | abaixo de -100 °C | equipamentos expostos exigem aquecimento; alguns materiais ficam frágeis |
| Congelado | -100 a -20 °C | risco de congelamento em estruturas não adaptadas |
| Temperado | -20 a 45 °C | funcionamento padrão |
| Quente | 45 a 150 °C | maior consumo de refrigeração em estruturas sensíveis |
| Extremo | acima de 150 °C | módulos não adaptados podem superaquecer ou ficar indisponíveis |

As temperaturas são categorias de jogo, não limites universais de materiais reais.

**Regras**
- O jogador deve saber as condições ambientais antes de escolher o mapa.
- Estruturas podem ter classificação ambiental: padrão, frio, calor ou ambiente extremo.
- Estruturas incompatíveis não devem simplesmente desaparecer; devem operar com penalidade clara, exigir módulo de adaptação ou ficar bloqueadas na fase de construção.
- A temperatura pode afetar armas específicas: por exemplo, sistemas de plasma exigem refrigeração maior em ambientes quentes.
- O ambiente não deve alterar retroativamente o custo de estruturas já construídas sem aviso.

## 6. Composição e camadas internas

Cada planeta possui três grandes camadas funcionais:

| Camada | Papel físico | Papel no jogo |
|---|---|---|
| Crosta | camada externa sólida | superfície construível, terreno, crateras e depósitos |
| Manto | camada interna de materiais densos e quentes | fonte potencial de calor e recursos em mapas especiais |
| Núcleo | região central | integridade final do planeta e condição de derrota |

A composição pode incluir perfis de rocha silicatada, metais, gelo, carbono e materiais raros. Não criar uma simulação química completa: usar perfis de composição que determinem recursos possíveis e identidade visual.

### 6.1 Perfis de composição

- **Rochoso:** crosta mineral comum, boa disponibilidade de Metal e terreno sólido.
- **Metálico:** densidade elevada e depósitos metálicos abundantes; pode ter menos área de terreno estável.
- **Gelado:** água congelada e voláteis; recursos específicos e maior necessidade de aquecimento.
- **Oceânico:** grande cobertura líquida; área de construção concentrada em ilhas, plataformas ou instalações flutuantes.
- **Vulcânico:** atividade térmica elevada, minerais expostos e risco para estruturas não adaptadas.
- **Carbonáceo:** materiais ricos em carbono e depósitos químicos; identidade visual escura e recursos especializados.

Um planeta pode combinar dois perfis, por exemplo rochoso-vulcânico ou metálico-rochoso. A combinação deve ser limitada para manter legibilidade.

### 6.2 Núcleo e derrota

- O núcleo possui uma reserva de integridade que representa a estabilidade planetária.
- Impactos graves podem reduzir essa integridade, mas a maior parte dos disparos deve primeiro afetar escudos, estruturas e crosta.
- A derrota ocorre quando a integridade chega a zero, com sequência visual clara.
- O jogador recebe alertas em níveis de dano; não deve perder instantaneamente por um único impacto comum.
- A composição pode modificar a resistência a tipos de dano, mas nenhuma composição deve ser imune a uma categoria inteira de armas.

## 7. Superfície, relevo e área de construção

A superfície é esférica e dividida em regiões de construção e regiões de terreno. Para a primeira versão, usar setores discretos em vez de terreno deformável contínuo.

Tipos de terreno:
- Planície: construção simples e estável.
- Montanha: reduz slots ou exige terraplanagem.
- Cratera: pode oferecer cobertura ou dificultar instalação.
- Gelo: exige estruturas adaptadas ou fundações especiais.
- Oceano: requer plataforma, boia ou instalação costeira.
- Vulcânico: oferece recursos e calor, mas impõe desgaste.
- Região instável: pode sofrer eventos de cenário e limita construções pesadas.

**Construção**
- Cada planeta recebe um número de slots baseado no tamanho e na área habitável.
- O mapa mostra os slots antes da partida.
- Estruturas são ancoradas à superfície e acompanham a rotação.
- Construções em terreno inadequado exigem adaptação e custo adicional visível.
- O jogador não precisa posicionar manualmente cada estrutura em coordenadas exatas no primeiro protótipo; pode escolher entre slots predefinidos.

## 8. Impactos, crateras e dano superficial

O dano superficial deve comunicar força e localização do impacto, sem exigir deformação real de malha.

Níveis visuais:
1. **Marca:** pequena queimadura ou cratera superficial.
2. **Dano moderado:** crateras visíveis, rachaduras e estruturas próximas afetadas.
3. **Dano severo:** fissuras maiores, ejeção de material e regiões temporariamente inutilizadas.
4. **Colapso:** animação de destruição quando a integridade do núcleo chega a zero.

**Regras de dano**
- O tipo de arma define raio, energia e perfil do impacto.
- A resistência da crosta e a composição modificam o dano superficial.
- O escudo absorve dano antes de estruturas e superfície conforme as regras de combate.
- Crateras persistem durante a partida, mas podem ser simplificadas ou limpas entre partidas.
- Impactos não devem deformar a silhueta do planeta de forma que altere a mira ou cause problemas de colisão inesperados no protótipo.

## 9. Propriedades ambientais e interações com armas

| Propriedade | Balística | Mísseis | Energia | Explosivos |
|---|---|---|---|---|
| Gravidade alta | curva trajetórias próximas à superfície | altera manobras e alcance | efeito geralmente pequeno | pode alterar dispersão de fragmentos |
| Atmosfera densa | aumenta arrasto | reduz eficiência sem propulsão adequada | pode atenuar feixes em atmosferas especiais | pode alterar propagação de onda de choque |
| Atmosfera ausente | trajetória mais previsível perto da superfície | facilita controle, mas exige propulsão no vácuo | sem atenuação atmosférica | sem propagação atmosférica da onda |
| Temperatura extrema | pode afetar munição especializada | afeta sistemas de propulsão se não adaptados | exige gestão térmica | altera apenas munições explicitamente sensíveis |
| Campo magnético | sem efeito padrão | pode afetar guiagem eletrônica em cenários específicos | pode interferir em armas eletromagnéticas | efeito padrão mínimo |

Os efeitos precisam ser específicos por arma. Não aplicar modificadores genéricos a todo o arsenal apenas porque um planeta tem uma propriedade.

## 10. Geração de planetas

A geração deve usar uma semente (seed) registrada para reproduzir o mesmo planeta em testes e partidas.

Ordem de geração sugerida:
1. Definir tamanho e faixa de massa.
2. Definir perfil de densidade e composição.
3. Calcular gravidade superficial aproximada.
4. Definir rotação e inclinação axial.
5. Receber do cenário a temperatura e a pressão-base ou selecionar uma classe ambiental.
6. Determinar presença e categoria de atmosfera.
7. Distribuir água, gelo, continentes e regiões de terreno.
8. Distribuir depósitos de recursos coerentes com a composição.
9. Gerar slots de construção e condições locais.
10. Validar limites de jogabilidade e legibilidade.

**Importante:** geração procedural não pode criar planetas impossíveis de jogar. Deve existir validação que garanta área de construção mínima, recursos iniciais suficientes e pelo menos uma estratégia viável para cada tipo de planeta.

## 11. Eventos planetários

Eventos são opcionais e devem ser usados com parcimônia. Não devem ocorrer de forma aleatória sem aviso.

Possíveis eventos de cenário:
- Atividade sísmica: alerta uma região e pode danificar estruturas vulneráveis.
- Erupção: torna uma região temporariamente perigosa.
- Tempestade de partículas: reduz sensores ou eficiência de sistemas expostos.
- Frente de frio ou calor: altera consumo de módulos não adaptados.
- Impacto de meteoro: evento anunciado que cria uma cratera e pode revelar recursos.

Para partidas competitivas, eventos devem ter calendário previsível ou ser desativados em modos ranqueados.

## 12. Desempenho e implementação no Android

- Representar a superfície por esfera 3D com mapas de textura e regiões discretas.
- Evitar simulação de fluidos, tectônica ou deformação de malha em tempo real.
- Usar shaders simples para atmosfera, nuvens, gelo, lava e iluminação.
- Usar decals, texturas ou efeitos locais para crateras e rachaduras.
- Atualizar efeitos ambientais apenas quando necessário; não recalcular o planeta inteiro a cada frame.
- Manter lógica física em unidades consistentes e separada da renderização.
- Usar níveis de detalhe para planetas distantes.
- Garantir leitura visual em telas pequenas e permitir desligar efeitos cosméticos pesados.

## 13. Ordem de implementação

**P0 — Dados e ficha:** raio, massa, densidade, gravidade, pressão, temperatura e composição armazenados por planeta; interface de relatório.

**P1 — Visual básico:** planeta esférico, rotação, iluminação, textura de composição e atmosfera simplificada.

**P2 — Regras táticas:** gravidade local e arrasto atmosférico afetando apenas o simulador de projéteis, com prévia de mira consistente.

**P3 — Superfície jogável:** slots, tipos de terreno, compatibilidade de estruturas e crateras visuais.

**P4 — Dano planetário:** crosta, camadas de dano, integridade do núcleo e destruição final.

**P5 — Ambientes especiais:** gelo, oceano, vulcanismo, temperaturas extremas, campo magnético e eventos anunciados.

Não implementar todos os fenômenos ao mesmo tempo. Cada etapa deve ser testada em Android antes da próxima.

## 14. Critérios de aceitação

- Dois planetas com propriedades diferentes devem apresentar diferenças visuais e táticas perceptíveis.
- O relatório do planeta mostra pelo menos raio, gravidade, temperatura, pressão, rotação e composição.
- A gravidade e o arrasto atmosférico afetam a trajetória de projéteis de forma previsível.
- A prévia de mira e o disparo real usam o mesmo modelo físico.
- Terrenos incompatíveis explicam por que uma estrutura não pode ser construída ou qual adaptação é necessária.
- Impactos deixam marcas visuais sem quebrar a geometria de colisão.
- Um planeta pode ser destruído por redução da integridade do núcleo.
- A simulação mantém desempenho adequado em aparelho Android intermediário de referência.

## 15. Decisões reservadas para testes

- Escala exata de raio, massa e gravidade.
- Valores de pressão e temperatura de cada classe ambiental.
- Quanto da superfície pode receber construções.
- Resistência relativa de cada perfil de composição.
- Se a rotação terá efeito mecânico além de iluminação e energia solar.
- Intensidade do arrasto atmosférico por tipo de projétil.
- Frequência e ativação de eventos planetários.

Esses valores devem ser definidos com protótipos e testes de jogabilidade, não fixados apenas por estimativas teóricas.


## 16. Superfície avançada e organização dos terrenos

A superfície precisa ser mais do que uma lista de slots. Ela deve formar um mapa esférico legível, com regiões que tenham valor estratégico e limitações claras.

### 16.1 Regiões e distribuição

- Dividir a superfície em regiões identificáveis, distribuídas por latitude e longitude ou por uma malha geodésica.
- Cada região armazena tipo de terreno, inclinação, estabilidade, recursos, condição ambiental e capacidade de construção.
- Evitar regiões excessivamente pequenas: no celular, o jogador precisa conseguir selecionar uma área sem precisão frustrante.
- Regiões podem atravessar a linha de visão da câmera, mas a interface deve permitir selecionar qualquer região por uma lista ou modo de inspeção.
- Polos, equador, lado iluminado e lado noturno são atributos da região, não tipos de terreno por si só.

### 16.2 Inclinação, altitude e fundações

A altitude e a inclinação do terreno influenciam a construção sem exigir uma simulação geológica completa.

- Planícies e platôs: fundação padrão.
- Encostas: podem exigir terraplanagem e custo adicional.
- Paredões e crateras profundas: bloqueiam estruturas grandes, mas podem abrigar instalações especiais.
- Regiões instáveis: exigem reforço ou apresentam risco anunciado.
- Terrenos oceânicos: precisam de plataformas, estruturas costeiras ou módulos submersíveis, conforme o tipo de instalação.

A primeira versão deve usar categorias discretas de inclinação e estabilidade. Não calcular resistência de cada centímetro de terreno.

### 16.3 Modificação do terreno

O jogador poderá modificar regiões por ações específicas:
- **Terraplanagem:** converte uma área inclinada em terreno construível, consumindo Metal e tempo.
- **Reforço:** aumenta a resistência de uma região contra impactos e eventos sísmicos.
- **Drenagem ou contenção:** prepara terrenos alagados ou instáveis para estruturas compatíveis.
- **Resfriamento ou aquecimento:** adapta regiões extremas para módulos que não suportariam as condições originais.
- **Plataforma:** cria uma fundação artificial em oceano, gelo frágil ou terreno irregular.

Essas ações devem ter custo, duração e limite de área. Não devem transformar instantaneamente qualquer planeta em uma superfície uniforme.

## 17. Construção, manutenção e destruição de estruturas

As estruturas são objetos físicos ancorados a regiões da superfície. A sua sobrevivência depende do estado da região, da proteção disponível e do tipo de dano recebido.

### 17.1 Ciclo de construção

1. O jogador seleciona uma região.
2. A interface mostra compatibilidade, custo, duração e riscos ambientais.
3. Se necessário, o jogador executa uma preparação do terreno.
4. A construção entra em estado de obra, com aparência visual própria.
5. Ao terminar, a estrutura passa a operar e pode receber módulos ou melhorias.

A construção pode ser interrompida por destruição, falta de recursos ou evento ambiental. Parte do custo pode ser recuperada por reciclagem, conforme as regras econômicas do documento principal.

### 17.2 Integridade e estados

Cada estrutura possui:
- integridade;
- resistência por classe de dano;
- condição operacional;
- exposição ambiental;
- estado de manutenção.

Estados visíveis sugeridos:
- Operacional: funciona normalmente.
- Danificada: ainda funciona, mas com eficiência reduzida ou falhas específicas.
- Crítica: funções principais ficam limitadas; precisa de reparo.
- Destruída: deixa de funcionar e pode deixar destroços.

Não usar uma única barra de vida para esconder diferenças importantes. Um escudo pode perder capacidade de proteção, enquanto um reator danificado pode reduzir produção e apresentar risco de desligamento.

### 17.3 Dano localizado e proteção

- O dano deve considerar a região atingida e estruturas dentro da área de efeito.
- Escudos planetários protegem conforme cobertura, orientação e energia disponível; não são uma garantia absoluta contra qualquer ataque.
- Blindagem, abrigo e fundações reforçadas reduzem categorias específicas de dano.
- Crateras e destroços podem bloquear um slot, reduzir estabilidade ou oferecer cobertura, conforme o tipo de impacto.
- Uma estrutura destruída não deve desaparecer sem feedback: mostrar colapso, explosão ou destroços proporcionais à sua função.

### 17.4 Reparação e recuperação

- Reparos consomem recursos e exigem tempo ou uma ação de turno.
- Reparação emergencial recupera uma parte da integridade, mas pode deixar a estrutura com eficiência reduzida até uma manutenção completa.
- Destroços podem ser reciclados para recuperar uma fração dos materiais.
- Regiões danificadas podem exigir limpeza, estabilização ou reconstrução antes de receber outra estrutura.
- Não permitir reparo gratuito e instantâneo sob fogo contínuo sem contrajogo.

## 18. Destruição planetária e consequências

A destruição de um planeta é um evento de grande impacto, não apenas a remoção de uma barra de vida.

### 18.1 Etapas de colapso

1. **Dano superficial:** crateras, estruturas destruídas e regiões inutilizadas.
2. **Fraturas críticas:** fissuras globais visíveis, atividade sísmica e perda de estabilidade.
3. **Integridade terminal:** o planeta entra em estado de colapso anunciado; ações finais podem ocorrer conforme o modo de jogo.
4. **Ruptura:** sequência de destruição, fragmentação ou colapso definido pelo tipo de planeta e pela arma causadora.

A representação visual pode usar fragmentos e efeitos de detritos sem simular cada pedaço fisicamente.

### 18.2 Resultados possíveis

- **Ruptura explosiva:** o planeta se fragmenta e gera detritos orbitais.
- **Colapso interno:** a superfície cede em direção ao interior, com grande liberação de energia visual.
- **Desintegração gradual:** o planeta perde material por um evento ou arma específica.
- **Planeta incapacitado:** em modos que não exigem destruição total, o mundo pode ser considerado perdido quando não consegue mais sustentar estruturas ou operações.

O resultado deve ser determinado por regras explícitas do cenário e da arma. Não atribuir automaticamente o mesmo tipo de destruição a qualquer planeta.

### 18.3 Consequências para o sistema

A destruição pode:
- remover a produção e os recursos ainda não evacuados;
- criar detritos que representem perigo para rotas e estruturas orbitais;
- alterar a visibilidade e a navegação local;
- deixar recursos recuperáveis em fragmentos, se o modo de jogo permitir;
- afetar objetivos de missão e condições de vitória.

A gravidade do planeta destruído não deve continuar sendo aplicada como se o planeta intacto ainda existisse. A gravidade dos fragmentos pode ser ignorada no MVP ou tratada por um campo simplificado, evitando simulação de N corpos.

## 19. Estrelas: propriedades, ciclo de vida e interação com o jogo

As estrelas precisam ser entidades físicas centrais do sistema, e não apenas fontes de luz. Elas determinam iluminação, temperatura-base dos planetas e o campo gravitacional dominante do sistema.

### 19.1 Ficha estelar

Cada estrela terá dados próprios:
- massa;
- raio;
- luminosidade;
- temperatura superficial;
- classe espectral simplificada;
- idade ou estágio evolutivo de cenário;
- estabilidade;
- estado: estável, instável, em colapso, remanescente compacto ou buraco negro.

A geração deve manter coerência entre massa, luminosidade, temperatura e estágio evolutivo em níveis adequados ao jogo. Não é necessário reproduzir modelos de evolução estelar completos.

### 19.2 Classes para geração

| Classe de jogo | Aparência e comportamento | Uso no jogo |
|---|---|---|
| Anã vermelha | pequena, fria e pouco luminosa | sistemas compactos, iluminação avermelhada |
| Estrela semelhante ao Sol | luminosidade e temperatura intermediárias | cenário padrão e leitura visual familiar |
| Estrela quente e massiva | azulada, muito luminosa e energética | sistemas perigosos, alta exigência ambiental |
| Gigante ou supergigante | raio visual enorme e fase evolutiva avançada | cenário especial com risco de evolução estelar |
| Remanescente compacto | anã branca ou estrela de nêutrons, conforme o cenário | gravidade intensa em escala próxima e luminosidade distinta |
| Buraco negro | objeto compacto com disco de acreção opcional | cenário avançado, lente gravitacional visual e riscos orbitais |

As classes são arquétipos de gameplay. Uma estrela de nêutrons não deve ser confundida com um buraco negro, e uma anã branca não deve ser tratada como uma estrela comum apenas menor.

### 19.3 Influência da estrela nos planetas

- A luminosidade e a distância orbital determinam a energia recebida pelo planeta e ajudam a definir sua temperatura-base.
- A massa estelar participa do cálculo das órbitas no sistema.
- A radiação pode afetar sensores, estruturas expostas e módulos sem proteção, desde que esses efeitos sejam comunicados antes da partida.
- Estrelas mais ativas podem produzir eventos de radiação ou tempestades de partículas anunciados.
- A zona habitável pode ser usada como referência de geração, mas não garante água líquida ou habitabilidade: atmosfera, composição e outras condições também importam.
- O jogo deve evitar recalcular o clima completo a cada frame. Atualizações ambientais podem ocorrer em momentos definidos, como início da missão ou mudança de fase.

### 19.4 Estabilidade e eventos estelares

A estrela pode ter um indicador de estabilidade em missões especiais. Esse indicador não representa uma barra de vida convencional: ele representa o avanço de um evento ou condição de instabilidade definido pelo cenário.

Eventos possíveis:
- **Erupção estelar:** aumenta temporariamente a radiação e pode afetar sensores ou estruturas expostas.
- **Tempestade de partículas:** reduz eficiência de sistemas eletrônicos desprotegidos.
- **Expansão para gigante:** altera luminosidade e condições térmicas ao longo de uma missão ou campanha.
- **Colapso estelar:** transição rara e anunciada para um remanescente compacto ou buraco negro, dependendo das condições definidas.
- **Explosão de supernova:** evento extremo, reservado a cenários específicos e com consequências sistêmicas previamente comunicadas.

Esses eventos não devem ocorrer aleatoriamente em partidas competitivas. Em campanha, precisam ter sinais, contagem de turnos ou objetivos que permitam reagir.

## 20. Desestabilizar, destruir ou transformar uma estrela

A ideia de permitir que o jogador destrua uma estrela ou provoque sua transformação em buraco negro pode ser uma mecânica especial de fim de campanha ou de modos avançados. Não deve ser tratada como uma arma comum capaz de apagar uma estrela instantaneamente.

### 20.1 Regra física de referência

Na física real, o destino de uma estrela depende principalmente de sua massa e de seu estágio evolutivo. Uma estrela de baixa ou média massa não se transforma simplesmente em buraco negro ao ser destruída; pode terminar como anã branca. Estrelas suficientemente massivas podem colapsar e formar uma estrela de nêutrons ou um buraco negro, dependendo das condições.

No jogo, a massa inicial e o perfil estelar devem limitar os resultados possíveis. A transformação em buraco negro só fica disponível para estrelas elegíveis no cenário. Não permitir que o jogador escolha qualquer resultado sem respeitar essa regra, a menos que seja um modo explicitamente fictício.

### 20.2 Caminhos de evento

**A. Colapso direto**
- A estrela elegível colapsa sem uma explosão que ejete grande parte de sua massa.
- A luminosidade visível cai drasticamente.
- Se a massa gravitacional permanecer aproximadamente igual, as órbitas de planetas distantes não mudam de forma súbita apenas porque a estrela virou buraco negro.
- Os planetas perdem a fonte normal de luz e calor, iniciando resfriamento progressivo.
- O buraco negro passa a ser representado por horizonte de eventos, distorção visual e, se houver matéria disponível, disco de acreção.

**B. Supernova seguida de remanescente**
- A estrela passa por uma explosão que ejeta uma parcela de sua massa.
- O remanescente pode ser uma estrela de nêutrons ou um buraco negro, conforme a classe e as regras do cenário.
- A perda de massa pode alterar as órbitas; em casos extremos, planetas podem ser lançados para órbitas diferentes ou escapar do sistema.
- Radiação e detritos representam perigos adicionais, mas não devem causar derrota inevitável sem aviso e oportunidade de reação.

**C. Desestabilização artificial**
- Uma arma ou cadeia de estruturas especiais pode acelerar um evento estelar em uma missão específica.
- O processo exige recursos raros, preparação, tempo e sinais visuais progressivos.
- A ação deve ser interrompível por sabotagem, destruição de instalações ou objetivos defensivos, se o modo de jogo permitir.
- O resultado continua limitado pelo perfil da estrela: uma estrela inelegível não vira buraco negro por simples acúmulo de dano convencional.

### 20.3 Efeitos de um buraco negro

- Um buraco negro não suga automaticamente todos os corpos do sistema. A atração gravitacional distante depende da massa, como em qualquer outro objeto de mesma massa.
- Corpos que passam muito perto podem sofrer perturbações extremas ou cruzar o horizonte de eventos.
- A luminosidade do sistema cai se não houver matéria aquecida em acreção; um disco de acreção pode emitir radiação intensa.
- Planetas que mantiverem órbitas estáveis podem continuar orbitando o remanescente, mas ficarão sem a iluminação estelar normal.
- A interface deve mostrar distância ao horizonte de eventos ou uma zona de perigo simplificada, sem sugerir que existe uma fronteira de sucção universal.
- Para o protótipo, a influência gravitacional pode ser calculada usando a massa do remanescente e uma zona de aproximação perigosa, sem simular relatividade geral.

### 20.4 Consequências de gameplay

A transformação estelar deve criar uma mudança real no estado da partida:
- perda ou alteração da produção de energia solar;
- queda de temperatura planetária ao longo de turnos;
- necessidade de fontes artificiais de energia e aquecimento;
- alteração de órbitas somente quando houver perda ou redistribuição significativa de massa;
- risco em regiões próximas ao remanescente;
- novas condições de vitória, evacuação ou sobrevivência.

Uma estrela destruída não deve simplesmente encerrar a partida por padrão. Em certos modos, o objetivo pode ser sobreviver, evacuar colônias, preservar estruturas ou controlar o remanescente. Em outros, a destruição estelar pode ser uma condição de vitória anunciada.

### 20.5 Limites de implementação

- MVP: estrela visual e luminosa com massa e luminosidade configuráveis; sem destruição estelar.
- Etapa avançada: eventos de radiação e alteração gradual da luminosidade.
- Etapa de campanha: evolução, colapso e supernova como eventos roteirizados.
- Etapa tardia: buraco negro interativo, órbitas alteradas por perda de massa e zona de aproximação perigosa.

A simulação relativística completa, discos de acreção hidrodinâmicos e evolução estelar contínua ficam fora do escopo do jogo para Android. O objetivo é representar consequências táticas legíveis com modelos simplificados.

## 21. Relação com o sistema orbital

As propriedades estelares e planetárias descritas aqui alimentam o sistema orbital, mas não substituem seu simulador.

- A massa estelar é um parâmetro central para a dinâmica orbital.
- Mudanças na massa estelar só alteram órbitas quando houver perda ou redistribuição real de massa no modelo.
- A luminosidade determina iluminação e contribui para a temperatura ambiental, não para a gravidade.
- A destruição de um planeta ou a formação de um remanescente estelar deve atualizar os corpos e perigos registrados no sistema.
- O simulador orbital precisa receber eventos de mudança de massa e posição como dados explícitos, em vez de inferir mudanças apenas pela aparência visual.

## 22. Critérios adicionais de aceitação

- Planetas com diferentes terrenos apresentam diferenças claras de construção e adaptação.
- O jogador consegue identificar por que uma região aceita ou rejeita uma estrutura.
- Estruturas danificadas apresentam estados operacionais coerentes, podem ser reparadas e deixam destroços quando destruídas.
- A destruição planetária atualiza corretamente a produção, os slots e os perigos do sistema.
- Estrelas de classes diferentes apresentam luminosidade, cor e condições ambientais distintas.
- Um evento de colapso estelar informa com antecedência seus efeitos previstos.
- Uma estrela só pode gerar buraco negro se o perfil de massa e o evento permitirem.
- Colapso direto e supernova com ejeção de massa produzem consequências orbitais diferentes.
- Um buraco negro não atrai automaticamente planetas distantes que já possuíam órbitas estáveis.
- A interface informa quando a perda de luz, calor ou massa estelar ameaça a sobrevivência dos planetas.


## 23. Documento complementar: dinâmica orbital e corpos menores

A dinâmica do sistema estelar, incluindo órbitas, luas, planetoides, asteroides, cinturões, colisões e captura gravitacional, foi detalhada em [DINAMICA_ORBITAL_E_CORPOS_MENORES.md](DINAMICA_ORBITAL_E_CORPOS_MENORES.md). Este documento continua sendo a referência para as propriedades físicas locais dos planetas e estrelas; o documento complementar define como os corpos se movimentam e interagem em escala de sistema.


## Documento complementar: eventos dinâmicos

As regras gerais de ativação, aviso, duração e resposta a eventos planetários e estelares estão detalhadas em [EVENTOS_DINAMICOS.md](EVENTOS_DINAMICOS.md). Este documento continua definindo as propriedades físicas e os efeitos ambientais válidos dos corpos.


## Documento complementar: geração procedural

A geração de estrelas, planetas, luas, atributos físicos e validação de mundos está integrada à arquitetura de [GERACAO_PROCEDURAL_E_SIMULACAO.md](GERACAO_PROCEDURAL_E_SIMULACAO.md). Este documento continua sendo a referência para os modelos físicos e ambientais.

## 10. Contrato numérico e escala de simulação

A simulação física usa unidades internas consistentes e independentes da resolução visual: Unidade de Mundo (UW), Unidade de Massa (UM), segundo de simulação (s), UW/s, UW/s² e radianos. A conversão entre UW e pixels pertence exclusivamente à apresentação.

Massa, raio, densidade e gravidade superficial devem ser coerentes. A gravidade superficial deriva de massa e raio; a densidade média deriva de massa e volume. O jogo não exige equivalência direta com quilômetros, quilogramas ou segundos astronômicos reais. A escala é normalizada por um planeta de referência e calibrada para produzir trajetórias legíveis e desempenho adequado.

A constante gravitacional interna, massas, raios e distâncias são parâmetros centrais de cenário. Não repetir ou hardcodar valores em scripts. A escala e o modelo de integração seguem `ESPECIFICACOES_TECNICAS_CENTRAIS.md`, que define RK4 com passo fixo de 1/60 s para projéteis e a soma gravitacional contínua da estrela e dos planetas. A prévia e a resolução real compartilham o mesmo simulador.

Aproximações físicas devem ser explícitas e determinísticas. Nenhum cálculo pode produzir valores não finitos ou singularidades; corpos sólidos encerram a trajetória antes que o projétil atravesse seu raio físico. Parâmetros numéricos continuam sujeitos a testes, mas as unidades e o contrato de simulação estão aprovados.
