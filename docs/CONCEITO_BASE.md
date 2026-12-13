# ASTRAL FRONT — Conceito-base

> Documento inicial de visão e escopo para um jogo original de estratégia e artilharia orbital 3D, desenvolvido com foco em Android. Inspirado no gênero de combate planetário por turnos; não reutiliza código, arte, áudio, marcas ou outros ativos de Worbital.

## 1. Visão do jogo

**Gênero:** estratégia espacial por turnos, artilharia balística e gestão econômica planetária.  
**Plataforma-alvo:** Android, orientação horizontal.  
**Câmera:** sistema solar tridimensional com câmera estratégica, aproximações contextuais e rotação controlada por toque.  
**Público/ritmo:** partidas táticas curtas, inicialmente 1 contra 1.  
**Pilar central:** vencer combinando leitura orbital, cálculo de disparos, gestão de energia e materiais, pesquisa e posicionamento defensivo.

## 2. Fantasia e premissa

Duas potências disputam o controle de um sistema estelar. Cada lado controla um planeta fortificado que percorre uma órbita previsível. A cada rodada, o jogador escolhe entre atacar, reforçar a defesa, produzir energia ou instalar melhorias. A estrela e os corpos celestes influenciam a navegação dos projéteis e criam oportunidades táticas.

O jogador deve sentir que comanda um mundo, não apenas uma arma: cada disparo é uma decisão de investimento e cada estrutura altera a forma de sobreviver.

## 3. Pilares de design

1. **Clareza tática:** trajetória, alcance, custo e risco devem ser legíveis antes de confirmar uma ação.
2. **Órbitas como tabuleiro:** movimento orbital altera ângulos e janelas de ataque, mas não deve parecer aleatório.
3. **3D estilizado e eficiente:** planetas esféricos e profundidade visual, com geometria, efeitos e iluminação adequados a celulares.
4. **Turnos com escolhas reais:** atacar, reparar, proteger ou desenvolver competem pelo mesmo orçamento.
5. **Partidas compreensíveis:** regras visíveis, feedback imediato e tutorial curto.

## 4. Loop principal de partida

1. Início da rodada: atualizar posição orbital e recursos.
2. Planejamento: consultar energia, metal, cristal, integridade, produção prevista, estruturas e posição do alvo.
3. Escolha de ação: disparar, construir, reparar, ativar escudo ou passar.
4. Pré-visualização: mostrar custo, trajetória estimada, risco de colisão e área provável do impacto.
5. Resolução: simular projétil e colisões em tempo determinístico.
6. Dano e efeitos: aplicar dano a escudos, estruturas e superfície.
7. Verificação de vitória e início do próximo turno.

**Regra de MVP:** apenas uma ação principal por jogador em cada turno. Evita excesso de microgerenciamento em tela pequena.

## 5. Sistema orbital e física

- Sistema inicial plano: todos os planetas orbitam no mesmo plano, ainda renderizados como esferas 3D.
- Órbitas circulares e velocidades constantes no protótipo.
- A estrela exerce gravidade sobre projéteis; planetas podem exercer perturbação simplificada numa fase posterior.
- Simulação determinística: mesma posição inicial, ângulo e potência devem produzir o mesmo resultado.
- Projéteis têm velocidade inicial, gravidade, tempo de vida e colisão.
- Não usar física 3D livre para todo o sistema no primeiro protótipo: usar equações orbitais controladas e física apenas onde ela acrescenta valor.

### Modelo de trajetória inicial

Usar integração numérica com passo fixo para o projétil. A prévia de mira usa a mesma função da simulação real, com limite de pontos e duração. A órbita é calculada por ângulo e raio em torno da estrela.

## 6. Planeta e dano

Cada planeta começa com:
- **Integridade do núcleo:** condição de derrota.
- **Escudo:** absorve dano antes da superfície.
- **Superfície:** recebe crateras e dano visual acumulado.
- **Slots de construção:** número limitado por tamanho do planeta.
- **Energia:** recurso por rodada para armas e sistemas.

Tipos de dano no MVP: cinético e explosivo. O dano afeta primeiro escudo, depois estruturas atingidas e por fim integridade. A localização do impacto deve importar, mas não exigir precisão excessiva em telas pequenas.

## 7. Economia planetária completa

A economia deve sustentar decisões táticas: investir em produção cria vantagem futura, mas consome turnos e deixa o planeta vulnerável. Os valores abaixo são parâmetros iniciais de design, não números finais de balanceamento.

