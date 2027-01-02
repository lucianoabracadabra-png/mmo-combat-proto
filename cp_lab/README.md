# Cidades Perdidas • Caravana 05

No projeto do Git abra cp_lab/lab.tscn e pressione F6. O menu principal continua intacto. A rodada 05 mantém o nome do script caravana_03.gd para preservar as referências da cena.

## Treino e equipamentos

Antes de andar, use M para alternar entre a escolta e o treino de três ondas com carroça parada. O treino dura até 90 s de combate e não paga moedas. F libera a próxima onda com até 45 HP recuperados. Escolha o kit antes da partida, no resultado ou entre ondas. R volta à preparação. O alterna visão superior e oblíqua. Q/E giram ambas.

| Tecla | Kit | 1 ou clique | 2 | 4 |
|---|---|---|---|---|
| 5 | Guerreiro | Talho gera Ímpeto | Golpe de Peso gasta Ímpeto | Arco de Ferro frontal |
| 6 | Mago | Pulso direto | Erupção fixa o chão no início do cast | Nova ao redor do mago atrasa o Bruto |
| 7 | Arqueiro | Disparo gera Foco ao acertar | Perfuração atravessa inimigos e consome Foco | Rajada gasta 1 Foco para atirar nos alvos em alcance |

8 alterna entre as duas armas do kit. T automatiza apenas o ataque básico. 3 continua sendo uma interrupção curta de 2,9 m para todos. A magia recupera 7 de mana/s. Flechas seguem em linha reta a 18 m/s e podem errar ou ser interceptadas por outro inimigo. A carroça não intercepta. A espada usa as regras da 04. O machado aumenta o dano e o tempo de preparação. Varinha e arco curto são mais rápidos. Cajado e arco longo têm mais alcance. O arco longo perde dano se o arqueiro andar durante a preparação.

As geometrias em gear.json vêm dos lotes CP_Weapons_W01, W09 e W06. IDs do Artefatário R2: CP-A001, A002, A041, A042, A026 e A027. Para exportar fora do editor, inclua cp_lab/gear.json no pacote. Só as malhas e identidades são do catálogo. Os valores e kits são experimentais. A simulação continua independente do sistema de classes do MMO.

Teste adicional: godot --headless -s cp_lab/kits_test.gd. O bot de treino sem guarda caiu na terceira onda com a espada. O teste atual usa guarda no fim da antecipação do Bruto quando o guerreiro está em recarga e mirando nele. Compare vida, caixas, tempo e vontade de repetir. A referência de recordes da escolta separa armas e começa do zero nesta versão.

## Recuperação de caixas
Após um roubo, corra até a caixa amarela e aperte F a até 1,7 m em 3,5 s. Shift ajuda a chegar. O indicador mostra a direção relativa à câmera. O resgate devolve a caixa diretamente à carroça e mantém o lacre rompido. A última caixa também pode ser recuperada. A carroça espera nesse caso e o Bruto continua atacando.

Compare atacar primeiro o Bruto ou o Saqueador, com e sem resgate. Os modos 0 a 3 acompanham sem atacar, focam o Bruto, focam o Saqueador ou focam o Saqueador com blindagem. Os modos 4 e 5 tentam recuperar caixas com prioridade inicial no Bruto e no Saqueador, respectivamente. A segunda onda começa com foco no Saqueador nos dois casos. O último campo da saída registra recuperações.

- C antes de começar ou no resultado alterna Escolta, Carga selada e Expresso. A escolha vale para a próxima partida. Só uma entrega rende moedas. Uma caixa reposta não apaga o roubo. O relógio do Expresso para no posto e na pausa.
- T liga ou desliga Talho automático no alvo em alcance. Desligue para reservar a recarga para outra ação. 4 usa Arco de Ferro instantâneo de 150 graus e alcance de 3,2 m, centrado na direção do alvo. Custa 1 de Ímpeto mesmo se errar. Um acerto causa 22 de dano por inimigo. Não há teste de obstrução.
- V mostra um marcador verde com a posição do jogador na melhor entrega anterior, amostrada a 10 Hz. Maior renda vence, depois menor tempo. Repita o contrato no mesmo lado e com a mesma melhoria para comparar. O lado inverte a cada viagem. O fantasma não colide e não reproduz comandos. Na parada o tempo de referência fica congelado.
- Dados locais em user://cp05_records.json e user://caravana05.jsonl. O saldo dura a sessão. Não versione registros pessoais. Em modo headless os recordes ficam em memória.
- Para verificar a partir da raiz rode godot --headless -s cp_lab/test.gd, godot --headless -s cp_lab/smoke.gd e godot --headless -s cp_lab/contracts_test.gd. O teste de cena usa entradas simuladas e força a chegada. As doze rotas são simulações completas. Os bots usam o contrato comum. Ainda falta validar a leitura da tela com pessoas.
## Teclado e mouse
- WASD move em relação à câmera. Q/E ou arrastar com o botão direito giram. Setas não giram.
- Tab alterna o alvo. A distância aparece no painel. Aproxime-se até 2,9 m.
- Segure 1 ou botão esquerdo para repetir Talho. Solte e use 2 após a recarga para gastar Ímpeto. Ficar parado fortalece o golpe.
- Use 3 durante o aviso amarelo para interromper um golpe ou afastar o ladrão. Recarga de 9 s. Solte a guarda antes de atacar.
- Espaço mantém guarda frontal. Shift dá um passo rápido na direção do movimento ou para a frente, sem invulnerabilidade.
- P ou Esc pausa e retoma. Perder foco pausa a viagem. R reinicia. Se estiver no resultado, R prepara a próxima viagem.
- A carroça acompanha você em um raio de 5 m. Na área amarela, elimine os dois inimigos, aproxime-se da carroça e use F. Escolha 1 para curar até 55 HP ou 2 para repor uma caixa. O relógio para na estação. A segunda emboscada vem do lado oposto.
- Entregue as caixas na faixa verde. No resultado, B compra blindagem ou G reforça a guarda por duas moedas para uma viagem. Enter parte novamente. Saldo só durante a sessão.

