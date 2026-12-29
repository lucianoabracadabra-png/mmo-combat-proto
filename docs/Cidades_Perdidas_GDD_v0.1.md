# Cidades Perdidas | GDD mestre v0.1
28 de dezembro de 2026 · Visão do jogo completo · Rodadas 01 a 09B

Este documento consolida as escolhas de Luciano. As seções marcadas **Proposta**, **Referência** ou **Em aberto** precisam de validação. Os exemplos de histórias representam possibilidades. O plano de produção é separado da visão do jogo. Este texto descreve comportamento desejado, sem afirmar que já existe no protótipo.

## 1 · Promessa

O jogador começa como aprendiz em uma sociedade que já tem história. Pode passar de desconhecido a descobridor de uma cidade, disputar seu destino, morar ali e um dia deixar seu personagem no mundo como NPC. Outra geração pode explorar as ruínas do que ele construiu.

O jogador volta para desenvolver uma competência, descobrir algo ou superar um desafio. Feudo, profissão, montarias, loja, família e governo oferecem trajetórias opcionais. Um ferreiro pacifista pode transcender. Um aprendiz pode recusar a evolução. Um especialista pode ser devastador contra dragões e medíocre contra todo o resto.

**Teste de identidade.** Ao voltar de uma expedição, o grupo deve poder identificar o que mudou na próxima viagem. Uma passagem aberta, um aliado desaparecido, uma dívida ou uma rota conhecida valem tanto como consequência de design quanto uma arma nova.

## 2 · Mundo e narrativa

- MMO compartilhado, cidades públicas, serviços essenciais neutros, bairros e propriedades instanciadas quando apropriado. A capital mantém ao menos uma alternativa institucional para cada serviço essencial. Territórios de disputa e grandes eventos admitem mudanças profundas.
- Um desastre antigo é a principal hipótese para o desaparecimento de civilizações. Tempo, entidades, decisões políticas, isolamento e erros das próprias sociedades podem explicar casos particulares. A campanha revela relações gradualmente e admite interpretações concorrentes. Nome e explicação final permanecem abertos.
- Humanos jogáveis nesta etapa. Cultura de criação transmite conhecimentos, nacionalidade pode mudar e há quem não possua nacionalidade reconhecida. O MMO começa com um aventureiro comum. A campanha privada admite protagonismo próprio.
- Um dia real equivale a um dia no mundo principal. Personagens jogáveis não morrem de velhice. NPCs podem formar famílias, adotar, educar, transcender, se aposentar e deixar sucessores. A campanha offline usa patrimônio separado e pode congelar ou acelerar o tempo, oferecer cenários históricos e finais próprios. Cooperação privada futura.
- Sem temporadas obrigatórias no servidor principal. Contratos, encontros, eventos de calendário e atividades recorrentes convivem com oportunidades orgânicas. Um servidor sazonal é possibilidade futura.
- Personagens conhecem fatos por observação, documentos, relatos e instituições. Disfarces e falsificações fazem sentido porque uma denúncia precisa chegar à autoridade certa. A informação pública sobre um personagem é limitada. Guildas e instituições dão acesso contextual a detalhes.
- Retorno após ausência apresenta cartas, cronologia, mudanças de construção, propriedades e pessoas conhecidas. Uma carta de um antigo aprendiz deve refletir ocorrências reais. A oficina pode prosperar, falir ou permanecer autônoma sem o proprietário.

## 3 · Personagem e construção

| Etapa | Regra |
|---|---|
| Aprendiz | Base 10 e Job 10 habilitam a primeira prova, predominantemente de apresentação |
| Primeira classe | Job reinicia. Promoção a partir de Job 40, teto 50. Antecipar sacrifica pontos ainda não ganhos |
| Segunda classe | Prova prática abre uma especialização. Outras exigem suas respectivas provas. Job reinicia, teto 50 |
| Transcendência pessoal | Uma vez. Reinicia como aprendiz, conserva equipamentos no inventário e repete provas. Segunda classe transcendente chega a Job 70 |
| Profissão | Progressão própria, preservada no renascimento. Transcendência profissional abre fabricação R5+ e qualidades superiores |

