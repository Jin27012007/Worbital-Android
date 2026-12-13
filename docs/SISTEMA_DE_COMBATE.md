# ASTRAL FRONT — Sistema de Combate Completo

> Especificação de design do combate planetário e espacial. Complementa o CONCEITO_BASE.md, FISICA_PLANETARIA.md e DINAMICA_ORBITAL_E_CORPOS_MENORES.md. Os valores numéricos são referências iniciais de prototipagem, não balanceamento final.

## 1. Objetivo e identidade

O combate combina artilharia planetária, controle orbital, unidades espaciais e decisões de infraestrutura. O jogador não controla apenas um canhão: administra uma força que precisa sobreviver, obter posição, proteger rotas e escolher onde investir sua capacidade ofensiva.

O sistema deve:
- Fazer posição, movimento e geometria orbital importarem.
- Permitir vitórias por estratégias diferentes, não apenas destruir o planeta adversário.
- Criar contrajogo claro para toda arma ou unidade relevante.
- Manter decisões compreensíveis em uma tela Android.
- Separar ações do jogador dos cálculos automáticos da simulação.

**Identidade central:** cada turno oferece uma decisão significativa entre atacar, reposicionar, defender, construir, reparar, pesquisar ou disputar objetivos.

## 2. Escalas de combate

### 2.1 Combate planetário
Armas instaladas em planetas atacam outros corpos ou estruturas dentro de alcance e linha de tiro. O jogador escolhe arma, alvo, ângulo, potência e munição. Gravidade, atmosfera, rotação, escudos, terreno e posição orbital afetam o resultado. É o núcleo do primeiro protótipo.

### 2.2 Combate orbital
Satélites, interceptores, minas, estações e naves disputam regiões e protegem rotas. Unidades têm posição, velocidade, integridade, função e, quando necessário, combustível ou energia. Movimento e combate são resolvidos por ordens táticas simplificadas, não por controle manual em tempo real.

### 2.3 Combate entre frotas
Frotas são grupos de unidades com composição e formação. O jogador emite ordens de ataque, escolta, interceptação, retirada ou bloqueio. A resolução considera alcance, sensores, velocidade, defesa e posição. A interface deve permitir ordens em grupo para evitar microgerenciamento excessivo.

## 3. Estrutura da partida e turnos

### 3.1 Formato padrão

O modo tático padrão usa turnos alternados. Cada lado recebe uma ação principal por turno. O tempo orbital avança em intervalos definidos após as ações dos lados.

Fases:
1. Atualização de recursos, recargas e efeitos temporários.
2. Leitura do mapa, ameaças, previsões e estado das unidades.
3. Escolha e configuração de uma ação principal.
4. Validação de alcance, custo, alvo e requisitos.
5. Resolução de projéteis, interceptações, colisões e efeitos.
6. Resposta automática das defesas e efeitos passivos.
7. Verificação de vitória e passagem do turno.

### 3.2 Ações principais

- Disparar uma arma planetária ou orbital.
- Mover uma unidade ou frota.
- Construir estrutura ou unidade.
- Reparar estrutura ou unidade.
- Ativar sistema defensivo ou habilidade tática.
- Capturar ou disputar objetivo.
- Extrair ou transportar recursos, quando logística estiver habilitada.
- Pesquisar tecnologia.
- Passar, conservar ou preparar defesa.

Produção passiva, recarga, rastreamento já ativo e defesa automática não consomem a ação principal.

### 3.3 Ações auxiliares

Ajustar mira, selecionar unidade, inspecionar alvo, consultar trajetória, alternar câmera e abrir relatórios são ações gratuitas. Confirmar disparo ou movimento exige comando explícito. Ações auxiliares não avançam o tempo nem geram vantagem por repetição.

### 3.4 Modos alternativos

O padrão é alternado. Um modo simultâneo poderá permitir planejamento secreto e revelação conjunta, mas exige regras próprias para conflitos e não faz parte do MVP. Partidas em equipe podem compartilhar planejamento, desde que cada jogador tenha responsabilidade clara.

