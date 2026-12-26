# Bíblia Técnica de Game Design (`GDD.md`)

Este documento funciona como uma **Bíblia Técnica de Game Design (`GDD.md`)** pensada para ser salva direto na raiz do seu repositório e consumida pelo **Antigravity IDE** junto ao **Godot v4.8** (renderizador *Compatibility* / OpenGL 3.3). Tudo é **data-driven** (em `.json` ou `.tres`) para que a engine gerencie combate, ondas, mercado e interações elementais sem código preso a classes específicas, permitindo escalar da fatia jogável inicial até toda a árvore **8 Raízes → 20 Classes → 60 Especializações**.

---

## 1. Visão Macro e Loop Principal (1 Mapa · Ondas · Mercado)

**Fantasia Central:** Um *dungeon-arena* 3D em terceira pessoa com controle estilo WoW, onde o foco está na **leitura de espaço, sinergia elemental de superfície e escolhas de build/mercado** entre ondas crescentes.

### Ciclo de Partida (Loop Fechado)
1. **Menu Mínimo (`Boot → Classe → Especialização`):** câmera orbital 3D lenta sobre o santuário vazio. O jogador escolhe uma Classe Base e uma das **3 Especializações** (*Aprofundamento*, *Inversão* ou *Tradução*), vendo na hora os 6 eixos, o recurso e a habilidade assinatura. Clique em **`JOGAR`**.
2. **Onda 0 (Preparação e Mercado Aleatório):** o personagem nasce com equipamento inicial + `100 Ouro`. O **Mercado Aleatório** já está aberto/interagível (4 ofertas sorteadas + opção de *reroll*). Sem cronômetro forçado — o jogador lê os itens, compra/equipa e aperta **`INICIAR ONDA 1`**.
3. **Fase de Combate (Onda N):** inimigos emergem dos 4 portais periféricos com telegrafação prévia (`2.0s`). O combate exige *aggro*/posicionamento, interrupção de *casts*, controle de terreno, combos elementais e gestão de recurso.
4. **Intervalo de Onda (Recompensa):** ao abater o último inimigo, aplica-se cura parcial (`+35% HP`), entrega de `Bônus de Onda` (Ouro + EXP), queda garantida de baú nas ondas 3, 5, 8 e 10, e o Mercado **reabastece automaticamente** com itens novos escalados ao nível/onda.
5. **Marcos de Chefe e Loop Infinito:** Mini-Boss na **Onda 5** e Boss Final (*Guardião do Nexus*) na **Onda 10** (com opção de continuar em modo *Endless* ou reiniciar run).

---

## 2. Controles, Câmera e Mira (Padrão WoW 3D)

| Entrada | Ação | Regra Técnica Crítica |
| :--- | :--- | :--- |
| **`W A S D`** | Movimento horizontal relativo à câmera (`Yaw`). | Rotaciona suavemente o tronco na direção do movimento (ou mantém *strafe* voltado ao alvo durante ataque básico). |
| **Botão Direito (segurar + arrastar)** | Orbita câmera (`Yaw`/`Pitch` limitado entre `15°` e `72°`). | Oculta/trava cursor temporariamente (`Input.MOUSE_MODE_CAPTURED`) e libera ao soltar. |
| **Scroll do Mouse** | Zoom suave da câmera (`7m` a `26m`). | `SpringArm3D` com máscara apenas para o cenário (evita atravessar paredes/pilares). |
| **Botão Esquerdo no Mundo** | Seleciona inimigo / interage com Baú, Portal ou Mercador. | Raycast na camada específica; clicar no inimigo já seleciona alvo e ativa o **auto-ataque** (com perseguição automática opcional ou alerta de alcance). |
| **`Tab`** | Alterna alvo inimigo mais próximo no cone frontal. | Ordena por distância + estar dentro do frustum da câmera. |
| **`[A]` (ou clique duplo / auto)** | Ataque Básico da classe ativa. | Dispara automaticamente quando há alvo válido no `range`, respeitando `velocidade_ataque`. |
| **`[1]` `[2]` `[3]` `[4]` `[5]`** | Skills da classe (`1–4`) + Assinatura da Spec (`5`). | `[5]` é desbloqueada no início ou no Nível 2. Se for *Ground-Target*, ativa retículo antes de disparar. |
| **`Botão Esq.` (em Ground-Target)** | Confirma lançamento da magia no ponto exato do retículo. | **Botão Direito** ou **`Esc`** cancela o retículo sem gastar mana nem *cooldown*. |
| **`[Q]` `[E]`** | Consumível de Poção / Interação contextual (Baú/Mercado). | `E` abre o painel mais próximo quando fora de combate. |
| **`[I]` / `[C]` / `[T]`** | Inventário · Ficha/Status · Telemetria de Balanço. | Podem pausar parcialmente em modo solo ou ficar translúcidos em combate. |

