# Auditoria Inicial — Cidades Perdidas (`mmo-combat-proto`)

**Data:** 29/12/2026  
**Branch base:** `main` (`b1c4f878cd3dc0ceb8f5777f01fd0e083b4b443c`)  
**Branch de continuidade:** `fix/foundation-integration-v1`  
**Motor:** Godot v4.8.stable (GL Compatibility / OpenGL 3.3, Jolt Physics)

## 1. Estado Inicial do Git
- Repositório: `https://github.com/lucianoabracadabra-png/mmo-combat-proto.git`
- `main` (`b1c4f87`) está à frente de `master` (`80cd4f7`).
- Branches locais antes da continuidade: `main`, `master`, `feat/cidades-perdidas-foundation-v1` (esta última em `3c6a47f`, anterior a `b1c4f87`).
- Arquivo não rastreado presente: `CP_Godot48_b1c4f87.patch` (artefato de transporte; não será commitado).
- Processo Godot aberto do desenvolvedor: PID `19340` (`main_menu.tscn - Cidades Perdidas (mmo_combat_proto) - Godot Engine`) — **preservado intacto**.

## 2. Estrutura de Diretórios e Fontes de Dados
- `data/`: `classes.json` (8 raízes, 20 classes), `specs.json` (60 specs), `skills.json` (~160 skills), `reactions.json` (7 reações), `monsters.json` (8 entradas), `items.json` (12 itens + 5 sets), `waves.json` (10 ondas + Endless), `classes_8_20_60.json`, `items_system.json`, `abilities_core.json`.
- `scenes/`: `main_menu.tscn`, `arena_map.tscn`, `entities/{player,enemy_base,pet_base}.tscn`, `ui/hud.tscn`, `dev/enrichment_showcase.tscn`.
- `scripts/`:
  - `core/`: `data_db.gd`, `data_validator.gd`, `event_bus.gd`, `game_state.gd`, `attribute_system.gd`, `combat_rules.gd`, `difficulty_config.gd`.
  - `combat/`: `combat_math.gd`, `combat_log.gd`, `action_system.gd`, `elemental_sys.gd`, `environment_interaction.gd`, `projectile.gd`, `skill_effects.gd`, `skill_executor.gd`, `surface_node.gd`, `targeting_sys.gd`, `vfx.gd`.
  - `entities/`: `entity_state.gd`, `player_ctrl.gd`, `enemy_ctrl.gd`, `pet_ctrl.gd`, `loot_chest.gd`.
  - `items/`: `equipment_instance.gd`, `refinement_system.gd`, `inventory_service.gd`.
  - `ai/`: `ai_controller.gd`, `spatial_grid.gd`.
  - `systems/`: `wave_manager.gd`, `item_generator.gd`, `inventory_sys.gd`, `market_sys.gd`.
  - `ui/`: `menu_select.gd`, `hud_main.gd`, `dev_tools_panel.gd`.
  - `visual/`: `enrichment_shader_demo.gd` + `shaders/enrichment_overlay.gdshader`.
- `tests/`: `run_all_tests.gd` + `run_all_tests.tscn` (após aplicação do patch).

## 3. Matriz de Auditoria por Sistema

| Sistema | Classificação (antes da integração v1) | Observação Técnica |
|---|---|---|
| Boot e Autoloads (`DataDB`, `EventBus`, `GameState`, `CombatLog`) | IMPLEMENTADO E FUNCIONAL | Autoload quebrado `ClassRegistry` (removido em `b3ef0d9`, re-adicionado em `3c6a47f`) já removido de `project.godot` em `b1c4f87`. |
| Menu 8→20→60 (`main_menu.tscn`, `menu_select.gd`) | IMPLEMENTADO E FUNCIONAL | Exibe 8 raízes, 20 classes e 60 especializações com eixos, orçamento e skills. |
| Sistema de 9 Atributos (`AttributeSystem`) | IMPLEMENTADO MAS DESCONECTADO | Existia e passava em testes unitários, mas não conduzia o gameplay real do jogador/inimigos. |
| Regras de Combate v0.1/09B (`CombatRules`, `ActionSystem`) | IMPLEMENTADO MAS DESCONECTADO | `SkillEffects` e `SkillExecutor` ainda chamavam `CombatMath` e `GameState` em vez de `CombatRules`/`ActionSystem`. |
| Combate legado (`SkillExecutor`, `SkillEffects`, `CombatMath`) | IMPLEMENTADO COM INCONSISTÊNCIAS | Multiplicador crítico fixo `1.75x`, teto de crítico `75%`, defesa `def/(def+100+15*lv)`, fila anteriormente perdia alvo (corrigido em `b1c4f87`). |
| Velocidade de Ataque (`weapon_attacks_per_sec`) | IMPLEMENTADO COM INCONSISTÊNCIAS | Fórmula linear permitia atingir teto `2.0/s` com arma `1.8 APS` e ~14 AGI. |
| Seleção de Alvo (`TargetingSys`) | IMPLEMENTADO PARCIALMENTE | Permite selecionar inimigos, aliados e interativos; requer integração com `EntityState.target_entity` e cura aliada real. |
| Projéteis e Colisões (`Projectile`) | IMPLEMENTADO PARCIALMENTE | Raycast contínuo anti-tunneling (`WorldStatic`), modo guiado e perfurante existem; demais categorias (`RICOCHET`, `CHAIN`, `ORBITAL`, `BEAM`) são contratos documentados. |
| Superfícies e Ambiente (`SurfaceNode`, `ElementalSys`, `EnvironmentInteraction`) | IMPLEMENTADO E FUNCIONAL | Bacia de água + caixa destrutível presentes na arena; reações elementais com ICD (`0.75s`). |
| Efeitos, Condições e Anti-Recursão (`EntityState`) | IMPLEMENTADO MAS DESCONECTADO | Estrutura completa de efeitos com guarda de profundidade causal em `EntityState`; `PlayerCtrl`/`EnemyCtrl` ainda mantinham buffers próprios (`_buffs`, `_dots`). |
| Inteligência Artificial (`AIController`) | IMPLEMENTADO MAS DESCONECTADO | 3 arquétipos (`MELEE_FIGHTER`, `RANGED_ATTACKER`, `SUPPORT`) e marcas táticas existiam fora do `EnemyCtrl`. |
| Estado Caído / Morte / Resgate (`EntityState`) | IMPLEMENTADO MAS DESCONECTADO | Suportado em `EntityState`; `PlayerCtrl` ainda emitia derrota direta sem suporte a estado caído. |
| Equipamentos R0–R10 (`EquipmentInstance`, `RefinementSystem`) | IMPLEMENTADO MAS DESCONECTADO | Instâncias individuais, eficiência `R6+7=265%`, `R9+10=450%` e refino funcionam em testes; gameplay real ainda usava dicts em `InventorySys`. |
| Inventário e Loot Atômico (`InventoryService`) | IMPLEMENTADO MAS DESCONECTADO | `InventorySys` controla a mochila real no HUD; `LootChest` já preserva item se cheia. |
| HUD Responsivo (`hud.tscn`, `hud_main.gd`) | NECESSITA VALIDAÇÃO VISUAL | `ScrollContainer` adicionado ao `InventoryPanel` e janela ajustada para `1280×720`. Requer inspeção visual em 720p/900p/1080p/1440p. |
| Película de Enriquecimento `+0..+10` (`enrichment_showcase.tscn`) | NECESSITA VALIDAÇÃO VISUAL | Erro de inferência em `lvl` corrigido pelo patch; renderização real em GL Compatibility pendente de inspeção visual. |
| Ferramentas Dev (`dev_tools_panel.gd`) | IMPLEMENTADO PARCIALMENTE | `[F1]` exibe atributos, `CombatLog`, simulação R6+7 e botão para vitrine; será expandido na integração. |
| Animações, Áudio e Navegação (`NavigationRegion3D`) | AUSENTE | Sem malha de navegação (inimigos contornam pilares mal), sem áudio e sem animações esqueléticas. |
| Persistência / Economia de Cidades / Leilão | AUSENTE | Fora do escopo desta etapa (P2/P4/P5 do plano Antigravity). |