## 4. Economia aplicada ao combate

- **Energia:** disparos energéticos, escudos, sensores ativos, propulsão e habilidades.
- **Metal:** construções, reparos, munição física e fabricação.
- **Cristal:** armas e módulos avançados, pesquisa especial e equipamentos raros.
- **Dados científicos:** desbloqueios tecnológicos; não são consumidos por disparos comuns.

O custo aparece antes da confirmação. A validação falha sem custo se o comando for inválido. Depois que a resolução começa, recursos não são devolvidos apenas porque o tiro errou. Munições são descontadas ao disparar. Sistemas contínuos consomem energia por turno ou fase. Nenhuma arma dispara sem recursos suficientes, salvo habilidade explicitamente definida.

## 5. Alvos e camadas de dano

### 5.1 Categorias de alvo
Planetas e estruturas; luas e estruturas; planetoides; asteroides; naves e frotas; satélites, estações, minas e plataformas; projéteis e mísseis; objetivos de cenário.

Cada categoria declara se pode ser selecionada, atingida, interceptada, capturada ou destruída.

### 5.2 Ordem padrão de resolução
1. Interceptação ou contramedida.
2. Escudo local ou direcional.
3. Blindagem e resistência.
4. Integridade da estrutura ou casco.
5. Dano a subsistema ou superfície.
6. Integridade planetária, somente quando arma e impacto puderem afetá-la.

Nem todo alvo possui todas as camadas. Naves podem ter escudo, casco e subsistemas, mas não crosta planetária.

### 5.3 Precisão e localização
Armas balísticas atingem uma região prevista; guiadas buscam um alvo dentro de limites; feixes exigem linha de visada; armas de área afetam regiões com dano decrescente conforme a distância do centro. A precisão é representada por dispersão conhecida, não por sorte oculta. O resultado é determinístico para o mesmo estado, seed e comando.

### 5.4 Tipos de dano
- Cinético: impacto e penetração física.
- Explosivo: dano em área.
- Térmico: aquecimento e dano a módulos sensíveis.
- Energético: feixes, plasma e partículas.
- Eletromagnético: interrupção de sistemas e sensores.
- Gravitacional: alteração de trajetória, posição ou estabilidade.
- Sísmico: dano à crosta e estruturas ancoradas.

Resistências são específicas e moderadas. Nenhum alvo deve ser completamente imune a todo o arsenal convencional sem regra de cenário explícita.

## 6. Mira e trajetória

O jogador seleciona arma, munição, alvo ou ponto de impacto, direção, potência/velocidade/duração e modo de disparo quando disponível.

Antes da confirmação, a prévia mostra:
- trajetória e ponto de impacto;
- tempo estimado até o impacto;
- custos de energia, metal e munição;
- dispersão ou faixa de erro;
- risco de colisão com corpos celestes;
- possibilidade de interceptação conhecida;
- estimativa de efeito sobre escudos e estruturas.

A prévia e a simulação real compartilham o mesmo simulador, passo temporal e estado inicial. Não manter dois modelos físicos independentes.

Sensores podem revelar estimativas para alvos distantes ou ocultos. O HUD diferencia informação confirmada, estimada e desconhecida. A câmera não pode ocultar a trajetória sem oferecer opção de acompanhamento. Animações podem ser aceleradas, mas não alteram a resolução.

## 7. Ficha universal de armas

Cada arma é definida por dados:
- identificador, nome, categoria e tipo de dano;
- alvos permitidos;
- alcance mínimo e máximo;
- velocidade, aceleração ou tempo de canalização;
- dano base e perfil de área;
- precisão ou dispersão;
- custo de energia;
- custo e quantidade de munição;
- recarga e disparos por ativação;
- requisitos tecnológicos;
- vulnerabilidades e contramedidas;
- comportamento em atmosfera e gravidade;
- efeitos visuais e sonoros;
- regras de cancelamento e interrupção.

