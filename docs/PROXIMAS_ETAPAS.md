# Próximas Etapas — Cidades Perdidas

1. **Validação visual real no Godot 4.8 (GL Compatibility):**
   - Inspecionar `scenes/ui/hud.tscn` em `1280×720`, `1600×900`, `1920×1080` e `2560×1440`.
   - Inspecionar `scenes/dev/enrichment_showcase.tscn` comparando `+0, +2, +4, +6, +8, +9, +10` e `Elétrica +9`.
2. **Eliminar completamente o espelho legado `GameState.equipment_bonuses`:** migrar HUD de inventário e mercado para ler/manipular diretamente `EquipmentInstance` dentro de `EntityState.inventory_items` e `EntityState.equipment`.
3. **Navegação e Linha de Visão:** adicionar `NavigationRegion3D` à `arena_map.tscn` e raycast de LOS real dentro da chamada `ai_ctrl.evaluate_indexed(...)` em `EnemyCtrl`.
4. **Fatia Jogável da Caravana da Comporta (P3):** estrada com ponte, comporta rompível, inundação real deslocando entidades e expondo carga, caixa com identidade persistente e contrato recuperável.
5. **Economia & Oficina (P5):** polimento R0 e refino em NPC de oficina com proteções, seguro e resíduos rastreáveis.
6. **Persistência e NPCs autônomos (P4):** salvar/carregar estado de entidades individuais e contratos offline sem duplicação.
7. **Áudio, animações e feedback tátil:** hitstop, screen shake, `Trail3D` para cortes/projéteis e efeitos sonoros.
8. **Consolidação de `data/`:** unificar `classes.json`+`specs.json` com `classes_8_20_60.json`, e `items.json` com `items_system.json` após validação.
