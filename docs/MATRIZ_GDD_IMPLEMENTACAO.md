# Matriz GDD vs Implementação — Cidades Perdidas

| Domínio do GDD v0.1 | Status | Onde / Observação |
|---|---|---|
| 9 Atributos (`STR/AGI/DEX/INT/RAC/PER/VIT/VOL/LUK`, 1–99, custo 628, orçamentos 1273/1500) | Implementado | `scripts/core/attribute_system.gd` (sem teto em atributos equipados) |
| Independência de entidades (atributos, recursos, cooldowns, efeitos, alvo) | Implementado e integrado | `scripts/entities/entity_state.gd` conectado a `PlayerCtrl` e `EnemyCtrl` |
| Ciclo de vida de ação + fila preservando alvo original | Implementado e integrado | `scripts/combat/action_system.gd` + `SkillExecutor` |
| Dual-wield independente (2.0/s por arma, 4.0/s máx., efeitos locais isolados) | Implementado e calibrado | `CombatRules.weapon_attacks_per_sec`, `ActionSystem.try_weapon_attack` |
| Resolução 09B (crítico >100% − res, ignora Hard DEF/esquiva, preserva Soft DEF/esquiva perfeita, dano 0, sem 1.5x/2.0x fixo) | Implementado e integrado | `CombatRules.resolve_attack` + `CombatLog` |
| Projéteis e colisão contínua contra paredes | Implementado (núcleo) | `Projectile` (`HOMING`, `STRAIGHT`, `BALLISTIC`, `PIERCING`); contratos `RICOCHET`/`CHAIN`/`ORBITAL`/`BEAM` documentados |
| Interação ambiental (água + raio/fogo, caixote destrutível) | Implementado (1ª versão) | `EnvironmentInteraction` na `arena_map.tscn` |
| Efeitos, acúmulo, expiração e prevenção de reflexão circular | Implementado | `EntityState.add_effect` (`MAX_REFLECTION_DEPTH = 4`, `causal_id`) |
| IA com 3 arquétipos, percepção limitada e marcas táticas | Implementado e integrado | `AIController` + `SpatialGrid` usados por `EnemyCtrl` |
| Estado Caído, resgate e morte atômica | Implementado (núcleo) | `EntityState` (`ALIVE/DOWNED/BEING_RESCUED/DEAD/RESURRECTING`), testado em `T27` e `I10` |
| Equipamentos `R0–R10`, excelência, enriquecimento `+0..+10`, polimento R0, saltos 33% até +4 | Implementado (fundações P2) | `EquipmentInstance`, `RefinementSystem` (`R6+7=265%`, `R9+10=450%`) |
| Inventário atômico / distribuição sem duplicação ou perda | Implementado | `InventoryService` + `LootChest` preservando item se cheia |
| Dificuldades Normal / Heroica / Mítica | Implementado (núcleo) | `DifficultyConfig` aplicado a HP/dano/recompensa em `EnemyCtrl` |
| Película visual de enriquecimento `+0..+10` + encantamento elétrico +9 | Implementado (requer validação visual) | `scenes/dev/enrichment_showcase.tscn` + `shaders/enrichment_overlay.gdshader` |
| Ferramentas Dev (`[F1]`) + `CombatLog` | Implementado | `scripts/ui/dev_tools_panel.gd` + `scripts/combat/combat_log.gd` |
| Fatia da Caravana da Comporta (estrada, ponte, comporta, contrato persistente) | Pendente (P3) | Próxima grande entrega conforme plano Antigravity |
| Áudio, animações esqueléticas, `NavigationRegion3D` | Pendente | Ainda não iniciados |
| Economia regional, leilão, seguro, feudos, política, servidor autoritativo | Pendente (P4–P6+) | Fora do escopo da fundação v1 |