### 7.1 Balísticas
- **Canhão cinético:** arma inicial, barata, trajetória balística e dano cinético. Contrajogo: escudos, blindagem e alteração de trajetória.
- **Canhão pesado:** projétil lento e de alto impacto; previsível e caro.
- **Canhão de fragmentação:** divide-se perto do alvo; cobre área, mas perde eficiência contra alvos dispersos.
- **Morteiro orbital:** arco alto e longo alcance, com dispersão maior; contrajogo por mobilidade e interceptação.
- **Perfurador de núcleo:** alto dano concentrado e penetração parcial; custo e recarga altos.
- **Canhão ricochete:** rebate sob regras claras de superfície ou escudo; exige geometria favorável.

### 7.2 Mísseis e guiadas
- **Foguete não guiado:** propulsão inicial e trajetória previsível; barato.
- **Míssil guiado:** corrige rota dentro de limites de manobra e combustível; pode ser enganado ou interceptado.
- **Enxame de micro mísseis:** satura defesas, mas cada unidade causa pouco dano.
- **Torpedo gravitacional:** lento, pesado e influenciado por corpos grandes; pode ser desviado ou interceptado.
- **Míssil perfurante:** prioriza estrutura designada e reduz parte da proteção; menos flexível contra alvos móveis.

### 7.3 Energia
- **Laser de pulso:** ataque breve e preciso, dependente de linha de visada.
- **Raio contínuo:** canaliza dano; consome energia e pode ser interrompido.
- **Canhão de plasma:** projétil lento com explosão térmica/energética; pode ser interceptado.
- **Lança de partículas:** feixe estreito e penetrante; exige alinhamento e gestão térmica.
- **EMP:** reduz temporariamente sensores e módulos eletrônicos; não pode retirar totalmente a capacidade de jogar.

### 7.4 Explosivos e área
- **Bomba de proximidade:** detona perto de alvo ou região.
- **Carga nuclear:** grande área e dano elevado, rara, anunciada e com contrajogo.
- **Bomba de fragmentação:** espalha submunições contra regiões e estruturas.
- **Mina orbital:** ocupa região e detona sob condição de proximidade; pode ser detectada e removida.
- **Carga sísmica:** transmite dano à crosta; não destrói automaticamente o núcleo.

### 7.5 Gravitacionais e controle
- **Bomba gravitacional:** altera trajetórias numa região por duração limitada.
- **Poço de gravidade:** atrai projéteis ou unidades; consome energia e pode ser sobrecarregado.
- **Emissor de repulsão:** empurra objetos próximos numa janela curta.
- **Âncora orbital:** altera velocidade ou fase orbital de alvo permitido; efeito limitado e caro.
- **Distorcedor de maré:** prejudica estruturas expostas; efeito anunciado e lento.

### 7.6 Defesa e contramedidas
- **Canhão antiaéreo:** tenta destruir ameaças dentro de alcance e arco.
- **Interceptor:** projétil defensivo contra munições elegíveis.
- **Escudo direcional:** concentra proteção num arco.
- **Escudo total:** proteção ampla com alto consumo e risco de sobrecarga.
- **Blindagem reativa:** reduz parte do primeiro impacto numa região.
- **Isca térmica/eletrônica:** desvia armas guiadas compatíveis.
- **Campo de dispersão:** aumenta erro de armas que atravessam a área.
- **Reparador automatizado:** recupera estruturas lentamente, consumindo recursos.

Toda arma ofensiva precisa de limitação ou resposta. Armas avançadas devem trocar alcance, precisão, custo, área, recarga ou risco, e não apenas superar as básicas. Armas de destruição em massa exigem aviso e oportunidade real de resposta. Efeitos de controle não podem bloquear ações por vários turnos sem contrajogo.

## 8. Defesa automática

Defesas automáticas não consomem a ação principal, mas possuem munição, energia, alcance, arco e recarga. O jogador define política: conservar munição, priorizar mísseis, proteger estruturas críticas ou defender o planeta.

A prioridade sugerida é ameaça de impacto iminente e dano alto, depois ameaças menores. A interface registra qual defesa tentou interceptar e por que teve sucesso ou falhou. Defesas não podem interceptar tudo: saturação, ângulo, distância e recarga criam vulnerabilidades.