Base 99 no escopo atual. Equipamentos ganham peso após o 80. EXP excedente pode sustentar discípulos, família, clã, habilidades e projetos. Especializações concentram habilidades ativas e passivas. A competência progride de em aprendizado a normal. Duas técnicas de arma iniciais, uma adicional na segunda classe e outra na segunda classe transcendente.

Dois kits, um ativo, troca interrompível de cinco segundos. Preservar recargas. Cada kit pode ter uma habilidade transcendida ativa. Admitir conjuntos profissionais e ferramentas próprias. Escolas ensinam discípulos, inclusive NPCs. **Em aberto** quanto da invenção pelos mestres será composição livre e quanto será descoberta de técnicas preparadas.

### Atributos

| Atributo | Responsabilidades |
|---|---|
| STR | Potência física, carga, impacto, estabilidade, uso de equipamento pesado |
| AGI | ASPD, esquiva, recuperação física, saltos, quedas e mudança de direção |
| DEX | Acerto físico, elevação do dano mínimo, velocidade secundária, precisão profissional, armas precisas e desarmamento |
| INT | Magia, cura, complexidade, aprendizado e SP secundário |
| RAC | Conjuração, intervalos e recargas específicas, processos simultâneos, pesquisa e resistência a confusão |
| PER | Precisão e estabilidade mágica, identificação, ocultação, alcance perceptivo e leitura de ataques |
| VIT | HP, defesa natural, recuperação, condições físicas, ambiente, tempo caído e cura recebida |
| VOL | SP, defesa mágica e mental, regeneração, concentração, sustentação e resistência a maldição |
| LUK | Crítico, esquiva perfeita, oportunidades, crafting, refino e qualidade ou quantidade após definir a disponibilidade do saque |

Atributos naturais de 1 a 99. Custo de v para v+1 igual a 2 + piso((v−1)/10). De 1 a 99 custa 628. Orçamentos de referência de 1.273 e 1.500 permitem 99/99/9 e 99/99/57, respectivamente. Referências anteriores de +20% HP/SP naturais e curva de EXP transcendente mais longa ainda exigem calibração.

Marcos liberam capacidades, técnicas e combinações. Domínio permanente usa atributo natural. Capacidades circunstanciais podem usar o total. Não impor teto geral adicional a atributos equipados. Respeitar limites explícitos de cada regra, como dois ataques básicos por segundo por arma.

## 4 · Combate

Alvo persistente, câmera independente e orientação travada apenas quando a ação exige, como escudo erguido e sopro. A fila conserva o alvo original. Interrupção válida cancela o efeito ainda não liberado. Movimento durante canalização depende da técnica. Haste atua em conjuração. Velocidade de ataque, recuperação, intervalo global e recarga individual precisam de definições próprias. Referência de GCD de 1,5 s e mínimo de 0,75 s.

A ação declara se usa contato físico, perseguição, primeiro obstáculo, perfuração, área ou impactos periódicos. Separar alcance, contato e esquiva matemática conforme a técnica. Uma parede pode interceptar um crítico. A marca de prioridade orienta aliados humanos e NPCs para foco, cura, proteção, fuga ou interrupção. Ameaça depende também dos motivos da criatura.

### Resolução aprovada na 09B

1. Verificar se o ataque pode alcançar o alvo, incluindo barreiras, direção e estado da ação.
2. Esquiva perfeita depende principalmente de LUK e evita inclusive críticos. Esquiva comum depende de AGI contra acerto, sofre pressão de múltiplos atacantes e pode chegar a 100% contra oponentes inadequados. Costas e ações comprometidas interferem.
3. Crítico efetivo convencional usa subtração antes de limitar a probabilidade. 120% contra 40% produz 80%. Crítico usa o máximo da arma e ignora esquiva comum e defesa de equipamento. Preserva defesa natural, bloqueio e resistências especiais. Equivalente mágico para MDEF. Há críticos de cura. **Em aberto** a interação entre crítico e aparar.
4. Defesa de equipamento mitiga proporcionalmente e defesa natural absorve valor fixo. Admitir dano zero. Bloqueio considera orientação e quantidade de impactos. Curvas numéricas da rodada anterior seguem experimentais.
5. Processar efeitos permitidos pela ação. Cada mão tem arma, cadência, acerto, cartas e encantamentos próprios. Penalidades iniciais da mão secundária podem ser removidas por competência. STR global afeta ambas. Veneno local pertence à arma. Sinergias explícitas entre mãos são válidas.
6. Duas armas podem chegar a quatro ataques básicos por segundo. Atingir dois por arma é excepcional. Não exigir que crítico torne todo investimento em DEX indispensável. DEX continua útil para velocidade e armas de precisão.

