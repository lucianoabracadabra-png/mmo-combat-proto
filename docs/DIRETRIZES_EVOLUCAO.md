# Diretrizes de evolução: mmo-combat-proto

Base analisada: commit `80cd4f7`, Godot 4.8 (Compatibility). O projeto importa e roda em modo headless. A parte visual foi avaliada pelo código e pelas cenas, não jogando.

**Como usar:** salve na raiz do repositório. Mande o agente executar **uma fase por vez**, na ordem, parando no critério de aceite para você testar.

---

## 1. Diagnóstico

O esqueleto é bom: autoloads claros, `EventBus`, fórmulas isoladas em `CombatMath`, dados em JSON, raycasts separados, ICD de reação, um GDD detalhado. O problema é que **a largura passou muito à frente da profundidade**. Há 60 especializações, 7 raridades e dezenas de afixos descritos, mas boa parte não chega ao jogo. O trabalho agora é fazer o que existe funcionar, ficar gostoso e só então crescer.

### 1.1 Falhas confirmadas (corrigir na Fase 0)

| # | Problema | Onde | Como verifiquei |
|---|---|---|---|
| 1 | **55 das 60 specs do menu não têm habilidade assinatura funcional.** O menu lê a árvore 8-20-60, onde `signature_skill_id` é nulo; só 5 ids coincidem com `specs.json`. | `menu_select.gd`, `data_db.gd` | Rodando |
| 2 | Várias das 20 classes são cópias disfarçadas: sem definição própria, herdam kit de um molde pelo alcance e pela raiz. O jogador escolhe um nome e joga outra coisa. | `DataDB.get_class_data` | Leitura |
| 3 | **Subir de nível não atualiza a vida máxima** até trocar de equipamento (nível 1 → 3, HP continuou 165). | `GameState.add_exp` | Rodando |
| 4 | Dos 26 status de afixo, só cerca de 9 afetam o jogo. O restante aparece no tooltip e não faz nada. `recurso_max` e `recurso_regen` são calculados e ignorados pelo jogador. | `game_state.gd`, `player_ctrl.gd` | Leitura |
| 5 | Dos bônus de 4 peças, só o Vigia da Floresta está implementado. `dano_elemental_pct` (Eco Elemental) não é lido. Vários efeitos especiais não têm tratador. | `inventory_sys.gd` | Leitura |
| 6 | Redução de custo é usada para checar o recurso, mas o custo cheio é cobrado. | `skill_executor.gd` | Leitura |
| 7 | Consumíveis sem `heal_pct` são comprados e somem sem efeito. | `inventory_sys.add_item` | Leitura |
| 8 | Endless repete a onda 1, 2, 3… a partir da 11, só com números inflados. | `get_wave_config` | Leitura |
| 9 | Após a morte, cada novo golpe emite `run_defeat` de novo. | `player_ctrl.take_damage` | Leitura |
| 10 | Uma única barra de cast para jogador e todos os inimigos: um sobrescreve o outro, e pode ficar presa se o conjurador morrer. | `hud_main.gd`, `enemy_ctrl.gd` | Leitura |
| 11 | Botões da barra de habilidades não respondem a clique. | `hud.tscn`, `hud_main.gd` | Busca |
| 12 | A reação Eclipse é impossível (nada cria superfície de Sombra). `damage_multiplier`, `purge` e a lentidão do Vapor são ignorados. | `elemental_sys.gd`, `reactions.json` | Leitura |
| 13 | O ICD de reação é por superfície, não por par entidade-superfície como o GDD pede. | `surface_node.gd` | Leitura |

### 1.2 Coisas prometidas que ainda não existem
- **Projéteis:** nenhum. Todo dano é instantâneo. A layer 8 está sem uso.
- **Telegrafia:** o estado `TELEGRAPH` espera o tempo, mas não desenha nada. Portais não acendem. O jogador não tem como ler o golpe.
- **Linha de visão e navegação:** pilares não bloqueiam ataques; inimigos andam em linha reta contra eles.
- **Comportamentos:** totemista não dá suporte, boss não tem fases, elite não entra em fúria.
- **Sensação:** sem partículas, animação, som, hitstop ou screen shake. Só há um flash branco e texto flutuante.