## 9. Unidades de combate

Unidades entram depois do combate planetário básico.

| Unidade | Papel | Limitação/contrajogo |
|---|---|---|
| Satélite de reconhecimento | revela posições e melhora previsão | frágil e vulnerável a armas antissatélite |
| Satélite de comunicação | mantém coordenação e sensores | alvo prioritário, sem função ofensiva |
| Plataforma de armas | adiciona fogo orbital | cara, lenta e com arco limitado |
| Interceptor orbital | caça mísseis e projéteis | munição e alcance limitados |
| Mina orbital | nega passagem | pode ser detectada e removida |
| Drone de ataque | ataca unidades expostas | pouca resistência e autonomia |
| Nave de escolta | protege cargueiros e unidades | dano ofensivo moderado |
| Nave de combate | combate entre naves | custo e manutenção altos |
| Cargueiro | transporta recursos e unidades | baixa defesa, precisa de escolta |
| Nave de reparo | recupera casco e estruturas | fraca sob fogo concentrado |

Atributos possíveis: casco, escudo, velocidade, aceleração, sensores, alcance de armas, carga, combustível/energia, custo e assinatura. Nem toda unidade precisa de todos os atributos.

Movimento é feito por destino ou região de patrulha. A prévia mostra trajetória, ETA, risco de interceptação e consumo. Mudanças de curso podem exigir ação ou combustível. Não permitir teletransporte sem tecnologia ou estrutura explicativa.

## 10. Combate entre frotas

Frotas agrupam unidades com ordens comuns, mantendo atributos individuais.

Ordens: atacar alvo, escoltar, interceptar, patrulhar, bloquear rota, retirar-se e defender instalação.

Resolução:
1. Detectar contato conforme sensores e ocultação.
2. Determinar alcance, linha de visada e iniciativa pela posição.
3. Aplicar salvas e defesas.
4. Resolver danos e perdas.
5. Permitir retirada ou perseguição conforme velocidade e combustível.

A primeira versão pode resolver uma troca de salvas por ordem, com resumo e inspeção dos resultados. Combate em tempo real não é obrigatório.

## 11. Objetivos e condições de vitória

### 11.1 Condições
- **Aniquilação:** destruir o núcleo do planeta principal adversário.
- **Conquista:** capturar e manter objetivos estratégicos por rodadas definidas.
- **Supremacia orbital:** controlar pontos orbitais ou rotas essenciais.
- **Superioridade militar:** destruir ou forçar retirada das forças designadas.
- **Domínio econômico:** controlar extração e manter vantagem por período definido.
- **Evacuação/sobrevivência:** completar evacuação antes de evento cósmico.
- **Objetivo de missão:** proteger uma lua, destruir instalação ou escoltar cargueiro.

Cada partida escolhe uma condição principal e pode ter objetivos secundários. Não ativar todas simultaneamente sem clareza.

### 11.2 Derrota e empate
A derrota ocorre quando a condição principal adversária é cumprida. Perder o planeta principal pode significar derrota ou continuidade como força móvel, conforme o modo. Cada modo define limite de rodadas e desempate antes da partida; nunca decidir por sorte ou evento não anunciado.

## 12. Objetivos táticos em corpos menores

Luas, planetoides, asteroides e estações expandem o combate:
- controlar uma lua;
- proteger um extrator;
- capturar ou destruir radar orbital;
- manter rota de transporte;
- escoltar cargueiro;
- desativar plataforma de armas;
- ocupar planetoide;
- impedir instalação inimiga.

Cada objetivo precisa gerar recursos, visão, posição, pontuação ou condição de vitória. Não incluir objetivos decorativos sem consequência.

## 13. Efeitos temporários