### Regra de Alcance (Antidesconfiguração)
* **Medição obrigatória em plano XZ descontando raios:**
  $$\text{distancia\_efetiva} = \text{length}(\mathbf{p}_{\text{player},xz} - \mathbf{p}_{\text{alvo},xz}) - r_{\text{player}} - r_{\text{alvo}}$$
* **Faixas padronizadas:**
  * Corpo a corpo: **`4.2m`**
  * Médio alcance: **`14.0m`**
  * Longo alcance: **`18.0m`**
* **Feedback imediato:** se o retículo de magia no chão estiver fora do alcance, ele muda para **vermelho** (ou trava no limite máximo em modo *clamp* configurável); botões de skill ficam com borda vermelha se o alvo atual estiver fora de alcance ou sem recurso.

### Camadas de Física (`Collision Layers` — Obrigatório no Godot)
Definir corretamente evita que o clique do mouse erre inimigos atrás de zonas elementais ou bata no retículo.

| Layer | Nome | Uso |
| :---: | :--- | :--- |
| `1` | `WorldStatic` | Chão, paredes, pilares (bloqueia movimento, câmera e projéteis). |
| `2` | `Player` | Corpo do jogador (colide com `WorldStatic` e `Enemies` via *soft separation*). |
| `3` | `Pets` | Invocações aliadas (mesmo comportamento de separação; ignoram projéteis aliados). |
| `4` | `Enemies` | Criaturas e bosses (targetável por `Raycast` de clique). |
| `5` | `Interactables` | Baús, Mercador, Altar (targetável por clique e proximidade `E`). |
| `6` | `GroundRaycast` | Plano invisível ou malha limpa só do chão para projetar retículo de magia (nunca pega paredes altas nem criaturas). |
| `7` | `Surfaces` | `Area3D` de superfícies elementais (não bloqueia clique nem movimento). |
| `8` | `Projectiles` | Projéteis ativos (ignora camada do próprio remetente). |

---

## 3. Sistema de Habilidades, Tempo de Ação e Targeting

Toda habilidade é definida por dados — nenhuma lógica hardcoded por nome de skill.

### Os 6 Modos de Targeting
1. **`self`**: aplica buff, escudo, metamorfose ou pulso instantâneo no próprio jogador.
2. **`unit_enemy`**: exige alvo inimigo selecionado (`dist <= range`).
3. **`unit_ally_or_self`**: cura/escudo no pet/aliado selecionado ou no próprio jogador por padrão.
4. **`ground_aoe`**: exibe retículo circular (`radius`) seguindo `GroundRaycast`; cria impacto imediato, `Terrain` persistente ou teleporte de invocação.
5. **`ground_cone_or_line`**: projeta cunha (`angle`, `range`) ou reta a partir do jogador na direção do cursor no chão.
6. **`pet_command`**: direciona o *Pet*/Colosso para atacar/reposicionar num ponto ou alvo.

### Ritmo de Combate (WoW Feel)
* **GCD (Global Cooldown):** `1.0s` base (reduzido por `aceleracao`, piso mínimo de `0.65s`). Habilidades marcadas como `off_gcd: true` (interrupções emergenciais, defensivos curtos, salto evasivo) quebram o GCD para permitir resposta reativa imediata.
* **Cast Bar & Cancelamento:** habilidades com `cast_time > 0` travam ou desaceleram movimento (salvo `cast_while_moving: true`) e exibem barra visível. Sofrer **`Interrupt`** cancela o cast e trava a escola/ação por `2.5s`.
* **Buff Queue (`Input Buffer`):** apertar a próxima skill nos últimos `0.2s` do GCD enfileira o disparo automaticamente para resposta fluida.
* **Game Feel Obrigatório:** *anticipation* (`0.08s`) + *follow-through* (`0.14s`) na arma/tronco, rastro em projéteis, flash branco em acerto (`0.07s`), *hitstop* local sutil (`0.03s` em críticos/execuções), *screen shake* curto proporcional ao peso da habilidade e texto flutuante projetado de 3D para 2D.

