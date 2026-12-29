# Decisões Provisórias e Questões em Aberto

## Decisões Técnicas Provisórias (Para Revisão do Game Designer)
1. **Escalas de atributos derivados em `CombatRules.derive_combat_stats`:**
   - `HP = base + VIT*18 + STR*2`, `SP = base + VOL*8 + INT*4`, `PhysPower = STR*2.4 + DEX*0.6`, `MagPower = INT*2.6 + RAC*0.5`.
   - `SoftMDEF` usa a mesma curva de `SoftDEF` aplicada a `VOL` (`0.5*VOL + VOL²/200`).
2. **Curva ASPD recalibrada:** `AGI` pesa `0.0052` (~3.7× mais que `DEX = 0.0014`), `base_aps` varia de `0.65` (martelo) a `1.10` (adaga). Exige arma leve + 99/99 + `+18% ASPD` de equipamentos/encantamentos para atingir `2.0/s` por arma.
3. **Eficiência de `R10`:** mantida em `3.00` (igual a `R9`) para não presumir superioridade arbitrária antes da definição final do GDD.
4. **Tempo em estado Caído:** `15.0 + VIT * 0.45` segundos.
5. **Qualidade 1–10★:** `0.85` a `1.20` linear sobre a base material.
6. **Penalidade da mão secundária sem maestria:** `×0.70` na cadência.
7. **Integração híbrida `InventorySys` ↔ `EquipmentInstance`:** `InventorySys` continua aceitando dicionários gerados por `ItemGenerator` para preservar a loja/HUD existentes e os converte em `EquipmentInstance` ao sincronizar com `EntityState.equipment`.
8. **Questão de design sobre `CombatMath` legado:** mantido apenas para geometria/curva de EXP (`effective_xz_distance`, `xp_for_level`, `dr_multiplier`) e fallback sem `EntityState`; toda resolução real com `EntityState` passa por `CombatRules.resolve_attack`.

## Questões em Aberto no GDD v0.1 (Não Decididas Aqui)
- Interação exata entre crítico e **aparar (Parry)**.
- Rótulo oficial do primeiro nível após polimento de `R0`.
- Quanto da invenção de técnicas por mestres será composição livre vs técnicas preparadas.
- Extensão exata do poder de confisco governamental sobre bens pessoais.
- Formar expedição inteira apenas com personagens da própria conta.
- Valor definitivo de eficiência de relíquias únicas `R10`.
