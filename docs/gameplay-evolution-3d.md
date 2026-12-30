# Evolução integrada do protótipo 3D

Na tela inicial, os cartões **Arena**, **Expedição** e **Treino** selecionam
os três modos. Todos usam os personagens, skins e talentos existentes.
**Criar sala** abre uma sala para até quatro jogadores em UDP 8083; os aliados
usam **Entrar por IP** para abrir a janela de conexão. O projeto inicia direto
em 3D, com carrossel, skins e builds no mesmo painel, sem rolagem.

## Preparação no acampamento

Jogar solo e Criar sala levam ao **Refúgio da Última Chama**. O grupo caminha,
troca personagem, skin e build e testa skills num manequim seguro. Todos confirmam
**Estou pronto**; o anfitrião usa **Partir**. A mesa oferece a Trilha Arcana original
ou a Travessia Invernal (Glacial → Coliseu → Jardim → Porto).
Veja [o acampamento e suas regras](camp-3d.md).

## Combate e interface

Uma habilidade pressionada nos últimos 0,20 s de uma conjuração fica preparada
para executar depois dela. A fila guarda apenas a intenção mais recente por
jogador. O servidor verifica novamente alvo, alcance, recurso e recarga ao executar.
Preparar não cobra recurso nem inicia recarga. Morte, troca de rodada e cancelamento
da conjuração por movimento descartam a intenção. As transições visuais entre
golpes usam uma mistura de 0,08 s, preservando os contatos e a simulação.

A barra de conjuração fica acima das skills. O indicador da especialização mostra
cargas e destaca procs como **Assombrar instantâneo** e **Luz instantânea**.
Os aliados aparecem à esquerda; clicar em um deles seleciona o alvo para cura ou
proteção. A vida do boss aparece uma vez no cabeçalho; ferramentas que ocultam
o HUD ainda podem mostrar sua barra no mundo.

**Esc** abre as opções de gráficos, tremor, saída e relatório. O combate online
continua durante esse menu; o personagem local deixa de se mover e autoatacar.
As telas de seleção se adaptam a 1280×720, 960×540 e 800×600 sem rolagem.

## Bosses

| Boss | Local | Ataques e resposta |
|---|---|---|
| Jefferson, o Arcanista | Ruínas, Jardim, Glacial e Coliseu no encontro avulso | Ruptura, Lança e Cataclismo. Abaixo de 66% de vida, usa Fenda do Vazio; abaixo de 33%, também usa Constelação Arcana com marcas nas posições do grupo. Interrompa Cataclismo com F. |
| Ferreiro Colossal | Forja de Cobre | Martelo Sísmico marca um círculo de 2 m. Jato da Fornalha marca uma faixa de 10×1,2 m. Superaquecimento afeta 4 m ao redor dele e pode ser interrompido. Válvulas suspendem o vapor por 8 s, expõem o núcleo (+35% de dano recebido) e enfraquecem Superaquecimento. |
| Almirante da Tempestade | Porto da Tempestade | Bateria Espectral marca uma faixa. Maré Crescente atinge o anel entre 2 e 7 m: entre no círculo central. Marcas da Tempestade deixam áreas de 1,3 m nas posições avisadas do grupo. Os para-raios da arena continuam funcionando. |

As fases finais dos dois novos bosses introduzem construtos de apoio. Seus modelos
e animações têm fontes Blender próprias em `Art3D/Source/AdventureBosses`.
Os avisos de área usam a mesma geometria das verificações de dano e continuam
visíveis nos três perfis gráficos.

No encontro avulso, os bosses têm 600/1.000/1.400/1.800 PV com 1/2/3/4 jogadores.
A expedição aplica o multiplicador do trecho. Entrar durante a luta não reinicia
nem preenche a vida do boss.

## Grupo, resgate e marcações

- **M** marca a posição do cursor no chão por 4 s. Cada jogador mantém uma marca,
  com intervalo mínimo de 1 s entre pedidos.
- **E**, perto de um aliado caído, inicia um resgate de 3 s. Mover-se ou perder
  vida interrompe. O aliado retorna com 35% da vida, sem reiniciar as recargas.
  Cada personagem pode ser resgatado uma vez por rodada.
- Vida, dano, resgate, marcações e recompensas são decididos pelo anfitrião.
  Os clientes recebem a composição do grupo e o estado atual da partida.