### Regras de Ameaça (`Aggro`), CC e Retorno Decrescente (DR)
* **Ameaça:** `threat += dano * mult_threat + cura_efetiva * 0.40 + bonus_provocacao`. Trocar de alvo exige `1.10x` (melee) ou `1.30x` (ranged) da ameaça do alvo atual, evitando *ping-pong* entre jogador e pet.
* **Provocação (`Taunt`):** iguala a ameaça ao topo `× 1.15` e força foco por `3.0–4.0s`.
* **CC com Retorno Decrescente (janela de `12s`):** 1º Hard CC = `100%` duração · 2º = `50%` · 3º = `25%` · 4º = Imune até resetar.
* **Chefes e Elites (Barra de Postura/Guarda):** imunes a `stun`/`root` total, mas **sempre** aceitam `Interrupt` durante *cast bars*; efeitos de CC acumulam dano na **Barra de Quebra**, e quando ela esvazia o chefe sofre `STAGGER` (pausa + `+25%` dano recebido por `4s`).

---

## 4. Motor de Interações Elementais e Superfícies

O sistema combina **Estados no Alvo** (`statuses`) com **Superfícies no Chão** (`Surfaces`, com `owner_team`, `priority`, `tick_rate`, `duration` e **`reaction_icd = 0.75s`** por par entidade-superfície para evitar loops infinitos de reação).

### Matriz de Reações Elementais

| Combinação (Aplicado + Existente) | Nome da Reação | Efeito Imediato & Persistente | Risco / Recompensa Tático |
| :--- | :--- | :--- | :--- |
| **`ÁGUA` + `RAIO`** | **Eletrificada** | Converte toda a poça por `2.5s`: dano elétrico contínuo, mini-stun (`0.4s`) no primeiro tick e **interrompe casts**. | Afeta **inimigos dentro da poça**; exige posicionamento de agrupamento. |
| **`ÁGUA` + `FOGO`** | **Vapor** | Consome a água, gera nuvem densa por `3.5s`: dano térmico bônus, lentidão (`-25%`) e redução de precisão inimiga (`-25%`). | Excelente proteção contra arqueiros/conjuradores, mas **apaga a poça**. |
| **`ÁGUA` + `GELO`** | **Piso Congelado** | Congela a zona por `4.0s`: `root` (`1.2s`) ao aplicar e lentidão severa (`-45%`). | Trava hordas em gargalos de pilares. |
| **`GELO` + `FOGO`** | **Choque Térmico** | Burst `1.5x` instantâneo e derrete o gelo virando **Água** (reabrindo combo com Raio/Gelo!). | Ciclo encadeável infinito se gerir o *cooldown*. |
| **`FOGO` + `VENENO`** | **Detonação Tóxica** | Consome veneno com explosão em área (`AoE`) + aplica **Queimadura** intensa (`DoT 5s`). | Alto dano em área, mas remove a redução de cura do veneno. |
| **`LUZ` + `SOMBRA`** | **Eclipse / Expurgo** | Causa dano verdadeiro leve, **remove 1 buff inimigo (`Purge`)** ou **1 debuff aliado (`Dispell`)**. | Ferramenta tática contra elites bufados. |
| **`ARCANO (Campo Nulo)` + Qualquer Hostil** | **Anulação** | Apaga imediatamente superfícies hostis na área (`Terrain Clear`). | Contador direto a chefes que sujam a arena. |
| **`POÇA ARCANA` + Mago Dono Dentro** | **Sifão de Fluxo** | Enquanto o jogador pisar na própria poça: **`+18 Fluxo/s`**, borda ciana sob os pés. | Obriga a escolher entre regenerar mana agressivamente ou sair de um golpe telegrafado. |

---

## 5. Matemática de Combate, Progressão e Orçamento

Fórmulas determinísticas e estáveis até o infinito (sem escalas que quebrem em níveis altos):

* **Dano Base de Skill:**
  $$\text{bruto} = (\text{base\_skill} + \text{Poder} \times \text{coef\_poder}) \times \text{mult\_vuln} \times \text{mult\_combo}$$
* **Mitigação por Defesa (Curva Hiperbólica):**
  $$\text{red\_def} = \min\left(0.75,\ \frac{\text{Defesa}}{\text{Defesa} + 100 + 15 \times \text{NivelInimigo}}\right)$$
  Dano final após defesa e mitigação ativa (`Baluarte`, `Urso`, `Escudo`):
  $$\text{final} = \text{bruto} \times (1 - \text{red\_def}) \times (1 - \text{red\_ativa})$$
