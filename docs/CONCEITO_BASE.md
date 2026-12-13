# ASTRAL FRONT — Conceito-base

> Documento inicial de visão e escopo para um jogo original de estratégia e artilharia orbital 3D, desenvolvido com foco em Android. Inspirado no gênero de combate planetário por turnos; não reutiliza código, arte, áudio, marcas ou outros ativos de Worbital.

## 1. Visão do jogo

**Gênero:** estratégia espacial por turnos, artilharia balística e gestão leve de planeta.  
**Plataforma-alvo:** Android, orientação horizontal.  
**Câmera:** sistema solar tridimensional com câmera estratégica, aproximações contextuais e rotação controlada por toque.  
**Público/ritmo:** partidas táticas curtas, inicialmente 1 contra 1.  
**Pilar central:** vencer combinando leitura orbital, cálculo de disparos, gestão de energia e posicionamento defensivo.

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
2. Planejamento: consultar energia, integridade, estruturas e posição do alvo.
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

## 7. Economia e estruturas

Recursos iniciais:
- **Energia:** recuperada parcialmente a cada rodada; gasta em armas e sistemas.
- **Metal:** recurso de construção obtido por estrutura econômica ou recompensa de cenário.

Estruturas do MVP:

| Estrutura | Função inicial |
|---|---|
| Reator | aumenta a geração de energia |
| Mina | produz metal ao fim da rodada |
| Escudo | absorve uma quantidade limitada de dano |
| Canhão | habilita disparo cinético |
| Radar | melhora a previsão de trajetória e revela dados do adversário |

Limites: poucos slots por planeta; construções ocupam espaço e podem ser danificadas. Evitar árvore tecnológica extensa até validar o combate.

## 8. Arsenal inicial

| Arma | Papel | Custo/limite a calibrar |
|---|---|---|
| Canhão cinético | tiro balístico preciso | baixo custo |
| Míssil guiado | correção limitada rumo ao alvo | custo médio, munição limitada |
| Carga explosiva | dano em área | custo alto |
| Pulso de laser | ataque direto com linha de visão | custo alto e restrições de alinhamento |

A primeira versão jogável deve conter somente o canhão cinético. As demais entram depois que mira, colisão e feedback estiverem sólidos.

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
**Sistemas:** alternância de turnos, energia, mira, potência, projétil, gravidade da estrela, colisão, dano e condição de vitória.  
**Conteúdo:** uma arma, dois planetas visualmente distintos, uma arena.  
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
**Fase 2 — Economia:** energia, metal, slots e estruturas básicas.  
**Fase 3 — Arsenal:** adicionar míssil e explosivo com balanceamento.  
**Fase 4 — Oponente:** IA simples que escolhe ações e calcula tiros.  
**Fase 5 — Conteúdo:** arenas, planetas, campanha e progressão.  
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

Construir apenas a Fase 0 e o núcleo da Fase 1: uma arena 3D com estrela, dois planetas em órbita, câmera touch, mira balística com linha de previsão e disparo reproduzível. Não implementar economia, IA ou multiplayer antes dessa validação.