**Referências de teste.** Duelo típico de 20–45 s, com confrontos de minutos ou mortes instantâneas condicionais. Tanque especializado pode atingir dez vezes a sobrevivência física de um mago. Cura sustentada indefinida é legítima. Inimigos podem mudar de alvo, desistir, aprender ou buscar reforços. Arena pode desempatar.

## 5 · Expedições

Contratos breves, dungeons, exploração, captura, invasão, extração, sobrevivência, defesa, escolta, expedições comerciais e raids. A caravana comercial e a cidade inundada são prioridades. Normal protege estruturas aliadas criadas. Heroica traz elites e estratégias avançadas. Mítica entrega o desafio mecânico completo, com fogo amigo aplicável e recompensas muito superiores. Escalada posterior é opcional e quantitativa.

Peso e espaço em grade coexistem. Bolsas especializadas, montarias, carroças, depósitos e acampamentos ampliam possibilidades. Condição neutra equivale a 100%. Fome, sede, sono, frio e medo têm importância contextual. Um baú destruído pode exibir itens inutilizados.

Qualquer um arrasta um caído e cuida dele em segurança. Em combate, atendimento é função de suporte. Morte admite ressurreição e recuperação. Na expedição mítica, o saque elegível pode permanecer em cadáver ou recipiente, sofrer destruição ambiental, ser tomado pelo adversário ou equipado por criatura inteligente e originar uma missão. Vínculos têm tratamento próprio.

Retirada para reabastecer depende da operação. Enquanto alguém volta à cidade, chefes podem se recuperar e reforçar defesas. Entregas, depósitos e retorno podem ser interrompidos. Suspensão privada depende de local autorizado, prazo e risco. O mundo comum continua. Em combate, desconectar mantém o personagem presente até a saída efetiva. Reconexão recupera o estado atual.

### Descoberta e transformação

Uma cidade pode ser descoberta em segredo, habitada, restaurada, explorada ou integrada politicamente. Áreas perigosas permanecem, novas operações surgem, estados mudam. Mapas, livros, músicas e testemunhos disseminam coordenadas. A descoberta pode conferir prioridade temporária, ativação, pesquisa e crédito da equipe. Participação efetiva importa para o saque.

Chefes podem reaparecer, deixar sucessores, reconstruir-se ou retornar por ação específica. A ausência muda o ambiente. Algumas espécies podem ser capturadas e mantidas, fugir ou ser resgatadas. Aceitar ausência definitiva quando a ecologia justificar e a captura for legítima. Outros chefes são explicitamente incapturáveis.

## 6 · Sociedade e trabalho

Grupo convencional de cinco, expedição de dez, raid de vinte e grandes formações de quarenta ou mais. Guerras admitem centenas. EXP igual entre elegíveis próximos, bônus por tamanho, contratos e composições desfavorecidas. Diferença de nível de 0, 5 e 15 corresponde a +50%, +10% e 0%. Acima de 15, −10% por nível até −100%. **Referência** interpolação linear e +20% coletivo por membro adicional. Validar efeito em raids e mentoria.

Distribuição aceita antes da partida. Rodízio, aleatório, balanceado, necessidade e ganância podem coexistir por categoria. Automatizar comuns e lixo. Uma peça comum excelente merece exceção configurável. Contratos definem participação e custo dos NPCs dentro do orçamento da atividade.