* **Crítico:** chance base `5% + critico%` (teto macio `60%`, duro `75%`), multiplicador **`1.75x`** (alterável por `Emboscada`/`Execução`).
* **Aceleração (`Haste / CDR`):**
  $$\text{cd\_real} = \max\left(\text{cd\_piso},\ \frac{\text{cd\_base}}{1 + \text{Aceleracao}/100}\right)$$
* **Curva de EXP e Level-Up (Nível 1 → 20+):**
  $$\text{xp\_necessario}(lv) = \text{round}(100 \times lv^{1.45})$$
  * A cada nível: `+12%` HP base do arquétipo, `+4` Poder, `+3` Defesa.
  * **Marcos de Especialização e Cruzamento:**
    * **Lv. 1:** Kit `[A]` + `[1–4]` + `[5]` Assinatura (ou `[5]` no Lv. 2 para sensação imediata de ganho).
    * **Lv. 3 / 6 / 9:** Escolha de **1 de 3 melhorias** rápidas (*Runa*) que modificam uma skill (ex.: *Poça Arcana +25% raio*, *Grito Âncora +2s escudo*).
    * **Lv. 5 / 10:** Desbloqueia **1 Slot de Passiva Cruzada** (no estilo custo de orçamento: passivas leves custam 1 ponto, passivas definidoras de outra classe custam 2).

---

## 6. Arquitetura de Classes: Schema 8–20–60 e Fatia Jogável Inicial

O banco de dados nasce pronto para as **8 Raízes → 20 Classes Secundárias → 60 Especializações** definidas na arquitetura anterior (eixos `Frente, Dano, Sustento, Controle, Apoio, Invocação`, orçamento fechado `235–264 pts` dividido entre **Aprofundamento**, **Inversão** e **Tradução**).

### Fatia Jogável Inicial (MVP: 5 Classes × 3 Especializações = 15 Builds Completas)
Cobrem **todos** os 6 eixos funcionais, `Ground-Target`, interações elementais, `Pet`, `Buffs` e `Assinaturas`:

| Raiz / Classe | Recurso | Papel Base | 3 Especializações (Efeito Prático no `[5]` / Passiva) |
| :--- | :--- | :--- | :--- |
| **Guerreiro · Cavaleiro** | Postura (0–100) | Melee `4.2m`, Escudo, `Threat`, `Interrupt` | **Bastião de Ferro** (Aprof.: mitigação extrema + contra-golpe) · **Justador de Ruptura** (Inv.: investida de dano e quebra de armadura) · **Marechal de Estandarte** (Trad.: bandeira `BuffCad` em área). |
| **Mago · Elementalista** | Fluxo (0–100) | Ranged `18m`, `Ground-Target`, Reações Elementais, Poça `+18 Fluxo/s` | **Cataclismo Puro** (Aprof.: chuva de meteoros em 3 impactos) · **Arquiteto de Superfícies** (Inv.: `Confluência` que amplia reações e `Interrupt`) · **Avatar de Marés** (Trad.: onda que cura, faz `Dispell` e empurra). |
| **Arqueiro · Caçador** | Foco (0–100) | Ranged `18m`, Mobilidade, Armadilhas, `Burst` | **Olho de Falcão** (Aprof.: tiro perfurante de altíssimo crítico) · **Armadilheiro de Sala** (Inv.: grade de espinhos `Terrain`/`AoECtrl`) · **Fera Alfa** (Trad.: lobo/urso `Pet` que segura *aggro* e interrompe). |
| **Construtor · Invocador** | Vínculo (0–100) | Ranged `14m`, Corpo Duplo (`Pet` c/ `-50% AoE` indireto + estado *Caído*) | **Colosso Pactado** (Aprof.: golem tanque + escudo e provocação) · **Enxame do Vazio** (Inv.: 3 criaturas leves de `DoT` em área) · **Coro Espiritual** (Trad.: espírito fixo de `HoT` e `BuffEcon`). |
| **Cronista · Tecelão do Tempo** | Paradoxo (0–100) | Ranged `14m`, Controle Temporal, `Rewind`, `BuffCad`/`BuffEcon` | **Guardião da Ampulheta** (Aprof.: bolha de aceleração de cooldown e recurso) · **Entropista Agudo** (Inv.: detona todos os *ticks* de marcas ativas de uma vez) · **Médico de Reversão** (Trad.: **`Rewind`**, restaura HP/posição dos últimos `4s`). |

*(Na sequência, **Assassino, Bruxo, Erudito, Clérigo, Paladino, Monge, Druida, Xamã, Menestrel, Sabotador, Alquimista, Engenheiro, Flagelante, Lanceiro e Encantador** entram apenas populando os JSONs sem reescrever o loop de combate.)*

