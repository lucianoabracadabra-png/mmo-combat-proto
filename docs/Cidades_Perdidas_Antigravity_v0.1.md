# Cidades Perdidas | Plano de produção e auditoria 09B
28 de dezembro de 2026 · Proposta para validação · Documento complementar ao GDD mestre

## Instrução inicial para o Antigravity

Leia o GDD mestre. Faça um inventário da versão atual antes de editar. Registre branch, revisão, cenas de entrada, sistemas realmente usados e testes existentes. A análise anterior identificou main à frente de master e riscos que podem já ter sido corrigidos. Confirme o estado atual e preserve o trabalho local. Entregue primeiro P0 e P1 em alterações separáveis. Não implemente a visão inteira em uma passagem. Para cada alteração, informe cenário reproduzível, resultado anterior, resultado novo, arquivos, regressões e decisão de design pendente. Separe teste lógico de validação visual.

## A fatia proposta · A caravana da comporta

Uma praça compartilhada, uma oficina, um leiloeiro, um contratante, uma estrada com ponte, uma comporta e um depósito inundável. Um mercenário contratado pode substituir um membro ausente. O grupo precisa trazer ferramentas para reabrir uma oficina. Ao retornar, a oficina oferece um serviço que muda a próxima saída.

### Uma escolha que atravessa todos os sistemas

Na ponte, um arqueiro ocupa a margem alta. A comporta pode ser rompida. A água desloca inimigos e torna descargas perigosas, inclusive para aliados no mítico. A inundação também expõe a carga. Um carregador caído pode ser arrastado à fogueira. Se um inimigo fugir com a caixa, o contrato continua pendente e surge uma recuperação. Recuperar a mesma caixa liquida a entrega uma vez. O nome do portador, uma marca da oficina e a condição da caixa permitem reconhecê-la.

| Caminho | Custo observável | Efeito na segunda viagem |
|---|---|---|
| Proteger a ponte | Mais combate e reparos | Rota preservada |
| Romper a comporta | Atalho ofensivo e risco à carga | Desvio ou contrato de reparo |
| Negociar passagem | Ouro, informação ou compromisso | Contato e dívida persistentes |
| Retirar-se com o ferido | Entrega parcial ou pendente | Sobrevivente revela a rota do ladrão |

**Meta de teste proposta.** Uma sessão de 15–25 minutos e uma segunda saída curta. O jogador deve explicar o preço da sua escolha sem depender de um relatório técnico. Começar com normal. Testar heroica e mítica sobre a mesma geografia.

## Sequência por dependência

| Entrega | Trabalho | Condição de saída |
|---|---|---|
| P0 · Integridade | Reproduzir interrupção, alvo aliado, troca de HP, saque cheio, inventário a 720p e estado compartilhado indevido | Dois agentes agem sem contaminar recursos, efeitos ou alvos. Regressões documentadas |
| P1 · Combate | Uma arma pesada, duas leves, escudo, cura, disparo de contato, projétil guiado, descarga e interrupção | Observador identifica causa de acerto, erro, defesa, morte e interrupção |
| P2 · Carga | Item individual, grade e peso, contrato, reserva, transporte, perda, resgate e entrega | Uma caixa e um pagamento mesmo após reconexão |
| P3 · Caravana | Montar a estrada, comandante, comporta, fogueira e escolhas da fatia | Duas rotas produzem consequências distintas na próxima saída |
| P4 · Persistência | NPC autônomo, contrato offline, tomada de controle, substituição, risco e retorno | Nenhum equipamento ou agente de combate duplicado |
| P5 · Praça | Oficina recuperada, fabricação, leilão regional e proteção de refino | Um item pode nascer, circular, ser usado, quebrar e deixar resíduos rastreáveis |
| P6 · Escala | Variar dificuldade, testar quatro golpes/s, grupos, filtros de luz e combate simultâneo | Relatório de legibilidade, economia, carga e estratégias dominantes antes de ampliar catálogo |

Reaproveitar cenas e personagens existentes onde servirem ao teste. Reservar política continental, aposentadoria em massa e civilizações temporais para quando a consequência local já persistir. Isso é ordem de produção sugerida, sem corte na visão final.

## Auditoria de atomicidade · propostas operacionais

Uma operação concluída pode ser consultada novamente sem repetir prêmio ou destruição. Uma operação interrompida precisa terminar em um estado válido e verificável. Distinguir mudança econômica consumada de efeitos visuais ainda em reprodução.

| Operação | Mudanças que precisam concordar | Falha a provocar |
|---|---|---|
| Liberar magia | Ação válida, recurso, recarga e emissão de efeito | Interromper no instante de liberação. Só uma resolução vence |
| Trocar kit | Itens, atributos derivados, máximos, recargas e barra | Alternar bônus de HP vinte vezes. Nenhuma cura gratuita |
| Distribuir saque | Elegibilidade, vencedor, localização e capacidade | Vencedor desconecta com mochila cheia. Item fica reservado e rastreável |
| Contrato | Aceite da entrega, custódia, liberação do ouro e baixa da obrigação | Entregar duas vezes ou cancelar durante a entrega |
| Leilão | Oferta, reserva, liberação do lance vencido e propriedade | Dois compradores usam compra imediata no encerramento |
| Refino | Insumos, proteção, resultado, nível, componentes e resíduos | Reconectar após conhecer o resultado. Não repetir a rolagem |
| Seguro | Apólice, perda real, franquia e indenização | Solicitar pagamento duas vezes ou segurar componentes já protegidos |
| Relíquia R10 | Original, portador e retorno ao mundo | Proprietário retorna durante transferência ao chefe |
| Controle offline | Corpo ativo, equipamento, comando, EXP e contrato | Retomar o controle no instante da morte ou do pagamento |
| Confisco e guerra | Autoridade, custódia, direito de contestação e compensação quando aplicável | Governo muda enquanto a carga atravessa a fronteira |