### 7.1 Recursos

| Recurso | Origem | Uso principal | Limite |
|---|---|---|---|
| Energia | Reatores e geração básica por rodada | Disparos energéticos, escudos, sistemas ativos e algumas construções | Armazenamento por capacidade de reatores |
| Metal | Minas, asteroides e recompensas de cenário | Construções, reparos e munição física | Armazenamento em depósitos |
| Cristal | Extração de veios raros e objetivos | Armas avançadas, tecnologias e módulos especiais | Raro; armazenamento limitado |
| Dados científicos | Laboratório, radar avançado e objetivos | Pesquisa e desbloqueio de tecnologias | Progresso acumulado, não gasto em combate |

Não criar dezenas de matérias-primas no início. Energia, Metal e Cristal são os recursos materiais; Dados científicos representam progresso tecnológico. Créditos ou moeda premium não fazem parte da economia central.

### 7.2 Produção e consumo por rodada

- Cada planeta recebe uma pequena geração básica de Energia para não ficar completamente travado.
- Reatores aumentam geração e capacidade de armazenamento.
- Minas produzem Metal por rodada; minas avançadas podem explorar asteroides próximos.
- Cristal é deliberadamente escasso e aparece em depósitos especiais, mapas ou recompensas.
- Laboratórios convertem investimento em Metal/Energia em Dados científicos.
- Armas e módulos podem consumir Energia no disparo, munição fabricada ou ambos.
- Recursos não podem ultrapassar a capacidade de armazenamento; excedentes são perdidos, salvo bônus específicos.
- Produção é calculada no início da rodada, antes da escolha de ação, e o HUD mostra claramente ganhos e despesas previstos.

### 7.3 Estruturas econômicas e planetárias

| Estrutura | Custo de referência | Efeito |
|---|---:|---|
| Reator básico | 30 Metal | +energia por rodada e capacidade |
| Reator avançado | 55 Metal + 8 Cristal | maior geração e capacidade |
| Mina | 35 Metal | produção regular de Metal |
| Extrator de asteroides | 45 Metal | Metal adicional se houver asteroide acessível |
| Refinaria | 40 Metal + 5 Cristal | melhora rendimento de Metal ou converte parte da produção em Cristal em mapas adequados |
| Depósito | 25 Metal | aumenta capacidade de armazenamento |
| Laboratório | 40 Metal + 5 Cristal | gera Dados científicos |
| Radar | 30 Metal | revela dados orbitais, ameaças e melhora leitura de trajetória |
| Escudo planetário | 50 Metal + 10 Cristal | absorve dano; consome Energia quando recarrega |
| Oficina | 35 Metal | habilita reparos e fabricação de munição |
| Estaleiro orbital | 60 Metal + 12 Cristal | habilita satélites, drones e unidades de apoio em modos posteriores |

Os custos são referências para prototipagem e devem ser ajustados com partidas de teste. Estruturas ocupam slots, podem receber dano e exigem uma ação de construção ou reparo.

### 7.4 Ações econômicas do jogador

- **Construir:** paga o custo e ocupa um slot disponível.
- **Reparar:** consome Metal e uma ação; recupera integridade de estrutura ou planeta dentro de um limite por rodada.
- **Sobrecarregar reator:** ganha Energia imediatamente, mas causa dano ou reduz a produção futura do reator.
- **Reciclar estrutura:** desmonta uma estrutura própria e recupera parte do Metal; não devolve Cristal nem Dados científicos.
- **Passar/Conservar:** encerra a ação principal e pode conceder pequena recuperação defensiva, conforme balanceamento.

### 7.5 Progressão tecnológica

A pesquisa deve abrir novas decisões e combinações, não simplesmente aumentar todos os números. O jogador escolhe prioridades e não consegue pesquisar tudo no início de uma partida.

**Como funciona**
- Laboratórios geram Dados científicos por rodada; objetivos de missão também podem conceder uma quantidade fixa.
- Cada tecnologia tem custo em Dados científicos e, nas categorias avançadas, Cristal.
- Pesquisas são organizadas em quatro ramos com pré-requisitos explícitos.
- O jogador escolhe uma pesquisa ativa por planeta. Uma tecnologia em andamento não pode ser trocada sem perder uma pequena parte do progresso investido; esse custo deve ser mostrado antes da confirmação.
- Tecnologias desbloqueiam estruturas, armas, módulos ou novas opções táticas. Melhorias numéricas são moderadas e possuem limites.
- Em campanha, a pesquisa pode persistir entre missões. Em partidas competitivas, a progressão deve ser reiniciada por partida ou equalizada por regras de lobby.

