# Samira Jarn e Rafaelton John — proposta para World of Copycraft

**Status:** design aprovado e implementado no jogo 3D. Os números abaixo são valores iniciais para balanceamento. Veja [modelos, animações e funcionamento](../frontier-heroes-3d.md).

Tiagolas sai do elenco jogável. Sir Gura é a escolha inicial; oito personagens ativos têm seus próprios kits. Samira e Rafaelton preservam suas identidades de Dados & Ruínas e Ilhas de Sucata, com armas, volumes e efeitos adaptados ao 3D do jogo.

## Referências recuperadas

- **Samira Jarn:** Guerreira Viking, Brado de Guerra e arremesso de machado nos projetos anteriores.
- **Rafaelton John:** Bardo, poder Bis, óculos, cachos, barba e alaúde nos projetos anteriores.

As imagens abaixo são as referências de Dados & Ruínas. As novas artes estilizadas, os modelos 3D e os arquivos Blender ficam em `Art3D/Source/Samira` e `Art3D/Source/Rafaelton`.

## Samira Jarn

![Samira Jarn — referência existente](../../Previews/SamiraRafaelton/samira-referencia.png)

**Identidade:** Guerreira viking · machado e escudo.

**Direção de arte:** Rosto adulto reconhecível, cabelo curto ondulado com mechas grisalhas, brincos discretos, capa vermelha, couro e bronze. Na adaptação 3D, usar as proporções estilizadas, materiais e iluminação dos personagens atuais. Machado largo, escudo redondo e runas de leitura clara na câmera inclinada.

**Recursos:** Valor: 0–100. Golpes geradores concedem o valor descrito; receber dano efetivo gera até 10 Valor/s. Após 5 s fora do combate, perde 10 Valor/s. Escudos, dano próprio e treino fora do encontro não permitem acumular recurso para a próxima luta.

### Saqueadora — Dano físico e sangramentos

**Vida inicial proposta:** 145 PV.

**Mecânica:** Feridas do Fiorde: cortes próprios acumulam até 3 cargas, de 2 de dano/s por carga durante 6 s. Reaplicar renova as próprias cargas; a interface mostra o total e o timer. Não altera os sangramentos de outro jogador.

**Como jogar:** Abra com Arremesso, aproxime-se, aplique três Feridas e ative Brado para pressionar com básicos. Preserve Valor para a Incursão quando as Feridas estiverem completas. Mobilidade ofensiva, manutenção de efeitos e janelas de execução; menos resistência que a especialização Jarl.

| Tecla | Skill | Recarga | Custo | Conjuração | Alcance |
|---|---|---|---|---|---|
| 1 | Talho do Fiorde | 5 s | 0 Valor; gera 12 | 0,25 s | 1,8 m |
| 2 | Arremesso de Machado | 10 s | 0 Valor; gera 8 | Instantâneo | 6 m |
| 3 | Brado de Guerra | 16 s | 25 Valor | Instantâneo | Pessoal |
| R | Incursão do Fiorde | 40 s | 60 Valor | 0,4 s | Salto de até 5 m; área de 2 m |

- **1 — Talho do Fiorde:** 16 de dano físico e uma carga de Feridas do Fiorde. O ataque básico usa o machado; cada terceiro básico acertado também aplica uma carga. **Animação:** Arco curto de aço e runa vermelha no impacto; sem sangue realista.
- **2 — Arremesso de Machado:** 16 de dano na ida e 10 na volta. A ida aplica uma Ferida e lentidão de 25% por 2 s em inimigos comuns. Só dois contatos por alvo; o retorno acompanha a posição de Samira. **Animação:** Machado em rotação, trilha cobre e retorno claramente visível.
- **3 — Brado de Guerra:** Por 5 s, ganha 30% de velocidade de ataque. Básicos contra um alvo com suas Feridas prolongam o efeito em 0,5 s, até o máximo de 8 s de duração restante. **Animação:** Pulso de runas no chão e brilho âmbar no machado.
- **R — Incursão do Fiorde:** Salta e golpeia quatro vezes por 12 de dano. O alvo principal com três Feridas recebe mais 20 no último golpe; demais alvos recebem metade do dano. Reduz o dano recebido em 20% durante a sequência. Aterrissagem respeita colisões e perigos. **Animação:** Salto curto, machado em destaque e onda de runas no golpe final.

**Talentos — escolher uma opção em cada nível:**