---

## 7. Design do Mapa Único e Sistema de Ondas

### Layout da Arena-Santuário (`90m × 90m`, Low-Poly / OpenGL 3.3)
* **Centro (`r = 16m`):** piso rúnico limpo e plano (zona principal de luta contra Chefes e visibilidade clara de telegráficos).
* **Anel Intermediário (`r = 16–32m`):** **4 pilares altos assimétricos** com bordas limpas — funcionam como *Line of Sight* contra projéteis de Conjuradores e pontos de *kiting* para classes frágeis.
* **Anel Externo (`r = 32–45m`):** **4 Portais de Onda** (Norte, Sul, Leste, Oeste) que acendem com facho de luz `2.0s` antes de cada spawn.
* **Alcova Segura (Sul-Oeste):** **Pedestal do Mercado + Baú Dourado + Fogueira**, iluminados com tom quente; ficam **travados visualmente** durante a onda e ativam com halo brilhante assim que a onda termina.

### Catálogo de Monstros (6 Arquétipos + 2 Chefes)

| Monstro | Silhueta / Cor | Comportamento & Pressão na Onda | Contra-resposta esperada |
| :--- | :--- | :--- | :--- |
| **Enxame (Rastejador)** | Laranja, triângulos/esferas baixas | Rápidos, HP baixo, vêm em grupos de 4–8. | `AoE`, *Piso Congelado*, *Vapor*, *Enxame*. |
| **Brutamontes** | Vermelho, bloco grande | Melee lento, cone frontal telegrafado (`1.4s`) que bate forte. | Esquiva lateral, *Mitigação*, *Colosso*, *Stun*. |
| **Conjurador** | Roxo, losango flutuante | Mantém distância (`14m`), cast bar (`2.6s`) de projétil explosivo. | **`Interrupt`**, `Line of Sight` nos pilares, *Eletrificar* poça. |
| **Batedor Tóxico** | Verde-limão, cone alongado | Deixa poça de veneno ao morrer ou arremessar frasco. | *Fogo* (detona ou limpa?), *Campo Nulo*, mobilidade. |
| **Totemista / Suporte** | Azul-escuro, bastão com halo | Aplica escudo ou cura periódica no inimigo mais ferido. | **`Purge`**, foco rápido (`Burst`), *Eclipse*. |
| **Elite Blindado** | Dourado/Preto, maior + aura | Barra de Postura própria; ignora CC fraco e ganha buff de fúria em `40% HP`. | Quebra de Postura, `Purge`, *Rewind*/defensivo. |
| **Mini-Boss (Onda 5)** | Guardião de Pedra (Carmim) | Alterna **Golpe Sísmico** (tankbuster) + **Chuva de Estilhas** (áreas no chão). | Mitigação + reposicionamento. |
| **Boss Final (Onda 10)** | **Guardião do Nexus** (Obsidiana/Fúria) | 3 fases: alterna `Ritual de Aniquilação` (cast `4s` obrigatório interromper), `Fenda Corrosiva` (`Terrain`) e invocação de 2 *Totemistas*. | Teste integrado de todos os 6 eixos funcionais. |

### Estrutura e Escalonamento das Ondas (`waves.json`)
* **Onda 1:** 6 Enxames + 1 Brutamontes (aprende `[A]` e `[1–2]`).
* **Onda 2:** 5 Enxames + 2 Conjuradores (ensina `Interrupt` e pilares).
* **Onda 3:** 2 Brutamontes + 2 Batedores Tóxicos + 2 Conjuradores → **Drop de Baú**.
* **Onda 4:** 1 Totemista + 1 Elite Blindado + 6 Enxames (ensina foco prioritário e `Purge`).
* **Onda 5:** **Mini-Boss** + ondas curtas de 4 Enxames → **Drop de Baú Raro**.
* **Ondas 6–9:** composições cruzadas escalando quantidade e nível.
* **Onda 10:** **Boss Final** → Vitória (com botão `Continuar Endless` ou `Nova Run`).
* **Escala pós-Onda 10 (`Endless`):** `HP * 1.18^(w-10)`, `Dano * 1.10^(w-10)`, `Ouro/EXP * 1.12^(w-10)`.

---

## 8. Itens, Inventário, Conjuntos e Mercado Aleatório

