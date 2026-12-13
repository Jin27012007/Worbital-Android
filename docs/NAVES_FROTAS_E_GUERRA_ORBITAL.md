# ASTRAL FRONT — Naves, Frotas e Guerra Orbital

> Documento complementar ao SISTEMA_DE_COMBATE.md e ao DINAMICA_ORBITAL_E_CORPOS_MENORES.md. Define classes de naves, papéis, atributos, movimentação, formação, logística, combate entre frotas e controle de espaço orbital. Números de capacidade e desempenho são parâmetros provisórios de design.

## 1. Princípios de projeto

As naves devem ampliar o jogo estratégico, não substituir os planetas como centro da experiência. Cada classe precisa ter função distinta, vulnerabilidades e custo de oportunidade.

Princípios:
- Nenhuma nave é boa em tudo.
- Frota é uma composição de funções, não uma pilha de unidades idênticas.
- Movimento orbital é planejado por ordens e previsões, não por pilotagem manual em tempo real.
- Naves precisam de suporte, reparo, combustível/energia e rotas logísticas.
- Perder uma batalha deve ter consequências, mas não eliminar automaticamente toda a capacidade de recuperação do jogador.
- A escala de frota precisa ser legível em telas Android.

## 2. Classes de naves

### 2.1 Reconhecimento e sensores

**Sonda de reconhecimento**
- Barata, descartável e de longo alcance.
- Revela composição aproximada de corpos, recursos ou presença de unidades.
- Não possui armamento relevante.
- Contrajogo: assinatura detectável, pouca resistência e possibilidade de interceptação.

**Corveta de reconhecimento**
- Nave rápida com sensores superiores.
- Identifica frotas e acompanha movimentos por um período.
- Pode marcar um alvo para melhorar a estimativa de tiro de aliados.
- Contrajogo: fragilidade e dependência de distância segura.

**Nave de vigilância**
- Plataforma de sensores de longo alcance e análise de assinaturas.
- Mantém uma região monitorada e pode detectar aproximações.
- É lenta e valiosa; precisa de escolta.

### 2.2 Escolta e interceptação

**Caça espacial**
- Unidade pequena e rápida para perseguir drones, sondas e alvos frágeis.
- Opera em esquadrões representados como uma unidade agrupada.
- Pouca resistência e autonomia limitada.

**Interceptador**
- Especializado em destruir mísseis, drones e caças.
- Alta aceleração e armas de curto alcance.
- Pouca eficácia contra naves pesadas e instalações fortificadas.

**Corveta de escolta**
- Protege cargueiros, naves de reparo e unidades de suporte.
- Possui defesa antiaérea e armamento leve.
- Não deve vencer sozinha uma fragata ou cruzador.

### 2.3 Combate de linha

**Fragata**
- Unidade de combate versátil e relativamente econômica.
- Pode carregar armas cinéticas, mísseis ou defesa de ponto.
- Forma a base das frotas iniciais.
- Não domina funções especializadas.

**Contratorpedeiro**
- Especializado em interceptar mísseis, caças e naves rápidas.
- Boa defesa de ponto e sensores de combate.
- Menos eficiente contra estruturas planetárias e naves muito blindadas.

**Cruzador**
- Nave de linha pesada, com boa capacidade ofensiva e defensiva.
- Pode carregar armamento de médio/longo alcance.
- Cara, lenta e dependente de apoio logístico.

**Encouraçado**
- Grande plataforma de armas e blindagem.
- Excelente em confrontos frontais e bombardeio de alvos grandes.
- Muito caro, lento, detectável e vulnerável a ataques coordenados, minas e sabotagem logística.
- Não deve ser uma unidade invencível ou necessária em toda partida.

### 2.4 Ataque e bombardeio

**Bombardeiro**
- Especializado em atacar estruturas, plataformas e instalações de superfície.
- Precisa aproximar-se do alvo e é vulnerável a interceptadores.
- Não deve substituir artilharia planetária de longo alcance.

**Nave de ataque de precisão**
- Carrega munições especializadas contra subsistemas, sensores ou escudos.
- Alto valor tático, mas estoque limitado e baixa resistência.

**Nave de assalto**
- Transporta unidades de ocupação para capturar estações, luas ou instalações.
- Não conquista automaticamente um planeta inteiro; exige objetivo e defesa local.
- Precisa de escolta e janela segura para desembarque.

### 2.5 Logística e suporte

**Cargueiro**
- Transporta Metal, Cristal, munição, módulos e unidades leves.
- Capacidade de carga alta, defesa baixa.
- Pode transferir recursos apenas em pontos de entrega compatíveis.
- Perder um cargueiro pode fazer a carga ser perdida ou parcialmente recuperada, conforme cenário.