| Nível | Opção A | Opção B |
|---|---|---|
| 1 | **Fio serrilhado** — Feridas causam 25% mais dano. | **Machado retornante** — A volta do Arremesso causa 50% mais dano e também aplica uma Ferida, respeitando o limite de três. |
| 2 | **Sede de incursão** — Ticks próprios têm 15% de chance de reduzir a recarga do Arremesso em 3 s; intervalo interno de 8 s. | **Ímpeto saqueador** — Talho concede mais 6 Valor ao atingir um inimigo com três Feridas; no máximo uma vez a cada 4 s. |
| 3 | **Festim da caçada** — O golpe final da Incursão consome as Feridas e causa 60% do dano periódico restante imediatamente. Cura Samira em 10 PV por alvo, até 20. | **Estandarte dos saqueadores** — Substitui R por um estandarte de 7 s, por 60 Valor e recarga de 40 s. Aliados num raio de 3 m ganham 15% de velocidade de ataque; golpes de Samira na área aplicam Feridas. Troca a execução móvel por pressão em posição. |

### Jarl — Tank de bloqueio direcional

**Vida inicial proposta:** 195 PV.

**Mecânica:** Linha de frente: gera ameaça triplicada. Bloqueio depende da direção do escudo; posicionamento protege o grupo. Bônus de redução do mesmo tipo usam o maior valor, em vez de somar até a invulnerabilidade.

**Como jogar:** Abra com Desafio e mantenha o boss de frente para o escudo e de costas para os aliados. Guarde Muralha para ataques anunciados; use o Juramento para travessias ou dano coletivo. Recompensa leitura do encontro e orientação, em vez de manter um bônus defensivo automático.

| Tecla | Skill | Recarga | Custo | Conjuração | Alcance |
|---|---|---|---|---|---|
| 1 | Golpe da Sentinela | 4 s | 0 Valor; gera 10 | Instantâneo | 1,8 m |
| 2 | Muralha do Fiorde | 10 s | 20 Valor | Bloqueio ativo de até 2 s | Cone frontal de 120° |
| 3 | Desafio do Jarl | 14 s | 0 Valor | Instantâneo | 5 m; aliados num raio de 3 m |
| R | Juramento do Fiorde | 45 s | 60 Valor | 0,5 s | Aura móvel de 3,5 m |

- **1 — Golpe da Sentinela:** 14 de dano e 8 de escudo pessoal por 6 s. Reaplicar substitui o escudo da mesma habilidade, sem acumular indefinidamente. **Animação:** Pancada curta de escudo e runa âmbar sobre a proteção.
- **2 — Muralha do Fiorde:** Reduz em 50% o dano vindo da frente, até absorver 80 de dano. Anda a 70% da velocidade durante o bloqueio. Golpes por trás e mecânicas que ignoram bloqueio preservam o perigo. **Animação:** Arco de escudo frontal, rachaduras de proteção e impacto direcionado.
- **3 — Desafio do Jarl:** Provoca o inimigo por 4 s e concede 10 de escudo por 5 s aos aliados próximos. A provocação respeita imunidades e as regras de ameaça do servidor. **Animação:** Marca sobre o inimigo e pequeno anel cobre nos aliados protegidos.
- **R — Juramento do Fiorde:** Por 6 s, Samira e aliados na aura recebem 24 de escudo e 15% de redução de dano. Sair da aura remove a redução; o escudo concedido dura até o fim. Não acumula com outra cópia do Juramento. **Animação:** Escudo erguido, grande círculo rúnico e elos discretos de proteção.

**Talentos — escolher uma opção em cada nível:**

| Nível | Opção A | Opção B |
|---|---|---|
| 1 | **Escudo entalhado** — O escudo do Golpe da Sentinela aumenta em 50%. | **Machado provocador** — Golpe da Sentinela causa mais 6 de dano e gera 40% mais ameaça. |
| 2 | **Passo da muralha** — Move-se à velocidade normal enquanto mantém Muralha. | **Guarda perfeita** — Bloquear nos primeiros 0,4 s da Muralha prepara um contra-ataque de 18 de dano. Só uma preparação por uso. |
| 3 | **Rainha do fiorde** — No fim do Juramento, cada protegido recupera 25% do dano absorvido por seu escudo, até 15 PV. | **Última paliçada** — Substitui R por uma zona fixa de 3,5 m por 8 s, por 60 Valor e recarga de 45 s. Concede 30 de escudo e 20% de redução enquanto estiver nela. Troca mobilidade por defesa de uma posição. |

## Rafaelton John

![Rafaelton John — referência existente](../../Previews/SamiraRafaelton/rafaelton-referencia.png)

**Identidade:** Bardo · alaúde, ecos e apoio ao grupo.

**Direção de arte:** Preservar os óculos retangulares, cabelo cacheado volumoso, barba e alaúde. Casaco vinho, verde e dourado com volumes simples e leitura clara à distância; na linha de cura, detalhes azul-petróleo. Efeitos de ondas e glifos, sem reproduzir canções existentes.