### 1.3 Higiene de arquitetura
- **Três fontes de classes** (`classes.json`+`specs.json`, `classes_8_20_60.json`, `classes_tree.json`) e dois carregadores (`DataDB`, `ClassRegistry`).
- **Duplicatas idênticas:** `code26121.json` = `classes_8_20_60.json`; `itemsys.json` = `items_system.json`.
- **Protótipo 2D morto:** `scenes/main_world.tscn`, `scenes/player.tscn`, `scenes/enemy_camp.tscn`, `scenes/hud.tscn`, `scripts/world/*`, `target_controller.gd`, `ground_aoe.gd`, `inventory_bonus.gd`, `data/camps_boss.json`. O agente pode confundir os dois jogos e editar o errado.
- **Dados que se contradizem:** GCD 1.0/0.65 no GDD contra 0.8/0.45 nos dados; 4 raridades contra 7; `abilities_core.json` define uma matriz elemental diferente de `reactions.json`; conjuntos definidos em `items.json` e `items_system.json` com ids diferentes.

---

## 2. Decisões de design (recomendações; você pode vetar)

### 2.1 O gancho do jogo é o chão
O que este jogo tem de mais próprio são as **superfícies elementais numa arena com pilares**. Tudo deve servir a isso. Pergunta para qualquer conteúdo novo: *muda como o jogador usa o espaço?* Se não muda, fica para depois.

Para explorar isso com elegância:
- **Poucos verbos, muitas combinações.** 4 elementos bem feitos (Água, Raio, Fogo, Gelo) antes de 8.
- **Preparar → detonar.** Toda reação nasce de duas ações do jogador, ou de uma do jogador e uma do inimigo.
- **Inimigos jogam o mesmo jogo:** criam veneno, apagam suas poças, empurram você para fora do Sifão.
- **Fogo amigo do ambiente:** poça eletrificada também fere o jogador. É isso que dá peso à tensão do Sifão de Fluxo (ficar para regenerar ou sair).
- **Pilares com função:** bloqueiam projéteis, contêm nuvens de vapor, formam gargalos para o gelo.
- **Reações escalam com Poder.** Hoje o dano bônus é fixo e ignora defesa, então os combos perdem valor conforme o jogador cresce.

### 2.2 Cortar escopo
- **Uma classe excelente: Elementalista.** Depois o Cavaleiro, que testa o oposto (corpo a corpo, mitigação, interrupção). As outras ficam ocultas no menu, não apagadas dos documentos.
- **4 raridades** em vez de 7. **Cerca de 10 status**, todos funcionais.
- **3 inimigos** que fazem perguntas diferentes antes dos 6: Enxame (posicione a área), Brutamontes (saia do cone), Conjurador (interrompa ou use o pilar).
- **Runas antes de itens complexos.** Escolha de 1 entre 3 que muda o *comportamento* de uma habilidade (a poça vira linha; o raio salta entre poças) gera mais build do que +4% em um status.

### 2.3 Identidade
O repositório se chama "mmo", mas o que está descrito e implementado é uma **arena de ondas solo, com estrutura de run**. Assuma isso no GDD. Multiplayer muda a arquitetura inteira (autoridade, sincronização); se for objetivo real, decida antes da Fase 3.

### 2.4 Perguntas que o protótipo precisa responder
1. É divertido colocar a poça e detoná-la 50 vezes seguidas?
2. Dá para entender um golpe inimigo só olhando para o chão?
3. O jogador muda de posição por decisão, e não por acaso?

Enquanto a resposta não for "sim", não adicionar classes.

---

## 3. Arquitetura alvo

**Uma fonte de verdade por assunto.** Um arquivo de classes, um de habilidades, um de reações, um de itens. Um carregador (`DataDB`) com **validação no boot**: id referenciado inexistente, status de item que ninguém consome ou elemento sem produtor viram erro visível.

**Componentes pequenos, iguais para jogador, inimigo e pet:**