**Petroleiro/transportador de propelente**
- Reabastece naves que usam propelente ou combustível de manobra.
- Não é obrigatório se o modelo de viagem usar apenas Energia; escolher uma economia de propulsão consistente antes da implementação.

**Nave de reparo**
- Recupera casco e módulos de unidades aliadas.
- Exige recursos e tempo; reparos durante combate são limitados.
- Vulnerável e prioritária para ataques inimigos.

**Nave de salvamento**
- Recupera destroços e parte dos recursos após batalha.
- Precisa permanecer na região e pode ser atacada.
- Não recupera automaticamente toda a carga perdida.

**Nave-colônia**
- Transporta módulos e equipes para estabelecer uma base em corpo compatível.
- Cara, lenta e sem capacidade de combate relevante.
- Colonização exige local apropriado, recursos e condição de segurança.

## 3. Atributos de cada nave

Toda definição de nave deve incluir os atributos relevantes:
- classe e função;
- custo de fabricação em Metal, Energia e Cristal;
- tempo de construção;
- casco e blindagem;
- escudo, se houver;
- velocidade orbital e capacidade de manobra;
- alcance de sensores e assinatura detectável;
- armamentos, alcance, munição e recarga;
- capacidade de carga;
- autonomia ou recurso de propulsão, se aplicável;
- custo de manutenção;
- tamanho de formação;
- requisitos tecnológicos e estrutura de construção;
- resistência a classes de dano;
- capacidade de reparo ou suporte.

Não atribuir valores idênticos a todas as classes. A ficha deve mostrar apenas atributos relevantes para a função da nave.

## 4. Movimento e navegação

### 4.1 Ordens de movimento

O jogador escolhe um destino, corpo celeste, ponto orbital ou região de patrulha. O sistema calcula:
- rota estimada;
- tempo de chegada;
- custo de propulsão;
- risco de interceptação;
- corpos que podem bloquear ou perturbar a trajetória;
- possibilidade de alcançar o destino com a autonomia atual.

A ordem pode ser:
- mover para órbita de um planeta;
- aproximar-se de uma lua;
- patrulhar região;
- interceptar uma frota detectada;
- escoltar unidade;
- retirar-se para uma órbita segura;
- aguardar em formação.

### 4.2 Modelo de movimento por fases

**Primeiro estágio:** movimento por nós orbitais e tempos de viagem simplificados. A nave transita entre órbitas e regiões predefinidas; o jogador vê a rota e o ETA.

**Estágio intermediário:** transferências orbitais com janelas de partida, velocidade relativa e custo de manobra.

**Estágio avançado:** propulsão contínua simplificada, interceptação de trajetórias e alterações de curso.

Não usar aceleração newtoniana completa para cada nave no primeiro protótipo. A jogabilidade precisa ser previsível e o custo computacional controlado.

### 4.3 Interceptação

Interceptar uma unidade não significa escolher sua posição atual. O sistema calcula onde o alvo poderá estar na chegada.

- A previsão apresenta uma área ou janela de interceptação.
- Alvos rápidos podem escapar se a nave atacante não tiver velocidade ou sensores suficientes.
- A ordem de interceptação pode falhar se o alvo mudar de rota, salvo se a nave atacante tiver capacidade de correção.
- A interface mostra confiança da previsão e condições que podem invalidá-la.

### 4.4 Retirada e perseguição

- Retirada é uma ordem válida, não um sinal de derrota automática.
- Uma nave só escapa se conseguir abrir distância e alcançar uma região segura.
- Naves mais rápidas podem perseguir, mas precisam considerar combustível, risco e apoio inimigo.
- Unidades incapacitadas podem ser capturadas, abandonadas ou destruídas conforme as regras do modo.

## 5. Formações e composição de frota

Formações oferecem bônus situacionais e vulnerabilidades. Não devem funcionar como multiplicadores gratuitos permanentes.

| Formação | Benefício | Vulnerabilidade |
|---|---|---|
| Linha | concentra fogo frontal e defesa de ponto | flancos expostos e pouca flexibilidade |
| Escolta | protege cargueiros e suporte | menor eficiência ofensiva |
| Dispersa | reduz dano de área e saturação | menor concentração de fogo |
| Lança | favorece avanço e interceptação | laterais e retaguarda vulneráveis |
| Defesa orbital | protege uma instalação ou corpo | pouca capacidade de perseguição |
| Retirada | prioriza sobrevivência e velocidade | reduz capacidade de ataque |

Regras:
- A formação é escolhida como ordem de frota.
- A composição real limita a formação; não é possível formar uma linha de encouraçados sem naves compatíveis.
- Perdas podem quebrar a formação e reduzir seus benefícios.
- Mudar formação durante combate pode consumir uma ordem ou ação, conforme modo.
- A formação não substitui posicionamento e alcance.