### Equipamentos e Inventário
* **6 Slots Equipados:** `Arma`, `Off-hand / Escudo`, `Elmo`, `Armadura`, `Amuleto`, `Anel`.
* **Mochila:** grade **`4 × 5` (20 slots)**. Suporta clique para equipar/trocar, tooltip comparativo lado a lado (exibe deltas em verde/vermelho: `+12 Poder`, `-4% Aceleração`) e venda rápida no Mercado (`40%` do preço base).
* **Raridades e Orçamento de Atributos (`Budget = iLvl * mult_raridade`):**
  * **Comum** (cinza): `1.0x` (1 atributo principal).
  * **Incomum** (verde): `1.35x` (2 atributos + elegível a Conjunto).
  * **Raro** (azul): `1.80x` (3 atributos + efeito passivo menor opcional).
  * **Épico** (roxo): `2.40x` (3–4 atributos + efeito passivo marcante que conversa com mecânicas de classe, ex.: *"Reações elementais devolvem +8 de recurso"*).

### Conjuntos (`Set Bonus` — 2 peças / 4 peças)
| Conjunto | 2 Peças | 4 Peças |
| :--- | :--- | :--- |
| **Forja de Ferro** | `+18 Defesa` | Mitigações ativas devolvem `8%` do HP ao terminar. |
| **Eco Elemental** | `+10% Poder Elemental` | Reações elementais aumentam dano da próxima skill em `+20%` (`5s`). |
| **Vigia da Floresta** | `+12% Velocidade de Movimento` | Sair de combate ou derrotar inimigo regenera `6%` do HP máximo. |
| **Ampulheta Quebrada** | `+12 Aceleração` | Ao interromper um cast, reduz `2s` do maior cooldown ativo. |
| **Pacto Sombrio** | `+8% Crítico` | Invocações ganham `+25%` HP/Dano (ou +12% Dano de DoT se não houver pet). |

### Mercado Aleatório (Onda 0 e Intervalos)
* **Ofertas:** **4 slots** por ciclo — 3 Equipamentos (viés de 60% para atributos úteis à raiz selecionada + 40% livres) + 1 Utilidade (*Poção de Cura*, *Elixir de Poder 1 Onda*, *Pergaminho de Passiva Cruzada* ou *Chave de Baú*).
* **Pesos de Raridade por Onda:**
  * Ondas `0–2`: `65% Comum` · `30% Incomum` · `5% Raro` · `0% Épico`
  * Ondas `3–5`: `30% Comum` · `45% Incomum` · `22% Raro` · `3% Épico`
  * Ondas `6–9`: `10% Comum` · `35% Incomum` · `40% Raro` · `15% Épico`
  * Ondas `10+`: `0% Comum` · `20% Incomum` · `45% Raro` · `35% Épico`
* **Economia:**
  * `custo_item = round(base_raridade * (1 + 0.18 * wave))` (Comum `40`, Incomum `85`, Raro `160`, Épico `290`).
  * `custo_reroll = 25 + 15 * rerolls_na_onda_atual` (zera a cada nova onda).
  * **Lock de Oferta:** permite congelar 1 item caro para a próxima onda.
  * Ganho de ouro: kill direto (`Enxame 8`, `Brutamontes 18`, `Conjurador 20`, `Elite 55`, `Boss 250`) + Bônus de onda (`40 + 20 * wave`).

---

## 9. Contratos de Dados (Schemas JSON prontos para o Godot)

Manter as definições em `res://data/*.json` permite editar números e adicionar as outras 15 classes diretamente pelo editor de texto/Antigravity sem recompilar lógicas.

### `res://data/skills.json`
```json
{
  "poca_arcana": {
    "id": "poca_arcana",
    "name": "Poça Arcana",
    "class_id": "elementalista",
    "targeting": "ground_aoe",
    "range": 18.0,
    "radius": 4.5,
    "cooldown": 3.0,
    "gcd": true,
    "cost_resource": 15,
    "cast_time": 0.0,
    "element": "AGUA",
    "surface_spawn": {
      "surface_id": "poca_arcana",
      "duration": 7.0,
      "tick_rate": 0.5,
      "slow_pct": 0.25,
      "owner_bonus_resource_per_sec": 18.0
    },
    "vfx_preset": "vfx_water_pool"
  }
}
```

### `res://data/specs.json`
```json
{
  "arquiteto_superficies": {
    "id": "arquiteto_superficies",
    "class_id": "elementalista",
    "name": "Arquiteto de Superfícies",
    "archetype_mold": "inversao",
    "axes": { "frente": 24, "dano": 62, "sustento": 14, "controle": 88, "apoio": 42, "invocacao": 18 },
    "passive_id": "reacoes_amplificadas",
    "signature_skill_id": "confluencia_elemental",
    "stat_mods": { "poder_pct": 0.05, "aceleracao_flat": 10, "raio_superficie_pct": 0.20 },
    "tools": ["AoECtrl", "Terrain", "Interrupt"]
  }
}
```

