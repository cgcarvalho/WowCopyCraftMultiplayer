# Samira Jarn, Rafaelton John e ícone do jogo

Os dois personagens estão no carrossel, no acampamento, nas builds salvas e nas
partidas por IP ou código. Tiagolas continua retirado. O elenco tem oito heróis
e dezessete especializações ativas; Sir Gura continua sendo a escolha inicial.

## Samira Jarn

Guerreira viking de machado e escudo, com cabelo curto ondulado, mechas grisalhas,
capa vermelha e as feições da referência de Dados & Ruínas. Usa **Valor**, de
0 a 100, e começa a rodada sem recurso. As duas linhas usam três níveis de
talentos com duas escolhas por nível.

- **Saqueadora — 145 PV:** Talho do Fiorde, Arremesso de Machado, Brado de Guerra
  e Incursão do Fiorde. Mantém até três Feridas próprias; a vida do inimigo mostra
  as cargas e a duração. Arremesso tem contatos separados de ida e volta. Brado
  acelera básicos; Incursão respeita colisão e executa quatro golpes. O último
  nível pode substituir a execução por um estandarte de velocidade de ataque.
- **Jarl — 195 PV:** Golpe da Sentinela, Muralha do Fiorde, Desafio do Jarl e
  Juramento do Fiorde. A Muralha mostra o cone frontal de 120°: reduz metade do
  dano bloqueável até gastar 80 de proteção. Golpes por trás continuam perigosos.
  Desafio provoca; Juramento concede escudo e uma aura móvel. O último talento
  alternativo troca mobilidade por uma paliçada fixa.

Valor recebido por dano tem limite de dez pontos por segundo. O treino não
permite guardar recurso para a próxima rodada. Feridas, estandartes, defesa e
proteções são controlados pelo anfitrião.

## Rafaelton John

Bardo com óculos, cachos volumosos, barba, casaco vinho, capa verde e alaúde.
Usa **100 Mana**, com regeneração de quatro por segundo. Alternar as duas
primeiras skills em efeitos válidos gera até três **Harmonias**, por dez segundos.
Repetir a mesma skill não gera cargas. Diamantes próximos ao alaúde e o HUD
mostram o recurso.

- **Virtuose — 110 PV:** Nota Ressonante, Acorde Dissonante, Crescendo e Bis.
  Nota e Acorde preparam Crescendo. Dano direto tem 15% de crítico base;
  Cordas Afiadas eleva a Nota a 30%. Bis guarda o último ataque elegível e o
  repete duas vezes, com alvo, alcance e visibilidade revalidados. Preserva a
  força paga no Crescendo original. As cópias não geram Harmonia, novas cópias
  ou recargas gratuitas. O último talento pode trocar Bis por Solo Final,
  canalizado e interrompido por movimento.
- **Maestro — 120 PV:** Canção de Reparo, Acorde de Guarda, Refrão da Vida e
  Bis da Esperança. Cargas exigem cura efetiva ou primeira absorção do próprio
  escudo. Refrão é uma zona fixa de quatro pulsos. Bis cura o grupo e repete
  a última cura direta ou proteção, sem duplicar zonas. Pode trocar o R por
  Palco Vivo, com sustentação e velocidade de movimento.

Escudos de apoio registram dono, habilidade e duração. Renovar o próprio escudo
substitui o restante; a primeira absorção concede no máximo um proc. Auras
equivalentes usam a maior redução. Trocar build, morrer e reiniciar a rodada
limpa as ações pendentes e as proteções do personagem.

Os [valores completos e as 24 opções de talentos](proposals/samira-rafaelton.md)
continuam documentados. As skills e seus tooltips refletem os talentos escolhidos.

## Arte, rig e animações

As referências estilizadas foram geradas a partir das artes existentes e do
elenco atual. Tripo HD 3.5 gerou a geometria e as texturas PBR de 4K após a
autorização de envio. Blender preserva os arquivos originais e produz os rigs,
pesos contínuos, armas rígidas, locomoção com IK e ações próprias. O resultado
final usa 27 ossos, incluindo pescoço, clavículas, torções e palmas.

Os arquivos editáveis e a procedência ficam em `Art3D/Source/Samira` e
`Art3D/Source/Rafaelton`. Os GLBs finais ficam em `Art3D/Samira` e
`Art3D/Rafaelton`. Cada modelo usa aproximadamente 70 mil triângulos; a versão
de origem em alta densidade fica preservada para ajustes.

Para reconstruir, execute no Blender 5.3 o script
`tools/blender/build_frontier_heroes.py`, informando `--hero`, `--source` e
`--output`. Em seguida, passe o GLB ao `tools/rigging/upgrade_character_rigs.py`.
`tools/build_frontier_definitions.py` atualiza os dados dos kits a partir do
design aprovado. Não é necessário usar o Tripo novamente para alterar o rig.

## Ícone

O projeto usa `Art3D/UI/Brand/world-of-copycraft.png`: escudo azul e dourado,
runa W, espada e cajado com cristal roxo. O fundo é transparente. O arquivo
ICO contém versões de 16, 24, 32, 48, 64, 128 e 256 pixels; o preset Windows
usa esse arquivo no jogo e no console de diagnóstico. Nenhum executável novo
é necessário para editar ou testar o projeto no Godot.

Para partidas online, os participantes precisam desta versão do jogo.