| Efeito | Consequência | Resposta |
|---|---|---|
| EMP | reduz eficiência eletrônica por período curto | redundância ou blindagem |
| Sobreaquecimento | limita arma ou reator | pausa ou refrigeração |
| Incêndio | dano gradual a estrutura exposta | reparo e supressão |
| Sensores travados | reduz precisão e detecção | sensores redundantes ou reposicionamento |
| Interferência de guiagem | reduz eficiência de mísseis | orientação alternativa ou saturação |
| Instabilidade orbital | aumenta risco de colisão/perda de posição | propulsão corretiva ou retirada |
| Dano de casco | reduz integridade da unidade | reparo ou retirada |
| Região contaminada | impede construção/extração temporariamente | limpeza ou isolamento |

Todo efeito tem duração, intensidade, contrajogo e indicador visual. Efeitos idênticos não acumulam indefinidamente.

## 14. Informação e interface de combate

O jogador deve saber o que pode atingi-lo, quando, qual defesa pode responder, quanto custa agir e qual contrajogo existe.

HUD:
- integridade, escudo e recursos;
- armas disponíveis, recarga e munição;
- estado de unidades e estruturas;
- previsão de trajetória e riscos;
- ameaças detectadas;
- objetivos e progresso;
- registro resumido da última resolução.

Alertas críticos precisam ser visuais e textuais, não apenas sonoros. Informação confirmada, estimada e desconhecida deve ser distinguida.

## 15. Modos de jogo

- **Duelo planetário:** 1 contra 1, um planeta principal por jogador, artilharia e vitória por núcleo. Primeiro modo do protótipo.
- **Conquista orbital:** controle de luas, satélites, estações e pontos de passagem.
- **Guerra de sistemas:** múltiplos planetas, luas, planetoides, frotas e logística.
- **Sobrevivência cósmica:** sobreviver, evacuar ou preservar instalações durante ameaça ambiental; cooperativo ou assimétrico.

Não lançar todos juntos. O duelo valida o núcleo.

## 16. Balanceamento e integridade competitiva

- Condições equivalentes no modo simétrico.
- Mapas assimétricos compensam recursos, distância e objetivos.
- Nenhuma defesa bloqueia indefinidamente uma categoria inteira de arma.
- A economia não cria snowball inevitável após pequena vantagem.
- Aleatoriedade é reproduzível por seed e exposta como dispersão conhecida.
- Regras, mapa, tecnologias e especializações são exibidos antes da partida.
- Balanceamento depende de telemetria e testes.

## 17. Fases de implementação

**P0 — Combate planetário mínimo:** turnos alternados, uma ação principal, canhão cinético, mira, trajetória gravitacional, prévia, colisão, escudo, integridade e vitória por núcleo.

**P1 — Combate planetário tático:** canhão pesado, foguete, laser, munição, recarga, defesas, dano localizado, crateras, atmosfera e registro de combate.

**P2 — Unidades orbitais:** satélite de reconhecimento, interceptor, mina, plataforma, movimento e interceptação simplificados.

**P3 — Frotas e objetivos:** cargueiros, escoltas, ordens de frota, captura de luas/planetoides e mineração disputada.

**P4 — Arsenal avançado:** EMP, explosivos, armas gravitacionais, tecnologias e contramedidas.

**P5 — Multiplayer:** salas, reconexão, validação autoritativa e ranking, somente após estabilidade offline.

## 18. Arquitetura lógica recomendada

Separar regras e dados da apresentação. Componentes sugeridos:
- CombatMatch: estado e regras da partida.
- TurnManager: ordem, fases e ações.
- ActionValidator: custo, alcance, alvo e requisitos.
- CombatResolver: ações e danos.
- WeaponDefinition: dados de cada arma.
- ProjectileSimulator: trajetória e colisões.
- DefenseController: interceptação e respostas automáticas.
- UnitController: estado e ordens de unidades.
- FleetController: composição e ordens de frota.
- ObjectiveManager: captura, pontuação e vitória.
- CombatLog: histórico de ações.
- CombatHUD: interface e prévias, sem conter regras.

No Godot, armas, unidades, tecnologias e cenários podem ser Resources ou arquivos de dados. A lógica deve ser testável sem renderizar a cena.

## 19. Critérios de aceitação

