# Charger: três kits aprovados

Implementação das propostas 1, 2 e 3: **Bastião Solar**, **Vingança** e
**Arauto da Luz**. Abra **Charger → Talentos** no menu ou entre rodadas.
São seis talentos por especialização, com uma escolha em cada um dos três níveis.
Todas começam com 2 de Poder Sagrado, limitado a 5, sem regeneração passiva.

## Bastião Solar (`protection`)

- **1 — Escudo do Vingador:** 12 de dano, recarga 5 s, gera 1 PS. O escudo sai
  da mão esquerda, ricocheteia se escolhido e retorna visualmente ao proprietário.
- **2 — Consagração:** gratuita, recarga 10 s, zona de 2 m por 6 s. Causa 4 por
  segundo; dentro dela, Charger recebe 15% menos dano.
- **3 — Égide Sagrada:** 2 PS, recarga 10 s, 32 de escudo por 5 s e 25% de
  redução nos primeiros 2 s. Substitui a capacidade pessoal anterior.
- **R — Santuário Solar:** 4 PS, recarga 40 s, zona fixa de 3 m por 6 s com
  25% de redução coletiva e provocação inicial de 3 s.

Cada três básicos efetivos geram 1 PS. As reduções deste kit usam o maior valor,
incluindo zonas de outros Chargers, sem multiplicar as reduções entre si.
Consagração existe uma vez por proprietário e acompanha também a posição
posterior à resolução da física quando o talento de movimento está selecionado.

Talentos: **Escudo ressonante / Julgamento concentrado**;
**Consagração em marcha / Abrigo da luz**;
**Santuário do grupo / Veredito do Guardião**.
Veredito substitui R: 48 de dano, 50% do dano efetivo em escudo pessoal
(máximo 32 por 5 s), provocação de 3 s, 4 PS e recarga 35 s.

## Vingança (`vengeance`)

- **1 — Martelo Censurador:** 14 de dano, recarga 4 s, gera 1 PS ao acertar.
- **2 — Acerto de Contas:** 2 PS, recarga 8 s; consome Revanche para causar
  14 + reserva de dano e curar 50% da reserva, se houver dano efetivo.
- **3 — Penitência de Aço:** 1 PS, recarga 10 s, 25 de escudo pessoal por 5 s.
- **R — Julgamento Final:** 3 PS, recarga 40 s; 30 de dano em 2,5 m, provocação
  de 3 s, 20 de Revanche e +50% no dano do próximo Acerto por até 6 s.

Revanche armazena 30% da vida perdida e da absorção pessoal elegível, até 30.
A mesma parcela não é contada duas vezes. Absorção auxiliar de aliados e dano
transferido não geram reserva; frações são mantidas. Cada três básicos geram 1 PS.

Talentos: **Armadura do Mártir / Cobrança imediata**;
**Fôlego de ferro / Vingança incandescente**;
**Última palavra / Dívida Sagrada**.
Dívida substitui R: marca um inimigo por 6 s, concede 15 de escudo pessoal e
armazena 50% do dano elegível, até 45. Ao terminar, detona no alvo e provoca por
3 s. Não concede Revanche imediata nem fortalece Acerto. Custa 3 PS; recarga 40 s.

## Arauto da Luz (`holy`)

- **1 — Luz Restauradora:** cura 16, conjuração 0,8 s, recarga 0,8 s após
  concluir. Só gera 1 PS se restaurar vida perdida.
- **2 — Farol de Esperança:** cura inicial 8 e marca por 15 s, recarga 6 s,
  sem custo. A cura inicial não gera PS nem cópias.
- **3 — Palavra de Glória:** cura direta de 30, instantânea, 3 PS, recarga 5 s.
- **R — Aurora Milagrosa:** cura 32 em 4 m e dissipa um DoT hostil elegível
  por aliado; conjuração 1 s, 4 PS, recarga 45 s.

Farol copia 30% da cura direta efetiva feita em outros alvos e aumenta em 20%
a cura direta no marcado. Farol duplo reduz esses valores para 20% e 15% e
mantém até duas marcas; uma terceira substitui a mais antiga. Cópias e HoTs
não acionam outras cópias, Graça ou PS. Básicos são projéteis sem geração de PS.

Talentos: **Graça acumulada / Prece em marcha**;
**Farol duplo / Bênção persistente**;
**Amanhecer duradouro / Comunhão**.
Graça prepara uma Luz instantânea por 8 s a cada três Luzes efetivas, mantendo
sua recarga. Comunhão substitui R por quatro pulsos de 12 de cura, um por
segundo, sem cópias e sem dissipação. Movimento cancela os pulsos restantes,
sem devolver custo ou reiniciar a recarga.

Marcas de mecânicas, como a Maldição da Lua da arena, permanecem após Aurora
Milagrosa. HoTs renovam a duração sem duplicar o efeito nem adiar seu próximo tick.

## Código e validação

`ChargerKit3D.gd` implementa a simulação no servidor. `TalentTree3D.gd` é a fonte
dos três conjuntos de skills e dos dezoito talentos; a mesma configuração alimenta
os tooltips e a prévia. `Tiagolas3D` fornece o callback de dano efetivamente
recebido e o ajuste posterior ao movimento. A aura clássica do Charger continua
restrita ao kit original, sem acrescentar bônus ocultos às novas especializações.

Snapshots incluem Faróis, HoTs, Revanche, a marca da Dívida, campos, casts e
recargas. O servidor continua validando classe, rodada, habilidade e escolha de
talentos. Trocas no lobby reiniciam a mecânica; uma skin preserva a instância do
kit e seus atributos de combate. As seis skins reutilizam suas animações atuais.

`charger_kits_3d.tscn` cobre as 24 combinações e os casos de dano, cura e recurso.
`charger_kits_3d_network.tscn` verifica host/cliente, Farol duplo, Dívida,
canalização, seleção entre rodadas e reconexão. `charger_kits_3d_preview.tscn`
captura o renderizador Vulkan e verifica três tamanhos de janela e as 36
combinações de skin/especialização/ultimate. O relatório final fica em
`validation.json`; esta pasta não entra nas importações ou exportações do jogo.