**Recursos:** Mana: 100, regeneração de 4/s. Harmonia: até 3 cargas por 10 s. Alternar 1 e 2 em acertos válidos concede cargas; repetir a mesma habilidade consecutivamente não concede. Na cura, exige cura efetiva ou a primeira absorção do escudo. Ecos de Bis não geram cargas nem procs.

### Virtuose — Dano sonoro por sequências

**Vida inicial proposta:** 110 PV.

**Mecânica:** Frase musical: alternar 1 e 2 prepara Harmonia para Crescendo. Críticos de dano direto têm multiplicador 2×; chance inicial proposta de 15%. O Eco do Acorde e cópias de Bis não podem desencadear outras cópias.

**Como jogar:** Alterne Nota e Acorde, complete três cargas e solte Crescendo. Use Bis logo após o Crescendo fortalecido para repetir a janela de dano. Repetir só a skill 1 é simples, mas não constrói o recurso; a recompensa vem de planejar a sequência e a posição da área.

| Tecla | Skill | Recarga | Custo | Conjuração | Alcance |
|---|---|---|---|---|---|
| 1 | Nota Ressonante | 2 s | 8 Mana | 0,6 s | 7 m |
| 2 | Acorde Dissonante | 7 s | 14 Mana | Instantâneo | 6 m |
| 3 | Crescendo | 10 s | 20 Mana; consome Harmonia | 0,7 s | 6 m; área de 2,2 m |
| R | Bis | 40 s | 35 Mana | Instantâneo | Do último 1, 2 ou 3 ofensivo |

- **1 — Nota Ressonante:** 16 de dano sonoro. Gera uma Harmonia se a habilidade anterior elegível foi diferente e o projétil acertou um inimigo válido. **Animação:** Projétil em anéis dourados com impacto de cordas luminosas.
- **2 — Acorde Dissonante:** 12 de dano agora e um Eco de 8 após 2 s. Até o Eco, o alvo recebe 8% mais dano do próprio Rafaelton. Gera Harmonia pela alternância; marcas próprias apenas renovam a duração. **Animação:** Dois anéis vinho no alvo; o segundo se fecha antes do Eco.
- **3 — Crescendo:** 12 de dano +10 por Harmonia consumida, até 42. A cópia de Bis usa o valor pago no lançamento original. Não empurra bosses nem substitui automaticamente as regras da interrupção F. **Animação:** Onda sonora crescente, de um a três arcos conforme as cargas.
- **R — Bis:** Repete duas vezes a última skill ofensiva elegível, com 75% do dano por cópia e intervalos de 0,35 s. Não repete ultimates, não gera Harmonia e não paga ou reinicia a recarga da skill copiada. Revalida alvo, vida, alcance e linha de visão em cada cópia. **Animação:** Dois reflexos de ondas após o gesto do alaúde; contador de cópias.

**Talentos — escolher uma opção em cada nível:**

| Nível | Opção A | Opção B |
|---|---|---|
| 1 | **Cordas afiadas** — Nota Ressonante ganha mais 15 pontos percentuais de chance de crítico. | **Eco profundo** — O Eco atrasado de Acorde causa 50% mais dano. |
| 2 | **Improviso ágil** — Crescendo fica instantâneo quando consome três Harmonias. | **Contratempo** — Crescendo num alvo marcado por seu Acorde reduz a recarga do Acorde em 3 s, uma vez por lançamento. |
| 3 | **Bis estelar** — As duas cópias de Bis passam de 75% para 100% do dano original. | **Solo final** — Substitui R por um solo canalizado de 2,5 s, por 35 Mana e recarga de 40 s. Seis pulsos de 12 numa área de 3 m; o último recebe mais 8 por Harmonia consumida. Mover interrompe os pulsos restantes. |

### Maestro — Cura em área e proteção

**Vida inicial proposta:** 120 PV.

**Mecânica:** Harmonia do grupo: cura efetiva de 1 ou a primeira absorção de 2 pode gerar uma carga, uma vez por lançamento e respeitando alternância. Sobrecura, escudos reaplicados sem absorver e cópias de Bis não alimentam ciclos de recurso.

**Como jogar:** Prepare escudos antes de ataques anunciados e intercale a cura direta para construir Harmonia. Posicione Refrão onde o grupo vai permanecer; reserve Bis para o pico de dano. A identidade é preparar e sustentar uma área, com menos cura de emergência individual que Charger Arauto.

| Tecla | Skill | Recarga | Custo | Conjuração | Alcance |
|---|---|---|---|---|---|
| 1 | Canção de Reparo | 3 s | 10 Mana | 0,8 s | 7 m; aliado ou próprio |
| 2 | Acorde de Guarda | 8 s | 15 Mana | Instantâneo | 7 m; aliado ou próprio |
| 3 | Refrão da Vida | 12 s | 24 Mana; consome Harmonia | 1 s | 7 m; zona de 3 m |
| R | Bis da Esperança | 45 s | 35 Mana; consome Harmonia | 1 s | Aliados num raio de 3,5 m |