**Níveis tecnológicos**

| Nível | Identidade | Acesso |
|---|---|---|
| I — Fundacional | infraestrutura básica, canhão cinético, mina, reator e escudo simples | disponível desde o início |
| II — Especialização | estruturas eficientes, armas secundárias e defesas direcionais | exige laboratório e investimento inicial |
| III — Avançado | plasma, interceptação, refinaria avançada e módulos especializados | exige tecnologias de nível II e Cristal |
| IV — Experimental | armas gravitacionais, perfuradores e sistemas de grande impacto | exige várias pesquisas e recursos raros |

**Ramos de pesquisa**

| Ramo | Tecnologias exemplares | Desbloqueios |
|---|---|---|
| Indústria | mineração otimizada, metalurgia, refinamento, logística | minas melhoradas, refinaria, depósitos eficientes e reciclagem |
| Energia | reatores de alta densidade, armazenamento, condução e contenção | reator avançado, escudo total, laser, plasma e sobrecarga controlada |
| Artilharia | balística avançada, guiagem, fragmentação e munição especializada | canhão pesado, foguetes, mísseis, morteiro e perfurador |
| Defesa e sensores | rastreamento, contramedidas, blindagem e interceptação | radar avançado, antiaéreo, iscas, escudo direcional e reparador automatizado |

**Exemplos de pré-requisitos**
- Míssil guiado: Artilharia II + Radar.
- Laser de pulso: Energia II + Cristal.
- Interceptor: Defesa e sensores II + Oficina.
- Canhão de fragmentação: Artilharia II + Oficina.
- Arma gravitacional: Energia IV + Defesa e sensores III + Cristal.
- Carga nuclear: Artilharia IV + Indústria III; deve ser rara e ter aviso de lançamento.

Esses requisitos são uma primeira proposta de progressão. Custos, duração e efeitos precisam de testes; não devem ser tratados como balanceamento definitivo.

### 7.6 Especializações planetárias

Cada planeta pode adotar uma doutrina econômica-militar que orienta sua função. A especialização não altera a física, o tamanho, a composição, o clima ou a órbita do planeta; esses assuntos serão definidos em um documento separado de física e características planetárias.

**Regra central:** cada planeta escolhe uma especialização principal. A escolha pode ser alterada apenas entre missões na campanha, mediante custo e período de reorganização. No versus, a especialização é escolhida antes da partida ou definida pelo mapa, para evitar mudanças oportunistas durante o combate.

| Especialização | Identidade | Bônus principal | Limitação |
|---|---|---|---|
| Industrial | produção e infraestrutura | minas, refinarias e reciclagem mais eficientes | menos eficiência em armas avançadas |
| Energética | geração e sistemas de energia | reatores, armazenamento e armas energéticas melhores | maior dependência de Energia e risco de sobrecarga |
| Bélica | artilharia e munições | fabricação de munição e armas balísticas mais eficiente | economia de Metal menos eficiente |
| Fortificada | defesa e sobrevivência | escudos, blindagem e reparos mais eficientes | produção ofensiva mais lenta |
| Científica | pesquisa e tecnologia | laboratório gera mais Dados científicos e pesquisas custam menos | infraestrutura inicial mais cara |
| Logística | flexibilidade e armazenamento | maior capacidade, reciclagem e custo menor para trocar módulos | bônus direto de combate reduzido |

**Identidade mecânica de cada doutrina**

- **Industrial:** favorece crescimento econômico. Pode recuperar parte do Metal ao desmontar estruturas e recebe bônus de produção limitado por rodada.
- **Energética:** aumenta geração ou capacidade de Energia e reduz ligeiramente o custo operacional de armas energéticas. Não deve permitir disparos ilimitados.
- **Bélica:** reduz custo de fabricação de munição e melhora uma característica de artilharia escolhida, como recarga ou dispersão. Não aumenta simultaneamente dano, alcance e precisão.
- **Fortificada:** amplia a eficiência de escudos e reparos, mas não torna o planeta invulnerável. Ataques concentrados e armas de penetração continuam sendo respostas viáveis.
- **Científica:** acelera pesquisa e pode revelar informações adicionais sobre tecnologias inimigas, sem conceder acesso gratuito a todas as armas.
- **Logística:** aumenta armazenamento e oferece flexibilidade para reorganizar instalações. Sua vantagem é adaptação, não superioridade em um confronto direto.