### `res://data/items.json`
```json
{
  "cajado_mares_raro": {
    "id": "cajado_mares_raro",
    "name": "Cajado das Marés Antigas",
    "slot": "arma",
    "rarity": "raro",
    "set_id": "eco_elemental",
    "stats": { "poder": 24, "aceleracao": 12, "vida_max": 45 },
    "passive_effect": { "trigger": "on_element_reaction", "action": "restore_resource", "value": 8 },
    "base_price": 160
  }
}
```

---

## 10. Arquitetura Godot v4.8 + OpenGL 3.3 (Estrutura de Pastas)

Pensada especificamente para o renderizador **Compatibility (OpenGL 3.3)** rodar liso com poucos *draw calls*:
* **Iluminação econômica:** `DirectionalLight3D` (1 luz principal com sombra simples) + `WorldEnvironment` com *ambient color* suave e *fog* linear leve. Nada de SDFGI, SSR ou luzes dinâmicas infinitas.
* **Telegráficos e Superfícies:** planos `MeshInstance3D` com `StandardMaterial3D` *Unshaded* + transparência simples e `render_priority` ordenado (sem depender de `Decal`, evitando inconsistências em OpenGL 3.3).
* **Partículas e Pool:** usar `CPUParticles3D` curtos e pool de textos flutuantes / projéteis para eliminar travamentos (*stutters*) em ondas grandes.

```text
res://
├── data/
│   ├── classes.json           # 8 raízes / classes base / recursos
│   ├── specs.json             # 3 especializações por classe (Aprof./Inv./Trad.)
│   ├── skills.json            # Definições de habilidades e targeting
│   ├── reactions.json         # Matriz elemental e superfícies
│   ├── monsters.json          # Inimigos, elites e chefes
│   ├── items.json             # Pool base de itens e bônus de conjunto
│   └── waves.json             # Roteiro das ondas 1..10 + fórmula Endless
├── scripts/
│   ├── core/
│   │   ├── data_db.gd         # Autoload: carrega JSONs no boot
│   │   ├── event_bus.gd       # Autoload: sinais globais (dano, wave, gold, ui)
│   │   ├── game_state.gd      # Autoload: Run atual, nível, exp, ouro, build escolhida
│   │   └── audio_synth.gd     # Autoload opcional: SFX procedurais leves (AudioStreamGenerator)
│   ├── combat/
│   │   ├── combat_math.gd     # Fórmulas puras (dano, defesa, crit, cd, threat, DR)
│   │   ├── targeting_sys.gd   # Raycasts separados (Enemies / GroundRaycast / Interactables)
│   │   ├── surface_node.gd    # Area3D de terreno + tick + ICD de reação
│   │   ├── skill_executor.gd  # Resolve cast, GCD, buffer e spawn de VFX/projéteis
│   │   └── elemental_sys.gd   # Resolve matriz de reações sobre entidades e superfícies
│   ├── entities/
│   │   ├── player_ctrl.gd     # WASD relativo à câmera, mouse orbit, auto-attack
│   │   ├── pet_ctrl.gd        # IA determinística (Colosso / Enxame / Coro / Fera)
│   │   ├── enemy_ctrl.gd      # Máquina de estados (Spawn -> Chase -> Telegraph -> Cast/Attack)
│   │   └── loot_chest.gd      # Interação E/clique + spawn de recompensas
│   ├── systems/
│   │   ├── wave_manager.gd    # Controla Onda 0, spawns nos portais, boss e descanso
│   │   ├── inventory_sys.gd   # Slots, mochila, recálculo de stats e bônus de conjunto
│   │   └── market_sys.gd      # Sorteio por peso, reroll, lock, compra e venda
│   └── ui/
│       ├── menu_select.gd     # Fluxo mínimo: Classe -> Especialização -> Jogar
│       ├── hud_main.gd        # Target Frame, Action Bar, Pet Bar, Wave/Gold, Floating Text
│       ├── inventory_ui.gd    # Grade 4x5 + 6 slots + tooltip comparativo
│       └── market_ui.gd       # 4 ofertas + reroll + lock + iniciar próxima onda
└── scenes/
    ├── main_menu.tscn         # Santuário orbital + Menu mínimo
    ├── arena_map.tscn         # 90x90m, pilares, 4 portais, pedestal mercado/baú
    ├── entities/              # player.tscn, enemy_base.tscn, pet_base.tscn, surface.tscn
    └── ui/                    # hud.tscn, inventory.tscn, market.tscn
```