## 4. Auditoria de Fontes Duplicadas (Antes da Integração v1)

1. **HP do jogador:** `PlayerCtrl.hp` (controla jogo) vs `EntityState.hp` (sincronizado apenas parcialmente).
2. **Recursos do jogador:** `PlayerCtrl.resource` vs `EntityState.resource`/`sp`.
3. **Dano de ataque básico e skills:** `CombatMath.compute_damage` (usado por `SkillEffects`) vs `CombatRules.resolve_attack` (usado em `ActionSystem`).
4. **Críticos e Defesa:** `CombatMath` (`75%` cap, `1.75x`, `def/(def+100+15*lv)`) vs `CombatRules` (sem `1.5x/2.0x` fixo, ignora Hard DEF/esquiva, preserva Soft DEF/esquiva perfeita, `0.90*DEF/(DEF+400)`).
5. **Cooldowns e Conjuração:** `SkillExecutor` vs `ActionSystem`/`EntityState.cooldowns`.
6. **Decisão de IA inimiga:** `EnemyCtrl._physics_process` vs `AIController`.
7. **Velocidade de arma:** `skills.json["cooldown"]` vs `CombatRules.weapon_attacks_per_sec`.
8. **Inventário/Equipamentos:** `InventorySys` (`Dictionary` gerados por `ItemGenerator`) vs `InventoryService` (`EquipmentInstance` R0–R10).
9. **Experiência e Morte:** `GameState.add_exp` vs `EntityState.finalize_death(killer)`.
10. **Duplicação de `data/`:** `classes.json`+`specs.json` vs `classes_8_20_60.json`; `items.json` vs `items_system.json`; `reactions.json` vs `abilities_core.json`. *(Mantidos por compatibilidade com as 20 classes e 60 specs existentes.)*

## 5. Defeitos P0 Já Reproduzidos / Corrigidos em `b1c4f87` + `CP_Godot48_b1c4f87.patch`
- `enrichment_shader_demo.gd:28`: inferência de tipo inválida em `var lvl := 9 if is_electric_demo else LEVELS[i]` → corrigida pelo patch para `var lvl: int`.
- `tests/run_all_tests.gd`: executado como `SceneTree` via `--script` falhava ao resolver autoloads `CombatLog`/`DataDB` → corrigido pelo patch para rodar como `Node` em `tests/run_all_tests.tscn`.
- `T04`, `T21`, `T22`: erros de preparação de fixture → corrigidos pelo patch + novo `T41` (recurso insuficiente) + liberação de `_fixtures`.
- `P0.1` interrupção/morte com timers multi-hit: `cast_generation` em `SkillExecutor` + checagem em `SkillEffects._repeat`.
- `P0.2` perda de item em baú com mochila cheia: `LootChest.interact` verifica retorno de `add_item`.
- `P0.3` cura gratuita ao equipar/desequipar: removido `+ maxf(0.0, max_hp - old_max)` em `PlayerCtrl.recalculate_vitals` e garantido em `EntityState.recompute_derived_stats`.
- `P0.10` alvo perdido na fila: `queued_target_ref` preservado em `SkillExecutor`.
- `P0` morte dupla / thorns recursivo: `_dead` guard em `EnemyCtrl._die` e `_in_thorns` guard em `PlayerCtrl.take_damage`.