NPCs obedecem às mesmas regras fundamentais, têm informação limitada, podem ser melhores que jogadores medianos, enriquecer, pedir demissão, competir, ensinar e fundar governos. Alguns atos lendários exigem intervenção humana. Contratar uma equipe completa é possível nos demais casos. Liderança, salários e estrutura importam.

Mercenários offline autorizados ganham EXP e níveis, acumulam pontos e conhecimentos contextuais. Decisões estruturais pertencem ao dono. Ao voltar, pode assumir na posição atual, solicitar saída segura, utilizar outro personagem ou contar com substituição quando disponível. NPC espelho é uma possibilidade. Personagens da família podem trabalhar juntos em propriedades e profissões. **Em aberto** formar uma expedição inteira de personagens da própria conta.

Aposentadoria voluntária transforma um personagem em NPC. Separar esse ato da ausência prolongada. Definir reversibilidade, sucessão e destino do equipamento antes de habilitar a conversão.

## 7 · Equipamentos, produção e economia

Um ouro equivale a cem pratas e uma prata a cem cobres. Refeição de referência de 10 pratas, espada inicial de 1 ouro e montaria de 50 ouros. Moedas institucionais podem ter câmbio. Recompensas e compra por NPCs dependem de fundos e orçamentos. Transferência entre participantes mantém a moeda em circulação.

Leilões regionais ligados por rotas. A capital consulta redes disponíveis. Leis locais podem proibir itens e alterar impostos. Lance mínimo, compra imediata opcional, duração e taxa. Conhecer, comprar, transportar e receber são etapas distintas. Lojas, crédito, seguradoras e bancos de jogadores são carreiras possíveis. Mercado clandestino aceita contrabando e receptação. Falsificação e investigação precisam coexistir com identificação e certificação.

Encomenda admite negociação de insumos, qualidade e prazo. Ferreiro assume o fornecimento restante. Ouro só muda de titular na conclusão. Subcontratação e transporte são operações próprias. Monopólio real é permitido. Fontes alternativas, contrabando, tecnologia e governos oferecem reações.

### Profissões

Foco, auxiliar a 70% e universal a 50% são a leitura de trabalho. Universais também ocupam espaços superiores. Atributos, nível profissional e materiais dividem os 100% básicos, com ao menos 30% para atributos. **Referência** 40/40/20. Ferramentas e instalações acrescentam bônus. Registrar atributos no início de cada etapa e exigir ferramentas contínuas quando a receita determinar. Kit profissional cabe nos dois conjuntos. Minigame manual pode influenciar o resultado.

Dominar toda a cadeia é possível com tempo, infraestrutura e investimento. Processos podem exigir cooperação simultânea. Receitas secretas são ensináveis, herdáveis, roubáveis, redescobertas e reconstruíveis. NPCs pesquisam. Técnicas podem desaparecer. Reciclagem e restauração integram especializações existentes, com extração de componentes, pesquisa, arqueologia e reaproveitamento de materiais.

### Rank e enriquecimento

| Rank | Eficiência estrutural | Último nível sem quebra |
|---|---:|---:|
| R0 | 50% | Polimento especial |
| R1 | 100% | +2 |
| R2 | 115% | +3 |
| R3 | 130% | +4 |
| R4 | 150% | +5 |
| R5 | 175% | +6 |
| R6 | 200% | +7 |
| R7 | 230% | +8 |
| R8 | 265% | +9 |
| R9 | 300% | +10 |
| R10 | Original mundial único | A definir |

R9 pode ter múltiplas réplicas de um original mundial. Um chefe pode recuperar o original após inatividade conforme regra de custódia. Evitar duplicação no retorno. R0 polível vira comum com 100% sem somar o primeiro bônus. Objeto destruído e irrecuperável tem estado próprio. **Em aberto** o rótulo do primeiro nível após polimento.

| Alvo | Bônus acumulado | Sucesso básico |
|---|---:|---:|
| +1 | 5% | 100% |
| +2 | 10% | 100% |
| +3 | 15% | 100% |
| +4 | 25% | 70% |
| +5 | 35% | 50% |
| +6 | 50% | 35% |
| +7 | 65% | 20% |
| +8 | 85% | 10% |
| +9 | 110% | 5% |
| +10 | 150% | 1% |

