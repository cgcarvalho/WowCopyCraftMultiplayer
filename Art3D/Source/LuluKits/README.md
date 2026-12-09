# Lulu — Precisão e Matilha

Implementação da proposta reorganizada aprovada. Abra **Luluzinha → Talentos**
na seleção ou entre rodadas. Cada árvore tem quatro skills e seis talentos,
com uma escolha em cada um dos três níveis.

Ambas começam com 100 Foco, máximo de 100 e regeneração de 8 por segundo.
IDs de especialização e habilidades permanecem compatíveis com a seleção
existente; os textos e regras agora correspondem à proposta aprovada.

## Precisão

100 HP, básico de 8 a cada 1,15 s, alcance 7 m. Básicos efetivos disparados e
acertados parada geram 1 Mira, até 3. Cargas duram 8 s desde o último ganho;
andar as remove. Tiros diretos e básicos têm 20% de crítico, com dano dobrado.

- **1 — Tiro Preciso:** 24 +8 por Mira consumida; conjuração 1 s, recarga 4 s,
  20 Foco, alcance 7,5 m. Cargas, custo e recarga entram ao concluir o cast.
- **2 — Flecha Perfurante:** 18 por alvo, até três inimigos alinhados, sem
  repetir alvos e respeitando a linha de visão. Instantânea, recarga 8 s,
  20 Foco e alcance 7,5 m. Não gera nem consome Mira.
- **3 — Recuar:** até 2 m para trás, sem atravessar obstáculos. Gratuita,
  recarga 12 s. Remove Mira no kit base.
- **R — Disparo Fatal:** 60 de dano, conjuração 1,2 s, recarga 35 s, 40 Foco,
  alcance 8 m. Não consome Mira no kit base. Andar interrompe conjurações
  sem pagar o custo ou iniciar a recarga.

Talentos:

1. **Disparo preparado:** com 3 Mira, Tiro Preciso instantâneo; ou **Mira letal:**
   com 3 Mira, crítico garantido de 96, mantendo o cast de 1 s.
2. **Recuo calculado:** preserva Mira, concede 1 carga e renova seus 8 s; ou
   **Recarga tática:** devolve 25 Foco e reduz a recarga para 10 s, removendo Mira.
3. **Olho de águia:** Disparo Fatal consome Mira para +10 por carga, até 90 antes
   de críticos; ou **Chuva de Aço:** troca R por uma área de 2,2 m com seis
   pulsos de 10, um por segundo, cast de 1 s, recarga 35 s e 40 Foco.

Chuva não crita nem gera/consome Mira. O crítico garantido de Mira letal pertence
somente ao Tiro Preciso, sem passar ao Disparo Fatal. O instantâneo de Disparo
preparado destaca o botão sem ignorar sua recarga. A duração original da barra
de conjuração continua correta se uma flecha em voo gerar Mira durante o cast.

## Matilha

110 HP, básico de Lulu de 5 a cada 1,15 s, alcance 7 m. O lobo permanente não tem
barra de vida. Sua mordida básica causa 4 a cada 1,1 s. Acertos básicos do lobo
no alvo selecionado geram 1 Vínculo, até 5, no máximo um por segundo. Cargas
expiram após 8 s sem geração. Básicos de Lulu e comandos não geram Vínculo.

- **1 — Marca da Caça:** 8 de dano, marca de 8 s e +20% de dano do próprio lobo
  nessa presa. Uma marca normal por Lulu; recarga 5 s, 10 Foco, alcance 7 m.
- **2 — Mordida Coordenada:** o lobo alcança a presa e causa 16 +5 por Vínculo,
  consumindo as cargas ao morder. Recarga 6 s, 20 Foco, alcance inicial de 7 m.
- **3 — Reunir:** pausa os ataques do lobo por 3 s e o traz de volta. Consome
  Vínculo para 8 +4 por carga de escudo pessoal por 4 s, substituindo o restante
  da aplicação anterior. Gratuita; recarga 12 s.
- **R — Caçada Conjunta:** 8 s com ataques 30% mais rápidos de Lulu e lobo e
  +25% de dano do lobo; recarga 35 s e 35 Foco. Intervalos divididos por 1,3.

Talentos:

1. **Predador marcado:** mordida básica a cada 0,85 s contra a presa marcada,
   antes da aceleração do R; ou **Companheiro guardião:** 10% de redução para
   Lulu quando o lobo está a até 2 m.
2. **Ataque sincronizado:** Mordida Coordenada com 5 Vínculos causa +25% de dano;
   ou **Vínculo restaurador:** Reunir cura 5 por carga consumida, até 25.
3. **Liderança de alfa:** Caçada concede 3 Vínculos, até 5, renova a duração e
   conclui uma vez a recarga da Mordida, sem remover seu custo; ou **Bote da
   Matilha:** substitui R por três botes de 22 em alvos distintos a até 2,5 m da
   presa principal, marcando todos por 8 s. Recarga 35 s e 35 Foco.

Bote é a exceção que permite três marcas; uma nova Marca normal substitui as
anteriores. Bote não gasta Vínculo nem concede os bônus da Caçada. Bônus da
Marca e da Caçada multiplicam somente o dano do lobo, com arredondamento final.

O servidor move o lobo a 4,5 m/s, contornando os pilares. O ataque exige chegar
a até 1,25 m com visão a partir do lobo. Comandos aguardam a chegada, não se
empilham e expiram após 8 s se não forem concluídos. Reunir cancela um comando
pendente; reservas ainda não gastas podem ser usadas na defesa. Cancelamento
não devolve o Foco já pago pelo comando. Além de 10 m de Lulu, o lobo retorna.

## Integração e validação

`LuluKit3D.gd` concentra a simulação no servidor. `TalentTree3D.gd` alimenta
as skills, os tooltips e a prévia, que atualiza ao escolher qualquer talento.
Snapshots incluem Mira, Vínculo, durações, intervalo da geração, marcas, posição
do lobo, comandos pendentes e seus eventos de ataque. Morte ou troca de
build limpa o estado; reconexão não herda reservas do personagem anterior.

Animações e ícones existentes foram integrados aos dois kits. A mordida visual
acontece no lobo quando o ataque real é executado. Marca, escudo e Caçada têm
efeitos próprios; três marcas discretas no arco indicam Mira. Não foram gerados
novos modelos, imagens de referência ou executáveis.

`tests/lulu_kits_3d.tscn` cobre as dezesseis combinações e os casos de combate,
expiração, críticos, comandos e obstáculos. O teste ENet usa dois processos
reais, incluindo mudança de árvore no lobby e reconexão. O teste de prévia
Vulkan verifica os tamanhos 1280×720, 800×600 e 960×540. Resultados finais e
capturas ficam nesta pasta, ignorada pelo importador/exportador do Godot.

O teste legado `roster_3d_network` também passou a validar a baliza viva do Téo,
sua posição e o custo pago, sem exigir que o carregamento do cliente termine em
menos de 2 s. O diagnóstico mostrava sincronização correta com 7,12 s restantes
dos 10 s originais; a condição antiga `> 8` classificava esse estado como falha.