### NPC espelho

Proposta mais conservadora. O proprietário pode assumir o corpo no local. Se preferir sair, o grupo recebe um substituto com competência equivalente quando disponível. Um espelho temporário pode preservar função e aparência autorizada, com equipamento funcional sem valor comercial. Não transferir cartas, R10, segredos ou propriedade do original. Encerrar o espelho no primeiro ponto seguro ou ao fim do contrato. Definir se a vaga rende EXP ao dono após a separação. Recomenda-se encerrar o ganho na separação.

**Teste decisivo.** O espelho cai na mítica enquanto o original vende sua espada na capital. O cadáver não pode produzir outra espada. Se a espada já estiver exposta a saque na operação, a venda é bloqueada até resolver sua custódia.

## Casos de balanceamento prioritários

1. Crítico de 120 contra resistência 40 resulta em 80%. Com esquiva perfeita independente de 10%, sem barreira ou bloqueio, 72% das tentativas resultam em crítico. A esquiva comum só atua nos 20% restantes que passaram pela perfeita. Contra esquiva comum de 100%, os demais golpes falham.
2. Duas armas no teto, duas ativações por segundo cada. Com veneno local de 10% em uma arma, dois acertos elegíveis dão 19% de chance de ao menos uma aplicação no segundo. Com o mesmo efeito independente em ambas, quatro acertos dão 34,39%. Não copiar o efeito local para outra arma.
3. Reflexão que ativa retaliação que ativa reflexão. Proposta de encerrar apenas a repetição causal sem custo novo. Manter combinações explicitamente autorizadas e registrar a origem. Validar também casos legítimos com recurso finito.
4. EXP de grupo. Comparar 40/40/40/40/40, entrada de 45, nível ganho durante a sessão e NPC contratado. Medir EXP por hora, expulsões incentivadas e recompensa contratual. Não conceder recompensa institucional pela simples circulação entre personagens próprios.
5. Sorte. Criatura define disponibilidade na derrota. Registrar LUK individual aplicável nesse instante. Baú com conteúdo preexistente conserva o conteúdo. Polimento, abertura ou processamento só usam LUK se possuírem etapa sorteável própria. Não sortear o mesmo benefício duas vezes.
6. Refino R9. Com as chances básicas e extras, chegar a +4 em um ciclo tem probabilidade 0,33 + 0,67 × 0,70 = 0,799. Sucesso até +10 em um ciclo é 0,000139825%. Com 1% na etapa final e proteção de +9 em cada tentativa, são 100 tentativas finais em média e cerca de 299 para 95% de chance acumulada. Contabilizar proteção paga em toda tentativa conforme regra da receita. Medir custo mediano, médio e de 95% dos casos em relação ao preço do item.
7. Monopólio. Remover uma fonte de minério e verificar contrabando, pesquisa, demanda, migração e intervenção política sem criar estoque invisível. Distinguir fonte essencial neutra de disponibilidade infinita de todo recurso estratégico.
8. Mundo. Um descobridor vende coordenadas, ativa o chefe, sai do grupo e tenta reivindicar o prêmio. Preservar reconhecimento, exigir contribuição para saque e testar expiração de prioridade.
9. Captura. Antes de permitir a remoção definitiva de uma criatura, listar missões obrigatórias, receitas e acessos que dependem dela. Se for a única passagem para progressão estrutural, propor caminho alternativo antes da publicação.
10. Cidade arruinada. Rastrear depósito, inventário, refugiados, dívidas e ruínas. Um contrato não some com o edifício. Uma nova expedição não recria os bens que já foram evacuados.

## Critério de intervenção

Manter as quinze histórias da pergunta 40 como cenários admissíveis, incluindo monopólio, sorte em massa, chefe equipado e cidade móvel. Corrigir inconsistência de propriedade, geração infinita sem custo, supressão generalizada de alternativas ou ausência de resposta viável. Medir separadamente vantagem legítima localizada e estratégia dominante. Evitar invalidar conquistas anteriores de boa-fé.

## Registro original da 09B

Para conferir interpretações com o questionário desta conversa. Cada posição preserva a escolha do autor.

| Nº | Opções | Nº | Opções | Nº | Opções | Nº | Opções |
|---|---|---|---|---|---|---|---|
|1|ACDFG|11|AEDC|21|AF|31|BF|
|2|A|12|A|22|ADEG|32|Todas|
|3|ADEFG|13|Todas|23|ACDEFG|33|ABCDFG|
|4|AB|14|ACDE|24|ABCDE|34|ABCDEF|
|5|ABCDEFG|15|ACEF + NPC espelho|25|ABCDEF|35|ABCDEFG|
|6|ADEF|16|ACD|26|Todas|36|ABCDEFG|
|7|A|17|ACFG|27|AC|37|ADF|
|8|ABF|18|ACDEF|28|ACDEFG|38|ABCDEFG|
|9|AD|19|ABDEF|29|ABCDEF|39|ABCDEF|
|10|ABCDEG|20|AE|30|ABCDEF|40|Todas|