---

## 11. Plano de Execução no Antigravity (Milestones em Ordem)

Não peça tudo de uma vez ao agente; execute em **6 blocos fechados** validando no Godot a cada etapa:

1. **M1 — Fundação, Câmera WoW e `DataDB`:** criar estrutura de pastas, camadas de colisão, `arena_map.tscn` (chão 90x90, 4 pilares, 4 portais, pedestal), câmera orbital (`RMB` + scroll) e `player_ctrl.gd` (WASD relativo + clique em alvo dummy). *Critério:* andar liso, orbitar câmera e selecionar dummy com anel no chão e distância XZ correta.
2. **M2 — Pipeline de Combate, Targeting no Chão e HUD Base:** `combat_math.gd`, `skill_executor.gd`, `targeting_sys.gd` (`GroundRaycast` separado), GCD, auto-ataque `[A]`, `[1–4]` e texto flutuante 3D→2D. *Critério:* Cavaleiro (melee + mitigação + interrupt) e Elementalista (`Poça Arcana` com `+18 Fluxo/s` dentro dela + retículo verde/vermelho) jogáveis contra inimigos simples.
3. **M3 — Motor Elemental e Superfícies:** `surface_node.gd`, `elemental_sys.gd` e `reactions.json` (Água+Raio, Água+Fogo, Água+Gelo, Gelo+Fogo, Fogo+Veneno, Luz+Sombra, Campo Nulo). *Critério:* disparar Raio e Fogo na Poça Arcana aciona *Eletrificada* e *Vapor* com `reaction_icd` e feedback visual distinto.
4. **M4 — Menu Mínimo + 5 Classes / 15 Especializações:** `menu_select.gd` (`Classe → Especialização → Jogar`), adicionar Caçador, Invocador (com `pet_ctrl.gd` determinístico e estado *Caído*) e Tecelão do Tempo (`Rewind` com histórico circular de `4s` de HP/posição). *Critério:* escolher qualquer uma das 15 specs e ver `[5]` e os passivos alterarem imediatamente o comportamento.
5. **M5 — Sistema de Ondas, Inimigos, EXP e Bosses:** `wave_manager.gd`, os 6 arquétipos + Mini-Boss (Onda 5) + Guardião do Nexus (Onda 10), barra de cast, barra de postura/quebra e curva de EXP/nível com escolha de Runa nos níveis 3/6/9. *Critério:* ciclo completo Onda 0 → Onda 5 funcionando sem travamentos de spawn ou pathing nos pilares.
6. **M6 — Inventário, Conjuntos, Mercado Aleatório e Telemetria:** `inventory_sys.gd` (6 slots + mochila 4x5 + tooltips comparativos + sets 2/4 peças), `market_sys.gd` (4 ofertas, raridade por onda, reroll, lock, compra/venda) + painel de métricas (`T`) para balancear números reais. *Critério:* economia da Onda 0 até Onda 10 fechando com sensação clara de escalonamento.

---

## 12. Guardrails para Colar nas Instruções do Agente (`.agents/rules.md` / Prompt)

Cole este bloco fixo nas instruções de projeto do Antigravity para blindar o agente contra os bugs mais comuns:

* **Compatibilidade:** O projeto usa **Godot v4.8** com renderizador **Compatibility (OpenGL 3.3)**; não use recursos exclusivos de Forward+ (`Decal` complexo, SDFGI, névoa volumétrica). Use malhas simples *Unshaded* para telegráficos e superfícies.
* **Proibição de Hardcode de Classe:** Nunca escreva `if class_name == "Mago": ...` dentro de `enemy_ctrl.gd` ou `hud_main.gd`. Toda skill, custo, reação, item e onda deve ser lida dos JSONs via `DataDB`.
* **Separação de Raycasts:** Cliques de seleção consultam `Enemies | Interactables`; projeção de retículo no chão consulta exclusivamente `GroundRaycast`.
* **Física e Estabilidade:** Sempre limite `delta` (`minf(delta, 0.05)`), meça alcance em plano XZ descontando os raios dos corpos, respeite `reaction_icd = 0.75s` em reações elementais e limpe nós/timers de partículas ao encerrar cada onda.
* **Entregáveis Pequenos:** Gere e valide um Milestone por vez, mantendo `.tscn` limpos e sinais desacoplados via `EventBus`.