## 6. Resolução de batalhas entre frotas

### 6.1 Fases de combate

1. **Detecção:** determinar quais unidades identificam o contato.
2. **Aproximação:** verificar distância, velocidade relativa e possibilidade de retirada.
3. **Posicionamento:** aplicar formação, orientação e cobertura.
4. **Salva inicial:** unidades com alcance e linha de tiro atacam.
5. **Defesa:** escudos, interceptores, contramedidas e escoltas respondem.
6. **Dano:** resolver casco, módulos e destruição de unidades.
7. **Reavaliação:** permitir retirada, perseguição ou continuação na próxima janela de combate.

### 6.2 Prioridade de alvos

O jogador pode definir doutrina de alvo:
- ameaças de maior dano;
- unidades de suporte;
- cargueiros e logística;
- sensores e comunicação;
- naves mais frágeis;
- alvo designado manualmente.

A prioridade orienta a IA de combate, mas não garante que todas as armas consigam atingir o mesmo alvo. Alcance, linha de visada, munição e classe de arma continuam valendo.

### 6.3 Dano e incapacitação

- Dano de casco reduz integridade geral.
- Módulos podem ser danificados separadamente em classes grandes, se a interface conseguir comunicar isso.
- Uma nave crítica pode perder velocidade, sensores ou armas antes de ser destruída.
- Não adicionar subsistemas detalhados a todas as naves no MVP.
- A nave destruída pode gerar destroços e carga recuperável limitada.

### 6.4 Resultado e relatório

Após a batalha, apresentar:
- unidades participantes;
- unidades destruídas, danificadas e retiradas;
- munição e recursos consumidos;
- dano causado e recebido;
- cargueiros ou carga perdidos;
- objetivos capturados ou perdidos;
- destroços e oportunidades de salvamento.

O relatório deve ser curto por padrão, com opção de expandir detalhes.

## 7. Defesa orbital e proteção de instalações

Instalações orbitais e corpos estratégicos podem ser protegidos por:
- plataformas de armas;
- satélites de alerta;
- minas;
- interceptores;
- campos de escudo;
- patrulhas de escolta;
- sensores e redes de comunicação.

A defesa precisa de cobertura e limite:
- cada instalação tem arco, alcance e capacidade de resposta;
- sistemas dependem de Energia, munição ou conexão logística;
- ataques por múltiplos vetores podem saturar defesas;
- estruturas podem ser atacadas diretamente quando detectadas e dentro de alcance;
- perder sensores pode reduzir a capacidade de antecipar ameaças.

## 8. Captura e ocupação

Capturar um corpo ou instalação requer mais do que vencer a batalha espacial.

### 8.1 Estações e plataformas
- Desativar ou reduzir a defesa local.
- Enviar nave de assalto ou equipe de ocupação.
- Manter presença por uma fase de controle.
- Reparar e reativar instalações para obter seus benefícios.

### 8.2 Luas e planetoides
- Verificar se o corpo comporta ocupação permanente.
- Transportar equipe, estruturas básicas e suprimentos.
- Garantir uma órbita de acesso e segurança local.
- Completar instalação de base ou posto avançado.
- Defender a colônia durante a fase inicial.

### 8.3 Planetas
Conquista planetária não deve ser resolvida por uma única nave. Pode exigir superioridade orbital, neutralização de defesas, transporte de unidades e objetivo de campanha. No modo duelo planetário, a condição padrão continua sendo destruir o núcleo, não capturar o planeta.

## 9. Logística, carga e manutenção

- Cargueiros têm capacidade limitada e precisam de rota de ida e volta.
- Carga deve ser registrada por tipo e quantidade.
- Transferências ocorrem apenas em órbitas, estações ou instalações compatíveis.
- Bloqueios podem interromper rotas e atrasar construção ou reparo.
- Naves consomem manutenção em intervalos definidos; a manutenção deve ser visível antes da fabricação.
- Naves sem suprimento podem perder eficiência, ficar imobilizadas ou precisar de resgate, conforme classe.
- Evitar transformar logística em microgerenciamento de cada unidade: usar rotas e contratos de suprimento para grupos.

## 10. Construção e limites de frota

- Naves são fabricadas em estaleiros ou estruturas equivalentes.
- Cada estaleiro tem fila e capacidade de produção.
- O limite de frota pode depender de capacidade logística, não de um número arbitrário de unidades.
- Naves grandes ocupam mais capacidade de manutenção e construção.
- Perder um estaleiro não destrói automaticamente naves já construídas, mas limita reposição e reparo.
- O jogador vê custo, tempo e manutenção antes de iniciar fabricação.