- O 3D usa comunicação entre cada cliente e o anfitrião. O relay entre clientes
  é desativado nessa sala e a preferência anterior é restaurada ao sair da cena.

## Expedição cooperativa

A Trilha Arcana tem quatro trechos:

1. **Ruínas:** enfrente Jefferson e desative seus condutores.
2. **Forja:** derrote o Ferreiro, aproveitando as válvulas.
3. **Jardim:** purifique as duas Flores da Lua com E, evitando espinhos e maldições.
4. **Porto:** enfrente o Almirante da Tempestade.

A Travessia Invernal troca os dois primeiros trechos por Santuário Glacial e
Coliseu das Lâminas; mantém o evento no Jardim e a conclusão no Porto.

Entre os trechos, cada participante escolhe uma bênção. O anfitrião continua
quando todos os participantes presentes escolherem. Cada bênção só pode ser
escolhida uma vez por jogador; elas permanecem durante a expedição.

| Bênção | Efeito |
|---|---|
| Eco arcano | A cada cinco acertos, causa um eco de 12 de dano em outro inimigo próximo do alvo; se não houver outro, acerta o próprio alvo. |
| Bastião explosivo | Absorver dano com escudo causa 10 de dano aos inimigos a até 2,5 m, com recarga de 3 s. |
| Maldição contagiosa | Ao derrotar um inimigo, seus DoTs restantes passam para outro inimigo a até 5 m, preservando a duração restante. |

Derrota permite repetir o trecho e mantém as bênçãos. Concluir o Porto encerra
a expedição. Sair da sala ou iniciar uma nova expedição limpa a progressão da
sessão. Builds salvas e preferências de skins continuam disponíveis.

## Treino, builds e relatório

O campo de treinamento oferece um alvo imóvel com 1.000.000 PV, sem ataques,
perigos ambientais ou ondas, em qualquer uma das seis arenas.
Em **Esc**, restaure vida, recurso e recargas; ative a simulação de dano recebido
para praticar cura e defesa. **Encerrar treino** abre o relatório.

**Builds salvas**, na seleção ou nas opções fora do combate, guarda até três
builds nomeadas por personagem. Escolha a especialização e os talentos antes de
salvar. Carregar aplica a build pelas mesmas regras de validação da seleção.
O arquivo local é `user://build_library_3d.json`, versionado, com cópia `.bak`.
Um arquivo de versão mais recente não é sobrescrito por esta versão.

O relatório registra dano efetivo, DPS, cura efetiva, HPS, sobrecura, proteção
absorvida no personagem, dano recebido, mortes, interrupções, mecânicas e dano por
habilidade. Mostra também tempo no limite do recurso e tempo com pelo menos um
DoT próprio ativo, relativo ao tempo em que o personagem esteve vivo. Não mede
quanto tempo cada DoT individual deveria ter permanecido no alvo. Os números são
registrados pelo anfitrião; os clientes não enviam estatísticas de resultado.

## Acabamento visual e fontes

As seis arenas têm silhuetas e detalhes ao fundo, fora da área jogável: ilhas
arcanas, árvores, montanhas de gelo, fornalhas, arquibancadas e embarcações. Alguns
elementos têm movimento discreto. A paisagem não adiciona colisores nem altera
as rotas de navegação. O perfil Baixo reduz a quantidade de elementos.

Os materiais dos personagens recebem acabamento consistente, reflexos contidos
e sombra suave de contato. As malhas e texturas das identidades aprovadas são
preservadas. O processamento visual usa materiais compartilhados e não modifica
os atributos de combate.

## Verificação

```powershell
python tests/run_checks.py --suite adventure_3d
python tests/run_checks.py --network-only --suite adventure_3d_network
godot --path . --resolution 1280x720 res://tests/adventure_3d_preview.tscn -- --graphics=high
```

O teste de rede usa quatro processos e inclui entrada tardia, skills diferentes,
marcações, relatório, recompensa, avanço de arena, resgate e transição de fase.
As capturas nativas e relatórios ficam em `Art3D/Source/AdventureBosses/Validation`.
O teste nativo inspeciona layout e renderização; não representa um teste de balanceamento
com quatro pessoas nem comprova desempenho em computadores menos potentes.