**Especialização e tecnologia**
- A especialização concede uma vantagem em um ramo, mas não bloqueia os outros três.
- Tecnologias específicas podem ter uma versão aprimorada para a doutrina correspondente.
- Um planeta Industrial ainda pode pesquisar armas nucleares; apenas não terá a mesma eficiência de fabricação de um planeta Bélico.
- Bônus devem ser percentuais pequenos, com limites e valores apresentados no HUD.
- Não criar especializações obrigatórias para vencer. Todas precisam ter estratégias viáveis e contrajogo.

**Especialização por planeta e império**
- Cada planeta tem sua própria doutrina, permitindo que colônias cumpram funções diferentes.
- A campanha pode premiar o jogador por criar uma rede complementar: um mundo Industrial fornece Metal, um Científico acelera pesquisa e um Bélico concentra produção militar.
- No protótipo e no primeiro modo versus, haverá apenas um planeta controlável por jogador; a escolha de doutrina será simplificada para três opções iniciais: Industrial, Bélica ou Fortificada.
- As seis doutrinas completas entram quando houver partidas com múltiplos planetas ou campanha.

### 7.7 Regras para evitar snowball

- Custos e produção devem ser visíveis antes de construir.
- Estruturas econômicas são vulneráveis e ocupam espaço que poderia ser defensivo.
- Limites de slots impedem que um planeta acumule produção ilimitada.
- Cristal raro deve abrir opções, não garantir vitória automática.
- Um jogador em desvantagem pode receber oportunidades táticas do mapa, nunca recursos gratuitos arbitrários no versus ranqueado.
- O tempo de partida deve limitar acúmulo passivo; economia serve ao combate, não o substitui.
- Bônus de especialização e pesquisa devem ter limites e não se multiplicar sem controle.
- Em partidas competitivas, ambos os lados devem ter acesso às mesmas doutrinas e custos de pesquisa equivalentes.

## 8. Catálogo geral de armas

O catálogo define a variedade pretendida para o jogo completo. Não significa que todas as armas entrarão no primeiro protótipo. Cada arma deve ter função, custo, contrajogo e leitura visual próprios.

### 8.1 Armas balísticas

| Arma | Comportamento | Função e contrajogo |
|---|---|---|
| Canhão cinético | projétil direto em arco gravitacional | arma básica, barata e previsível |
| Canhão pesado | projétil lento de grande impacto | dano alto; fácil de antecipar |
| Canhão de fragmentação | divide-se em vários fragmentos perto do alvo | cobre área; escudos e dispersão reduzem efeito |
| Morteiro orbital | dispara em arco alto e longo | atinge alvos protegidos por obstáculos; baixa precisão |
| Perfurador de núcleo | projétil concentrado que atravessa parte da blindagem | dano localizado; custo alto e recarga longa |
| Canhão ricochete | projétil rebate uma vez em superfície ou escudo | tiros criativos; trajetória difícil de prever |

### 8.2 Mísseis e armas guiadas

| Arma | Comportamento | Função e contrajogo |
|---|---|---|
| Foguete não guiado | propulsão inicial e trajetória balística | alternativa de baixo custo ao canhão |
| Míssil guiado | corrige parcialmente a rota até o alvo | pressão consistente; pode ser interceptado |
| Enxame de micro mísseis | vários projéteis menores com dispersão | satura defesas; dano individual baixo |
| Torpedo gravitacional | lento, resistente e atraído por corpos próximos | ameaça de área; pode ser desviado ou destruído |
| Míssil perfurante | prioriza estruturas e atravessa parte do escudo | bom contra instalações; fraco contra alvos móveis se mal calculado |

### 8.3 Armas de energia

| Arma | Comportamento | Função e contrajogo |
|---|---|---|
| Laser de pulso | feixe breve em linha de visada | preciso; limitado por alinhamento e escudos adequados |
| Raio contínuo | mantém dano enquanto canalizado | pressiona defesa; consome muita Energia e exige exposição |
| Canhão de plasma | projétil energético lento com explosão | dano misto; pode ser interceptado |
| Lança de partículas | feixe estreito de grande penetração | destrói módulos alinhados; difícil de apontar |
| Pulso eletromagnético (EMP) | onda que desativa temporariamente sistemas | controle e interrupção; pouco dano estrutural |