## 11. Contrajogo e equilíbrio por classe

| Ameaça | Resposta principal |
|---|---|
| Caças e drones | interceptadores, defesa de ponto e dispersão |
| Mísseis | interceptores, iscas, sensores e saturação defensiva |
| Bombardeiros | caças, corvetas e defesas orbitais |
| Fragatas | cruzadores, posição e concentração de fogo |
| Encouraçados | ataques coordenados, minas, sabotagem logística e retirada |
| Cargueiros | interceptação, bloqueio e ataques a rotas |
| Sensores | ocultação, interferência ou destruição da plataforma |
| Minas | reconhecimento, varredura e desvio de rota |
| Plataformas orbitais | bombardeio, ataque de precisão ou bloqueio de suprimento |

Nenhuma resposta deve ser universal. Uma frota precisa combinar funções e aceitar pontos fracos.

## 12. Interface de frota em Android

A tela de frota deve mostrar:
- composição e estado das naves;
- formação atual;
- ordem ativa;
- destino e ETA;
- alcance de sensores;
- munição, manutenção e carga;
- risco de interceptação;
- alertas de contato e bloqueio.

Interações:
- selecionar nave individual ou grupo;
- criar/editar frota;
- definir formação;
- escolher ordem;
- designar alvo ou região;
- confirmar rota;
- consultar prévia de combate.

A lista de unidades deve complementar a seleção no mapa. Não exigir toque preciso em ícones minúsculos.

## 13. IA de frota

A IA deve avaliar objetivos e riscos em vez de atacar sempre a unidade mais próxima.

Prioridades gerais:
1. Evitar perder unidades essenciais sem benefício proporcional.
2. Proteger cargueiros e suporte quando necessário.
3. Defender objetivos de vitória.
4. Explorar vantagem de alcance ou velocidade.
5. Recuar quando a frota estiver em desvantagem clara.
6. Atacar logística inimiga quando isso interromper a capacidade adversária.

Personalidades podem alterar preferência de risco:
- Cautelosa: preserva unidades e evita combate desfavorável.
- Agressiva: busca contato e tenta concentrar fogo.
- Defensiva: mantém posições e protege instalações.
- Oportunista: ataca cargueiros, sensores e unidades isoladas.
- Estratégica: prioriza objetivos e logística de longo prazo.

A personalidade muda prioridades, não concede bônus ocultos de dano ou precisão.

## 14. Etapas de implementação

**P0 — Protótipo orbital:** uma nave de reconhecimento movendo-se entre dois pontos orbitais, com rota e ETA.

**P1 — Unidades básicas:** sonda, corveta de escolta, fragata, cargueiro e interceptor; atributos e ordens.

**P2 — Combate de frota:** detecção, aproximação, salvas, defesa, dano e relatório.

**P3 — Logística:** carga, rotas, manutenção, reparo e bloqueio.

**P4 — Captura e operações:** assalto a estação, ocupação de lua/planetoide e defesa local.

**P5 — Classes avançadas:** cruzador, encouraçado, bombardeiro, nave de reparo e salvamento.

**P6 — IA e modos avançados:** personalidades, doutrinas, campanha e multiplayer.

## 15. Critérios de aceitação

- O jogador consegue emitir uma ordem de movimento e visualizar rota, custo e ETA.
- A nave chega ao destino de forma determinística.
- Uma frota pode ser criada, receber formação e executar uma ordem conjunta.
- Combates resolvem detecção, alcance, salvas, defesa e dano de forma reproduzível.
- Naves de suporte têm valor claro, mas vulnerabilidades reais.
- Cargueiros transportam carga e podem ser escoltados ou interceptados.
- Captura exige presença, suprimento e objetivo, não apenas proximidade.
- A interface permite controlar uma frota sem selecionar cada nave repetidamente.
- A simulação mantém desempenho adequado em Android com limite definido de unidades ativas.

## 16. Decisões reservadas para prototipagem

- Quantidade de classes no primeiro modo orbital.
- Unidade de custo para propulsão e manutenção.
- Escala de velocidade e tempo de viagem.
- Tamanho máximo de frota e grupos.
- Se formações alteram atributos ou apenas prioridades posicionais.
- Quantidade de subsistemas danificáveis por classe.
- Duração e custo de bloqueios.
- Regras de ocupação e captura.
- Limite de unidades com simulação individual no Android.

**Regra de escopo:** começar com poucas classes que se complementam. Uma sonda, uma escolta, uma fragata, um cargueiro e um interceptor já permitem testar reconhecimento, proteção, combate, logística e contramedidas. As classes pesadas entram quando esse ciclo estiver divertido e estável.
