# Cidades Perdidas • Caravana 04

No projeto do Git abra cp_lab/lab.tscn e pressione F6. O menu principal continua intacto. A rodada 04 mantém o nome do script caravana_03.gd para preservar as referências da cena.

## Experimento
Após um roubo, corra até a caixa amarela e aperte F a até 1,7 m em 3,5 s. Shift ajuda a chegar. O indicador mostra a direção relativa à câmera. O resgate devolve a caixa diretamente à carroça e mantém o lacre rompido. A última caixa também pode ser recuperada. A carroça espera nesse caso e o Bruto continua atacando.

Compare atacar primeiro o Bruto ou o Saqueador, com e sem resgate. Os modos 0 a 3 acompanham sem atacar, focam o Bruto, focam o Saqueador ou focam o Saqueador com blindagem. Os modos 4 e 5 tentam recuperar caixas com prioridade inicial no Bruto e no Saqueador, respectivamente. A segunda onda começa com foco no Saqueador nos dois casos. O último campo da saída registra recuperações.

- C antes de começar ou no resultado alterna Escolta, Carga selada e Expresso. A escolha vale para a próxima partida. Só uma entrega rende moedas. Uma caixa reposta não apaga o roubo. O relógio do Expresso para no posto e na pausa.
- T liga ou desliga Talho automático no alvo em alcance. Desligue para reservar a recarga para outra ação. 4 usa Arco de Ferro instantâneo de 150 graus e alcance de 3,2 m, centrado na direção do alvo. Custa 1 de Ímpeto mesmo se errar. Um acerto causa 22 de dano por inimigo. Não há teste de obstrução.
- V mostra um marcador verde com a posição do jogador na melhor entrega anterior, amostrada a 10 Hz. Maior renda vence, depois menor tempo. Repita o contrato no mesmo lado e com a mesma melhoria para comparar. O lado inverte a cada viagem. O fantasma não colide e não reproduz comandos. Na parada o tempo de referência fica congelado.
- Dados locais em user://cp04_records.json e user://caravana04.jsonl. O saldo dura a sessão. Não versione registros pessoais. Em modo headless os recordes ficam em memória.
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