| Componente | Única responsabilidade |
|---|---|
| `HealthComponent` | Vida, escudo, morte (uma única vez) |
| `StatsComponent` | Base + nível + itens + buffs, em cache, com sinal `changed` |
| `StatusComponent` | Lentidão, atordoamento, queimadura, retorno decrescente |
| `ThreatComponent` | Tabela de ameaça |
| `CasterComponent` | GCD, recargas, cast, buffer |
| `Hitbox` / `Hurtbox` | Entrega e recepção de dano |

- **Habilidade = entrega + lista de efeitos.** Entrega: instantânea, projétil, área, linha, superfície. Efeitos: dano, cura, status, empurrão, criar superfície, interromper. Substitui a cadeia de `if skill.get(...)` do `SkillExecutor`.
- **Dano como objeto único** (origem, quantidade, elemento, crítico, indireto) passando por um só funil. Isso também corrige o pet, cujo 4º parâmetro significa "AoE indireta" enquanto nos outros significa "crítico".
- **Uso de habilidade em transação:** validar → reservar custo → executar → cobrar e iniciar recarga. Cancelar não cobra. O mesmo vale para compra no mercado.
- **Sinais por entidade** para estado local (vida, cast); `EventBus` só para o que é global.
- Script da arena sai de dentro do `.tscn` para um arquivo `.gd`.
- `get_computed_player_stats()` deixa de ser recalculado a cada quadro físico.

---

## 4. Direção visual e sensação (GL Compatibility)

**Princípio: legibilidade acima de beleza.** Hierarquia de brilho: perigo inimigo > suas habilidades > personagens > cenário.

**Luz**
- Cenário escuro, frio e pouco saturado. Uma `DirectionalLight3D` com sombra.
- Poucas `OmniLight3D` sem sombra, com função: fogueira/mercado (quente), portal que vai abrir, impacto forte (flash de 0,1 s).
- Ajustar `WorldEnvironment`: tonemap, ambiente e neblina leve. Testar o glow no Compatibility antes de depender dele.

**Cores com significado fixo**
- Perigo inimigo: vermelho/laranja. Sua mira: ciano. Água azul, Raio amarelo-branco, Fogo laranja, Gelo ciano pálido, Veneno verde.
- Hoje Eletrificada e Água são azuis parecidos: precisam ser distinguíveis de relance, por cor **e** forma/movimento.

**Telegrafia**
- Forma exata da área (cone, círculo, linha) que **preenche de dentro para fora** durante o tempo de preparo. O golpe acerta quem estiver na forma, não quem estiver "perto".

**Superfícies**
- Um shader simples por elemento: borda nítida, ruído rolando, fade ao expirar. Os últimos 1,5 s piscam para avisar o fim.

**Projéteis**
- Cena única parametrizada por dados: velocidade, raio, gravidade, perfuração, teleguiado.
- Pool de instâncias. Colidem com cenário e alvo (layer 8). Rastro e impacto próprios.
- Básico e Conjurador usam projéteis visíveis; descarga de raio pode continuar instantânea, com arco desenhado.

**Personagens (ainda com primitivas)**
- Silhueta antes de textura: cada classe e inimigo reconhecível só pelo contorno.
- "Arma" separada do corpo para mostrar para onde se mira.
- Animação por tween: antecipação 0,08 s, golpe, retorno 0,14 s; achatamento ao levar dano; morte com encolhimento e partículas.

**Impacto**
- Flash 0,07 s, hitstop 0,03 s só em crítico/reação, tremor proporcional ao peso, número de dano maior em reação.
- Som: um efeito distinto para cast, impacto, cada reação, interrupção e dano recebido. O som faz metade da sensação.

**Câmera e controle**
- Personagem gira para o alvo ao conjurar. Mira no chão com *quick cast* opcional. Movimento cancela cast quando a habilidade não permite andar.

---

## 5. Fases

Cada fase termina com o jogo rodando, sem erros no console, e um commit.

### Fase 0: Limpeza e verdade única
1. Mover o protótipo 2D e as duplicatas para fora do projeto (um branch `arquivo/2d` preserva tudo).
2. Escolher um carregador e um arquivo de classes; guardar a visão 8-20-60 como documento de design.
3. Menu mostra só o que é jogável.
4. Corrigir os itens 3, 6, 7, 9, 10, 11 da tabela.
5. Criar o validador de dados.
6. Criar uma cena `sandbox` com bonecos de treino, botões para gerar inimigos e invencibilidade.