- Uma partida de duelo pode começar, ser jogada e terminar offline.
- Ação inválida não consome recursos nem altera estado.
- Ação aceita consome custos uma única vez.
- Trajetória prevista coincide com disparo real dentro da tolerância definida.
- Defesas respeitam alcance, recarga, munição e prioridade.
- Dano afeta camadas corretas e fica registrado.
- Ameaças e consequências relevantes são comunicadas.
- Toda arma possui contrajogo identificável.
- Objetivos atualizam progresso e vitória corretamente.
- Mesmo estado e sequência de comandos produzem o mesmo resultado.
- Ações essenciais são acessíveis por toque, sem hover ou precisão extrema.

## 20. Decisões em aberto

Precisam de protótipo ou decisão antes da implementação ampla: duração do turno online; modo simultâneo; ações especiais por turno; valores de dano, alcance, recarga e custo; tamanho de frota; escala temporal de viagens; ataques durante movimento; captura de planetas e luas; condições de vitória de cada modo; limites de rodada e desempate; informações públicas/estimadas/ocultas; máximo de corpos e unidades com física ativa no Android.

**Regra de escopo:** o combate planetário precisa ser divertido e estável com uma arma antes de receber o arsenal completo. Combate orbital e frotas são expansões do mesmo sistema, não requisitos do primeiro protótipo.


## Documento complementar: naves, frotas e guerra orbital

As classes de naves, movimentação, formação, resolução de batalhas entre frotas, logística, captura e IA de frota estão detalhadas em [NAVES_FROTAS_E_GUERRA_ORBITAL.md](NAVES_FROTAS_E_GUERRA_ORBITAL.md). O documento complementa as regras gerais de combate aqui descritas e estabelece uma implementação progressiva para Android.


## Documento complementar: inteligência artificial e facções

A tomada de decisão estratégica, a seleção de objetivos, a composição de frotas, a diplomacia e a adaptação das facções estão detalhadas em [IA_E_FACOES.md](IA_E_FACOES.md). Este documento define como a IA escolhe agir; as regras de combate aqui descritas definem o que ela pode efetivamente fazer.


## Documento complementar: condições de vitória e modos de jogo

As condições de vitória, objetivos secundários, pontuação, desempates e regras de cada modo estão detalhados em [CONDICOES_DE_VITORIA_E_MODOS.md](CONDICOES_DE_VITORIA_E_MODOS.md). Este documento define os critérios de encerramento; aqui permanecem as regras de combate e execução tática.

## 13. Contrato aprovado de trajetória, dano, escudos e reparo

O cálculo de projéteis usa as unidades internas UW, UM e segundos de simulação. A aceleração gravitacional é a soma contínua da estrela e dos planetas. A integração inicial usa RK4 com passo fixo de 1/60 s. A detecção de colisão é contínua entre posições consecutivas e considera o movimento dos corpos, impedindo que projéteis rápidos atravessem superfícies.

A prévia de mira, a execução do disparo e a busca de mira da IA chamam o mesmo simulador, com o mesmo estado inicial, integrador, passo, parâmetros e regras de colisão. Resultados idênticos devem ser reproduzíveis.

Para planetas, o dano atinge primeiro o escudo e depois o núcleo. O escudo pode iniciar recarga depois de uma rodada completa sem receber dano, consumindo Energia no fechamento de rodada; qualquer novo dano reinicia a espera. O núcleo não se regenera passivamente.

Reparar o núcleo é uma ação principal, custa Metal e Energia, recupera uma quantidade limitada e respeita o máximo de integridade e intervalo de reutilização configurado. Não é possível reparar um núcleo já destruído. A taxa de recarga, custos e quantidade restaurada são parâmetros de balanceamento, não números fixos neste documento.

Estruturas individuais não recebem dano automaticamente por esta regra planetária básica. Quando casco de naves, módulos e estruturas individuais forem habilitados, cada categoria terá camadas e regras de reparo próprias. O contrato completo e os testes de aceitação estão em `ESPECIFICACOES_TECNICAS_CENTRAIS.md`.