### 8.4 Explosivos e armas de área

| Arma | Comportamento | Função e contrajogo |
|---|---|---|
| Bomba de proximidade | detona ao chegar perto do alvo | dano em área; trajetória lenta |
| Carga nuclear | explosão ampla e devastadora | arma rara, custo e recarga muito altos |
| Bomba de fragmentação | dispersa submunições sobre uma região | ameaça estruturas agrupadas |
| Mina orbital | permanece em posição e detona com proximidade | nega rotas; pode ser detectada e removida |
| Carga sísmica | impacto transmite ondas de choque pela crosta | dano planetário localizado; efeito reduzido por estabilizadores |

### 8.5 Armas gravitacionais e de controle

| Arma | Comportamento | Função e contrajogo |
|---|---|---|
| Bomba gravitacional | cria campo temporário que curva projéteis | altera trajetórias; área e duração limitadas |
| Poço de gravidade | atrai projéteis e unidades para um ponto | defesa/controle; pode ser sobrecarregado |
| Emissor de repulsão | empurra projéteis ou objetos próximos | defesa reativa; exige Energia e tempo correto |
| Âncora orbital | altera temporariamente a velocidade orbital de um alvo ou satélite | muda janelas de ataque; efeito curto e caro |
| Distorcedor de maré | cria perturbação que prejudica estruturas expostas | arma estratégica; aviso visual e tempo para resposta |

### 8.6 Sistemas defensivos e contramedidas

| Sistema | Efeito |
|---|---|
| Canhão antiaéreo | tenta destruir foguetes e mísseis próximos |
| Interceptor de mísseis | lança projétil defensivo contra munições guiadas |
| Escudo direcional | concentra proteção em um arco escolhido |
| Escudo de energia total | proteção geral, com alto consumo e sobrecarga |
| Blindagem reativa | reduz dano do primeiro impacto em uma região |
| Isca térmica/eletrônica | desvia ou confunde armas guiadas |
| Campo de dispersão | reduz precisão de projéteis que atravessam a área |
| Reparador automatizado | recupera lentamente estruturas, consumindo Metal ou Energia |

### 8.7 Regras de balanceamento do arsenal

- Toda arma ofensiva precisa de pelo menos uma resposta defensiva ou limitação tática.
- Dano, custo, alcance, velocidade, recarga, área e possibilidade de interceptação são parâmetros independentes.
- Armas poderosas devem exigir investimento, janela de oportunidade ou munição limitada.
- Armas guiadas não devem garantir acerto: radar, iscas e interceptores precisam ter contrajogo.
- Armas gravitacionais alteram a simulação de forma controlada e previsível; evitar forças imprevisíveis que retirem a agência do jogador.
- Efeitos de EMP e controle devem ter duração curta e não impedir o adversário de jogar por várias rodadas.
- Armas nucleares e de destruição em massa devem ser raras, anunciadas e evitáveis.
- A prévia de trajetória deve distinguir previsão exata de estimativa quando houver dispersão ou guiagem.

### 8.8 Ordem de implementação do arsenal

**Protótipo:** Canhão cinético apenas.  
**Primeira versão de combate:** Canhão pesado, foguete não guiado, míssil guiado e laser de pulso.  
**Atualização de conteúdo:** fragmentação, plasma, bomba de proximidade, EMP e antiaéreo.  
**Tecnologias avançadas:** perfurador de núcleo, nuclear, armas gravitacionais e sistemas de controle.

## 9. Controles Android

- Paisagem (landscape), interface dimensionada para toque.
- Arrastar no planeta/arma para definir direção; controle separado ou gesto vertical para potência.
- Botões grandes para arma, construir, reparar e confirmar.
- Pinça para zoom; arrasto em área vazia para mover a câmera.
- Prévia do disparo com linha pontilhada, ponto de impacto estimado e indicação de custo.
- Botão explícito de confirmar disparo; evitar disparo acidental ao soltar o dedo.
- Nenhuma informação essencial depende de hover.

## 10. Câmera e apresentação 3D

- Visão geral do sistema como estado padrão.
- Câmera pode orbitar e aproximar, mas deve preservar orientação e legibilidade.
- Ao mirar, enquadrar atacante, estrela e alvo sem esconder a trajetória.
- Ao impacto, aproximação breve e controlada; permitir pular animação.
- Planetas com materiais estilizados, poucos shaders caros e crateras/efeitos por decal ou textura simplificada.
- Órbitas visíveis por opção, com contraste suficiente e sem competir com a mira.

