# Regras do Projeto (`mmo_combat_proto`)

* **Compatibilidade:** O projeto usa **Godot v4.8** com renderizador **Compatibility (OpenGL 3.3)**; não use recursos exclusivos de Forward+ (`Decal` complexo, SDFGI, névoa volumétrica). Use malhas simples *Unshaded* para telegráficos e superfícies.
* **Proibição de Hardcode de Classe:** Nunca escreva `if class_name == "Mago": ...` dentro de `enemy_ctrl.gd` ou `hud_main.gd`. Toda skill, custo, reação, item e onda deve ser lida dos JSONs via `DataDB`.
* **Separação de Raycasts:** Cliques de seleção consultam `Enemies | Interactables`; projeção de retículo no chão consulta exclusivamente `GroundRaycast`.
* **Física e Estabilidade:** Sempre limite `delta` (`minf(delta, 0.05)`), meça alcance em plano XZ descontando os raios dos corpos, respeite `reaction_icd = 0.75s` em reações elementais e limpe nós/timers de partículas ao encerrar cada onda.
* **Entregáveis Pequenos:** Gere e valide um Milestone por vez, mantendo `.tscn` limpos e sinais desacoplados via `EventBus`.
