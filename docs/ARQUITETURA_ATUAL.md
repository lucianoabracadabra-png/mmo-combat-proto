# Arquitetura Atual — Cidades Perdidas (`fix/foundation-integration-v1`)

## Visão Geral
Projeto em **Godot v4.8.stable** com renderizador **GL Compatibility (OpenGL 3.3)** e física **Jolt Physics**, estruturado com separação entre:

- **Definição de conteúdo (`res://data/`):** JSONs data-driven carregados pelo autoload `DataDB` e validados por `DataValidator`.
- **Simulação e regras puras (`res://scripts/core/`, `res://scripts/items/`, `res://scripts/ai/`):**
  - `AttributeSystem` (`attribute_system.gd`): 9 atributos (`STR/AGI/DEX/INT/RAC/PER/VIT/VOL/LUK`), camadas `natural / equipment / temp_buffs / penalties`, custo `2 + floor((v-1)/10)` (1→99 = 628 pts), orçamentos `1273` / `1500`.
  - `CombatRules` (`combat_rules.gd`): camada única e provisória de fórmulas (`Hard DEF/MDEF`, `SoftDEF`/`SoftMDEF`, `crit` sem `1.5x/2.0x` fixo, esquiva perfeita/convencional, `ASPD` calibrado com teto `2.0/s` por arma, `GCD` `1.5s`/`0.75s`).
  - `DifficultyConfig` (`difficulty_config.gd`): `Normal`, `Heroica`, `Mítica`.
  - `EntityState` (`entity_state.gd`): estado individual por entidade (identidade, facção, atributos, recursos, `HP/SP/Shield`, equipamentos por mão, inventário, cooldowns, efeitos com profundidade causal máxima, `LifeState` incluindo `DOWNED`/`BEING_RESCUED`/`DEAD`, morte/XP atômicos).
  - `ActionSystem` (`action_system.gd`): ciclo de vida de ação explícito, fila preservando `target_ref`, interrupção sem consumo, `dual-wield` independente por mão, guarda contra loops de reflexão, e log completo via `CombatLog`.
  - `EquipmentInstance` (`equipment_instance.gd`): instâncias individuais `R0–R10`, qualidade `1–10★`, excelência (dobra apenas opcionais nativos elegíveis), componentes, encantamentos, procs locais e estado `is_destroyed` vs `is_r0_recoverable`.
  - `RefinementSystem` (`refinement_system.gd`): polimento R0, saltos de 33% até +4, limites seguros, destruição/proteções independentes e cálculo analítico exato.
  - `InventoryService` (`inventory_service.gd`): operações atômicas (`equip`, `unequip`, `transfer`, `loot_item`, `distribute_loot`) com `fallback_container`.
  - `SpatialGrid` (`spatial_grid.gd`) + `AIController` (`ai_controller.gd`): 3 arquétipos (`MELEE_FIGHTER`, `RANGED_ATTACKER`, `SUPPORT`), percepção limitada, marcas táticas e consultas espaciais em `O(k)` com throttling escalonado.
- **Apresentação / Cenas (`res://scenes/`):**
  - `PlayerCtrl` (`player_ctrl.gd`) e `EnemyCtrl` (`enemy_ctrl.gd`): propriedades `hp`, `max_hp`, `resource`, `max_resource`, `shield` delegam diretamente para `EntityState` (fonte única de verdade).
  - `Projectile` (`projectile.gd`): contratos reutilizáveis (`HOMING`, `STRAIGHT`, `BALLISTIC`, `PIERCING`, etc.) com raycast contínuo anti-tunneling em `WorldStatic`.
  - `EnvironmentInteraction` (`environment_interaction.gd`): bacia de água funcional e caixote destrutível na `arena_map.tscn`.
  - `enrichment_showcase.tscn` + `enrichment_overlay.gdshader`: demonstração visual da película `+0..+10` separada de material e encantamento elétrico.
  - `hud.tscn` + `hud_main.gd` + `dev_tools_panel.gd`: interface com `ScrollContainer` responsivo e painel interno `[F1]` separado da progressão.
- **Autoloads ativos (`project.godot`):** `DataDB`, `EventBus`, `GameState`, `CombatLog`.
