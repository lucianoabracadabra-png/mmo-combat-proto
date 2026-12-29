# Fórmulas de Combate — Cidades Perdidas

Todas as fórmulas abaixo residem **exclusivamente** em `scripts/core/combat_rules.gd`, `scripts/core/attribute_system.gd` e `scripts/items/equipment_instance.gd`. Fórmulas marcadas **[PROVISÓRIO]** aguardam balanceamento final.

## 1. Atributos (Confirmado no GDD)
- Atributos naturais: `1` a `99`.
- Custo de evolução de `v` para `v+1`: `2 + floor((v - 1) / 10)`.
- Custo acumulado `1 → 99`: **`628` pontos**.
- Orçamentos de referência: **Convencional `1.273`** (`99/99/9`), **Transcendente `1.500`** (`99/99/57`).
- Atributos equipados/totais: **sem teto geral adicional**.

## 2. Cadência, GCD e Velocidade de Ataque **[PROVISÓRIO]**
- `GCD = clamp(1.5 / (1 + (RAC * 0.6 + haste_pct) / 100), 0.75, 1.5)` segundos.
- `CastTime = fixed + variable / (1 + (RAC * 1.1 + haste_pct) / 100)`.
- **ASPD por arma (recalibrado nesta entrega):**
  ```
  raw_aps = base_aps * (1 + AGI * 0.0052 + DEX * 0.0014 + bonus_aspd_pct / 100)
  if has_offhand_penalty: raw_aps *= 0.70
  final_aps = clamp(raw_aps, 0.2, 2.0)
  ```
  - `base_aps` por categoria: `adaga=1.10`, `manopla=1.05`, `espada=0.95`, `arco=0.90`, `lanca=0.80`, `machado=0.72`, `cajado=0.70`, `martelo=0.65`, `desarmado=0.85`.
  - Exemplos:
    - Adaga `AGI 5 / DEX 5 / +0%`: **`1.14/s`**.
    - Adaga `AGI 99 / DEX 99 / +0%`: **`1.82/s`** (não atinge teto sem equipamento!).
    - Adaga `AGI 99 / DEX 99 / +18% ASPD`: **`2.00/s`** (teto absoluto; `4.00/s` com dual-wield + maestria).
    - Espada `AGI 99 / DEX 99 / +18%`: **`1.74/s`**.
    - Martelo `AGI 99 / DEX 99 / +18%`: **`1.19/s`**.

## 3. Resolução de Ataques (`CombatRules.resolve_attack`)
1. Parede/obstáculo bloqueia o ataque (`WALL_BLOCKED`), inclusive crítico.
2. **Esquiva Perfeita (`LUK`):** `clamp(LUK * 0.22 + bonus, 0, 80)` — evita inclusive crítico.
3. **Crítico efetivo:** `clamp(crit_atacante - crit_res_alvo, 0, 100)`. (Permite nominal `>100%`, ex.: `120% - 40% = 80%`.)
4. **Esquiva convencional (`AGI` vs `precisão`):** `clamp(dodge - multi*10 - costas*25 - comprometido*35 - acc + 20, 0, 100)` — pode chegar a `100%`; ignorada por crítico.
5. **Dano variável da arma:** `DEX` eleva o mínimo físico; `PER` eleva o mínimo mágico. **Crítico usa sempre o máximo da arma.** Sem multiplicador universal `150%`/`200%`.
6. **Hard DEF / Hard MDEF [PROVISÓRIO]:** `0.90 * DEF / (DEF + 400)` (ignorada por crítico).
7. **Soft DEF / Soft MDEF [PROVISÓRIO]:** `0.5 * VIT + VIT² / 200` (e equivalente em `VOL`). **Preservada contra crítico.**
8. Resistência elemental, mitigação ativa, bloqueio (aplicado inclusive em crítico) e escudo.
9. Dano final pode chegar a **`0.0`**.

## 4. Equipamentos R0–R10 e Enriquecimento (Confirmado no GDD)
- Fórmula estrutural: `Base × Qualidade × (EficiênciaRank + BônusEnriquecimento) + OpcionaisNativos(×2 se Excelente) + Componentes + Encantamentos`.
- `R6 +7 = 200% + 65% = 265%`.
- `R9 +10 = 300% + 150% = 450%`.
- **Analítico R9 (GDD 09B):**
  - Ciclo → `+4`: `0.33 + 0.67 × 0.70 = 0.799` (`79.9%`).
  - Ciclo único → `+10`: `0.000139825%`.
  - Etapa final `+9 → +10` (`1%`): média `100` tentativas, `95%` acumulado em `299` tentativas.