**Aceite:** todo item visível no menu e todo status visível em um tooltip têm efeito real.

### Fase 1: Sensação de combate (a mais importante)
1. Componentes de vida, status e conjuração.
2. Sistema de projéteis com pool.
3. Telegrafia no chão para os três inimigos iniciais.
4. Partículas, som, animação por tween, hitstop, tremor.
5. Barra de cast sobre cada inimigo; anéis de recarga nas habilidades; aviso de recurso insuficiente.

**Aceite:** lutar contra 1 Brutamontes e 1 Conjurador é divertido e legível sem olhar para o console nem ler texto.

### Fase 2: O chão como arma
1. Habilidade composta por entrega + efeitos.
2. Superfícies com máquina de estados (água → eletrificada/vapor/gelo → água), ICD por par entidade-superfície.
3. Status reais nos alvos (molhado, queimando, congelado), com efeitos de reação escalando com Poder.
4. Superfícies afetam o jogador conforme o caso.
5. Limite de superfícies ativas e regra de sobreposição (a mais nova funde ou substitui).

**Aceite:** existem pelo menos 4 combos, cada um resolvendo melhor uma situação diferente.

### Fase 3: Inimigos e arena
1. `NavigationRegion3D` e desvio entre inimigos.
2. Linha de visão: pilares bloqueiam projéteis e interrompem a mira do Conjurador.
3. Máquina de estados por comportamento, definida nos dados.
4. Adicionar Batedor Tóxico (cria superfície), Totemista (cura com canalização interrompível), Elite (postura).
5. Spawn com aviso no portal e orçamento de ameaça por onda, no lugar de listas repetidas no Endless.

**Aceite:** cada onda obriga uma decisão diferente; a morte tem causa identificável.

### Fase 4: Run e progressão
1. Runas (1 entre 3) nos níveis 3, 6 e 9, cada uma mudando comportamento.
2. Mercado com cartas comparativas (verde/vermelho) e inventário em grade.
3. 4 raridades, ~10 status, conjuntos implementados por completo ou removidos.
4. Tela de morte/vitória com causa da morte, dano por habilidade e reações feitas.

**Aceite:** duas runs seguidas levam a jeitos diferentes de jogar.

### Fase 5: Chefes
Mini-boss na onda 5 e Guardião do Nexus na 10, com fases que testam interrupção, controle de chão e posicionamento. Barra própria no topo.

**Aceite:** dá para aprender o chefe; a segunda tentativa é visivelmente melhor que a primeira.

### Fase 6: Segunda classe (Cavaleiro)
Só entra se não exigir `if` de classe no código. Se exigir, a falha está na arquitetura.

### Fase 7: Conteúdo e balanceamento
Telemetria salva por run, ajuste de números, e só então novas classes, uma por vez, cada uma com um verbo novo.

---

## 6. Regras permanentes (acrescentar a `.agents/rules.md`)

- Uma fase por vez; não começar a seguinte sem aprovação.
- Não adicionar conteúdo em dados que o código não consome.
- Proibido segunda fonte de verdade ou arquivo de cópia.
- Cada script com uma responsabilidade; acima de ~200 linhas, avaliar divisão.
- Toda mecânica nova aparece na cena `sandbox` e tem retorno visual e sonoro.
- Fórmulas puras e validação de dados têm testes que rodam com `--headless`.
- Ao terminar, rodar o projeto em headless, listar o que foi testado e o que não foi.
- Atualizar o `GDD.md` quando uma decisão mudar.

---

## 7. Primeira mensagem para o agente

> Leia `DIRETRIZES_EVOLUCAO.md`, `GDD.md` e `.agents/rules.md`. Onde houver conflito, vale o primeiro. Execute **somente a Fase 0**. Antes de alterar, apresente a lista de arquivos que vai mover, apagar ou mudar. Ao terminar, mostre como cada item do critério de aceite foi verificado.