Base × (eficiência de rank + bônus de enriquecimento) + opcionais. Qualidade de 1–10 estrelas, referência de 85–120% sobre a base material, melhora consistência e potencial. Excelência dobra linhas nativas elegíveis, inclusive 1–3 linhas adicionais. Propriedades especiais admitem versões próprias. Até quatro soquetes convencionais em peças principais, com variação por fabricação e rank. Remoção profissional com risco. Conjuntos, encantamentos, cartas, gemas e fragmentos são independentes.

Nas primeiras três tentativas garantidas, rolar extras consecutivos de 33% até falhar ou chegar ao +4, inclusive no polimento. Falha convencional até o limite seguro zera o refino. Acima dele destrói a peça e seus componentes desprotegidos. Resíduos materiais não restauram o original.

Sem enriquecimento automático ou sucesso garantido por sequência de falhas. Proteção independente por tentativa contra quebra, perda de níveis e perda de componentes. Profissão, atributos, materiais, minigame e pesquisa influenciam. Seguro com prêmio, franquia, cobertura parcial, certificação, direito de recusa e capital sujeito a insolvência. Meta de custo adicional de 5–15 vezes o valor original em ranks altos, com +10 individualmente alcançável. Testar distribuição de custos, além da média.

## 8 · Feudos, política e conflito

Separar posse física, propriedade jurídica, administração e soberania. Guildas começam pequenas, cerca de 10–15, e crescem com sustentação e instalações. Estatuto permite diferentes governos, inclusive liderança absoluta e instituições de NPCs. Vocações vêm de atividade e investimento. Cidadania, família, clã e filiações profissionais coexistem.

PvP por região, adesão e acontecimentos. Equipamento real por padrão, arenas equalizadas e torneios específicos. Captura de bandeira, escolta e ataque a caravanas, guerras, arenas, PvPvE, batalhas navais, corridas e provas de fabricação. Crime admite testemunhas, reputação, prisão jogável, fuga, exílio, corrupção e recompensas. A informação precisa circular.

Feudos têm guarnição, oficiais, depósitos e planos defensivos. Ausência não congela empresas. Cerco depende de abastecimento, rotas e ambiente. Despertar um deus pode ajudar a vencer, mas a vitória decorre dos objetivos estratégicos. Destruição deliberada exige autoridade e capacidade real, admite contestação, evacuação e preparação. Populações podem migrar. A cidade destruída pode virar expedição.

Bens no mundo sofrem consequências locais. Inventário pessoal protegido fora das exceções explícitas de combate, operação e risco mítico. Confisco territorial admite contestação, nacionalização compensada e abuso com reação política. **Em aberto** a extensão do poder de confisco sobre bens pessoais, pois a última resposta não confirmou essa proteção para atos de governo.

## 9 · Arte e comunicação

Low poly elaborado, materiais pictóricos e proporções próximas das humanas. Arquitetura revela como cada sociedade vive ao redor da anomalia. Referências prioritárias de cena incluem festival dos retornados, mercado carregado por gigantes, porto no precipício, guerra sob as estrelas e cidade no cadáver de um deus.

Terceira pessoa livre com aproximação, primeira pessoa opcional e modo fotográfico. Golpes responsivos, impactos materiais e pequenas pausas excepcionais. Película acompanha a superfície do equipamento. +0–2 preserva o material, +3–4 lustra, +5–6 introduz cintilação, +7–8 acrescenta contorno e rastro, +9–10 ganha ondas e aura. Encantamento comunica elemento. Em raid, priorizar projéteis, perigos e fogo amigo mesmo com filtros.

Luz pode revelar, proteger, atrair ou tornar uma criatura vulnerável. Escuridão, clima e transformação do terreno têm efeitos locais. **Proposta** brilho cosmético e luz funcional possuem propriedades separadas. Interface modular, atalhos, livros, mapas e menus diegéticos. Fórmulas publicáveis fora do jogo, informação contextual dentro dele. Música por civilização, silêncio e resposta dinâmica. Tom sério com humor situacional, diálogos contextuais e uso ocasional de sonhos e cinemáticas.
