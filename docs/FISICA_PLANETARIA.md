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