## 11. Escopo do primeiro protótipo (MVP)

**Cena única:** estrela, dois planetas esféricos, órbitas circulares e fundo espacial.  
**Sistemas:** alternância de turnos, economia básica (Energia e Metal), mira, potência, projétil, gravidade da estrela, colisão, dano e condição de vitória.  
**Conteúdo:** uma arma (Canhão cinético), dois planetas visualmente distintos, uma arena e geração básica de Energia.  
**Modo:** jogador contra jogador local por turnos, ou jogador contra alvo imóvel de teste; IA não é requisito para validar o núcleo.

### Critérios de aceitação

- Executa em Android sem depender de conexão.
- Mantém meta de 30 FPS em aparelho Android intermediário de referência; tentar 60 FPS em dispositivos melhores.
- O caminho previsto e o projétil real coincidem dentro de uma tolerância visual definida.
- O usuário consegue mirar e confirmar sem gestos ambíguos.
- Uma partida de teste pode terminar por destruição do núcleo.
- Reiniciar a partida restaura posições, recursos e danos.

## 12. Roadmap sugerido

**Fase 0 — Fundação:** projeto Godot 4, cena de sistema, câmera e input touch.  
**Fase 1 — Combate:** trajetória, prévia, colisões, dano e turnos.  
**Fase 2 — Economia:** Energia, Metal, slots, Reator, Mina, Depósito e Escudo.  
**Fase 3 — Arsenal:** adicionar armas guiadas, explosivas e de energia com contrajogo e balanceamento.  
**Fase 3.5 — Progressão:** Cristal, Dados científicos, quatro ramos tecnológicos e especializações planetárias iniciais; só depois que a economia básica estiver estável.  
**Fase 4 — Oponente:** IA simples que escolhe ações e calcula tiros.  
**Fase 5 — Conteúdo:** arenas, campanha, doutrinas planetárias completas e progressão entre missões.  
**Fase 6 — Online (opcional):** sincronização por turnos e validação autoritativa; não iniciar antes de o loop offline estar estável.

## 13. Tecnologia

**Recomendação inicial:** Godot 4 com renderer Mobile, GDScript tipado e exportação Android.

Separar lógica de simulação da apresentação:
- `OrbitSystem`: posições e fases orbitais.
- `ProjectileSimulator`: trajetória e colisões.
- `TurnManager`: estado e ordem dos turnos.
- `PlanetState`: recursos, integridade e estruturas.
- `CombatResolver`: aplicação de impactos e danos.
- `TouchController`: gestos e interface.
- `HUD`: dados e ações, sem conter regras de jogo.

Usar passo fixo para simulação, unidades consistentes e sementes registradas para reproduzir testes.

## 14. Fora do escopo inicial

- Multiplayer online.
- Sistemas estelares com muitos corpos e órbitas inclinadas.
- Física gravitacional completa de N corpos.
- Deformação volumétrica de planetas.
- Campanha longa, diplomacia e conquista de galáxias.
- Monetização, gacha ou progressão baseada em espera.

## 15. Riscos e decisões em aberto

- **Legibilidade:** trajetórias e órbitas podem ficar confusas em telas pequenas; validar com protótipo real.
- **Desempenho:** limitar partículas, transparências, sombras dinâmicas e resolução de efeitos.
- **Precisão:** trajetória prevista e real precisam compartilhar o mesmo simulador.
- **Ritmo:** economia não pode atrasar demais as decisões de combate.
- **Escopo:** não adicionar novas armas antes de o canhão básico ser divertido e confiável.

## 16. Identidade provisória

Nome de trabalho: **ASTRAL FRONT**.  
Direção visual: ficção científica estilizada, planetas coloridos e reconhecíveis, estrela brilhante, estruturas legíveis em escala pequena e efeitos energéticos curtos. O nome e a identidade são provisórios e devem ser verificados antes de publicação.

## 17. Próxima entrega técnica

Construir apenas a Fase 0 e o núcleo da Fase 1: uma arena 3D com estrela, dois planetas em órbita, câmera touch, mira balística com linha de previsão e disparo reproduzível. Depois validar economia básica e estruturas. O catálogo completo é visão de conteúdo futuro, não escopo imediato do protótipo.