- **1 — Canção de Reparo:** Cura 22 PV. Concede uma Harmonia apenas se houve cura efetiva e a alternância estiver válida. **Animação:** Fio verde-dourado entre alaúde e alvo, seguido de pequeno acorde.
- **2 — Acorde de Guarda:** Concede 18 de escudo por 6 s. A primeira absorção pode conceder uma Harmonia; reaplicar substitui o próprio escudo. Registra a origem para impedir geração duplicada. **Animação:** Anéis azul-petróleo formando um escudo de cordas.
- **3 — Refrão da Vida:** Cria uma área de 4 s com quatro pulsos de cura. Cada pulso cura 6 +1 por Harmonia consumida, até 9 por aliado. A mesma zona não acumula consigo; sair dela interrompe os próximos pulsos para aquele aliado. **Animação:** Círculo verde-azulado com pulsações bem espaçadas e borda clara.
- **R — Bis da Esperança:** Cura 20 +4 por Harmonia, até 32 PV, e repete em cada aliado próximo o último 1 ou 2 com 60% da força. Só copia cura direta ou escudo; não duplica a zona do Refrão, não copia R e não gera novos procs. **Animação:** Dois acordes expansivos, um de cura e outro com a cor da skill copiada.

**Talentos — escolher uma opção em cada nível:**

| Nível | Opção A | Opção B |
|---|---|---|
| 1 | **Cordas suaves** — Canção de Reparo cura 20% mais. | **Acordes longos** — Acorde de Guarda ganha mais 30% de escudo e dura mais 2 s. |
| 2 | **Improviso salvador** — Com três Harmonias, Canção de Reparo pode consumir uma carga para ficar instantânea. | **Compasso andante** — Permite conjurar Refrão em movimento, a 75% da velocidade. A zona continua fixa no chão. |
| 3 | **Bis consagrado** — A cura inicial do Bis aumenta 25% e remove um DoT hostil elegível de cada aliado; marcas de mecânicas não são removidas. | **Palco vivo** — Substitui R por um palco fixo de 3,5 m por 6 s, por 35 Mana e recarga de 45 s. Cura 7 PV/s e concede 15% de movimento a aliados na área. Sem cópia do último acorde: troca explosão de cura por sustentação. |

## Diferenças para o elenco atual

| Linha | Decisão principal | Papel no grupo |
|---|---|---|
| Samira / Saqueadora | Manter ou consumir os próprios sangramentos | Preenche o espaço de dano físico periódico após a retirada de Tiagolas |
| Samira / Jarl | Orientar o escudo e bloquear no momento certo | Tank que depende de posição e leitura de golpes, com menos defesa automática |
| Rafaelton / Virtuose | Alternar skills, gastar Harmonia e escolher o que repetir | Dano por sequência com o poder Bis |
| Rafaelton / Maestro | Preparar escudos e escolher onde o grupo recebe os pulsos | Cura em área e sustentação; Charger continua forte no resgate individual |

## Regras da implementação

- Manter 1 / 2 / 3 / R e três níveis de talentos com ícones e tooltip.
- A simulação e o consumo de recursos continuam no anfitrião. Cópias validam dono, rodada, alvo, alcance e vida.
- Bis não copia outros Bis, ultimates, geração de recursos nem gatilhos recursivos; recargas não são reiniciadas pela cópia.
- Efeitos repetidos do mesmo dono usam limites explícitos. Reduções equivalentes não se somam até imunidade.
- Mudar a build, confirmar preparação e iniciar a rodada limpa notas, Feridas, estandartes e custos de treino.
- Conceito, silhueta, modelos, rigs, animações, ícones e efeitos seguem a direção de arte aprovada. Os dois personagens podem ser selecionados no jogo.

## Retirada de Tiagolas

A lista canônica tem oito heróis, com Sir Gura como padrão. Seleção normal, carrossel, argumento --hero e pedidos de troca online recusam Tiagolas. Um pedido inicial vindo de cliente antigo é convertido para Sir Gura com a própria especialização, para não travar a preparação. Bibliotecas antigas deixam de exibir builds do personagem retirado; as dos demais são preservadas. O modelo de Tiagolas fica fora das próximas exportações. Para usar os novos personagens online, todos precisam desta versão.

A classe interna Tiagolas3D é uma compatibilidade do simulador compartilhado CombatActor3D. Ela continua sustentando atores e testes antigos; seu nome não representa uma opção de personagem na interface. As fontes antigas ficam preservadas no repositório para histórico.
