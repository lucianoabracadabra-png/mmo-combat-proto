# Evolução 8-20-60

## Entrou
- 20 classes com kit próprio (básico + 4) e 60 assinaturas, tudo em `data/`.
- `skill_effects.gd`: vocabulário único de efeitos (dano contínuo, escudo, cura gradual, buffs, empurrão, domínio, execução, detonação, linha, cone, vários impactos).
- Projéteis, áreas de perigo no chão que podem ser desviadas, clarões de impacto, barra de conjuração sobre cada inimigo.
- Calor do Engenheiro como recurso invertido; reações escalam com Poder; Eclipse alcançável.
- Correções: vida ao subir de nível, custo reduzido, derrota repetida, Endless repetindo ondas, botões clicáveis, consumíveis, status de item sem efeito, conjuntos de 4 peças.
- Validador de dados no boot.

## Adaptações (diferem da bíblia)
| Bíblia | Aqui, por enquanto |
|---|---|
| Aliados (cura, buff, Transfer) | Valem para o jogador; Transfer virou escudo + provocação |
| Totens, torretas, clones, estandarte | Área ou buff temporário, sem entidade própria |
| Mimic | Interromper uma conjuração concede poder |
| Purge | Inimigos ainda não têm buffs para remover |
| Charm | Alvo ataca os outros inimigos (elite e chefe perdem postura) |
| Furtividade | Esquiva, velocidade e poder por 4 s |
| Formas do Druida | Buff, sem troca de modelo |
| Imunidade a empurrão do Cavaleiro, quebra do estandarte | Não implementado |

Os atributos por especialização (`stat_mods`) e os números das habilidades são um primeiro chute, sem balanceamento.
As habilidades que completam o kit de 4 de cada classe são propostas novas; a bíblia define só duas de base.

## Ainda falta
Navegação, linha de visão nos pilares, totemista e fases de chefe, som, animação, runas.
