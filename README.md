# World of Copycraft Multiplayer

Jogo cooperativo **3D** em Godot **4.7.1**, GDScript e Forward+.
Oito heróis, dezessete especializações, seis arenas e salas de até quatro jogadores por código online ou IP.

![Tela inicial 3D com Samira Jarn](Art3D/Source/FrontierHeroes/Validation/samira-1280x720.png)

## Abrir e jogar

1. Importe `project.godot` no Godot 4.7.1 e aguarde os recursos.
2. Execute o projeto com **F5**. A tela inicial abre diretamente em 3D.
3. Escolha **Arena**, **Expedição** ou **Treino**.
4. Troque o personagem pelas setas do carrossel ou pelos oito ícones à direita.
5. Ajuste **Visual**, **Talentos** e a arena; depois escolha **Jogar solo** ou **Criar sala online**.
6. No acampamento, prepare-se, confirme **Estou pronto** e use **Partir** quando todos estiverem prontos.

O personagem e o cenário aparecem ao vivo ao lado do painel. As quatro skills
mostram ícones e descrições em tooltip; clicar abre a árvore de talentos.
**Builds salvas** guarda até três configurações nomeadas por personagem.
A seleção se adapta de 800×600 a 1920×1080 sem barra de rolagem.
**Opções** reúne qualidade gráfica e tremor de câmera; **Sair** fecha o jogo.
Tab e Shift+Tab navegam pelos controles, Enter confirma e Esc fecha janelas.

O iniciador Windows está preparado para atualizar o jogo automaticamente ao abrir,
com verificação dos pacotes e recuperação da versão anterior. Quem possui o EXE
antigo precisa receber uma primeira distribuição com o iniciador.
Executáveis e Releases são gerados somente quando solicitados; pushes não
distribuem versões. Veja [funcionamento e publicação](docs/windows-updates.md).

## Acampamento 3D

O **Refúgio da Última Chama** reúne o grupo num cenário de floresta, com tendas,
fogueira, mesa de expedição e manequim. Todos podem caminhar, trocar personagem,
skins e talentos e experimentar as skills antes de partir. **E** interage com as
estações; **Percurso** abre o planejamento. A Trilha Arcana usa Ruínas, Forja,
Jardim e Porto; a Travessia Invernal passa por Glacial, Coliseu, Jardim e Porto.
O anfitrião parte quando todos confirmam a preparação.
Veja [estações, treino, percursos e regras do grupo](docs/camp-3d.md).

![Refúgio da Última Chama](Art3D/Source/Camp/Validation/camp-1280x720.png)

## Modos de jogo

| Modo | Proposta |
|---|---|
| Arena | Um encontro na arena escolhida, com o boss e as mecânicas locais. |
| Expedição | Dois percursos com três combates, evento no Jardim e bênçãos entre os trechos. |
| Treino | Alvo imóvel e resistente, sem ataques nem perigos ambientais. Esc oferece restauração e relatório. |

As seis arenas são **Ruínas Arcanas**, **Forja de Cobre**, **Jardim da Lua**,
**Santuário Glacial**, **Coliseu das Lâminas** e **Porto da Tempestade**.
Os bosses são **Jefferson, o Arcanista**, **Ferreiro Colossal** e **Almirante da Tempestade**.
Na expedição, o roteiro determina a arena ao iniciar cada trecho.
Veja [mecânicas, bênçãos, resgate e relatório](docs/gameplay-evolution-3d.md).

## Personagens

| Herói | Especializações |
|---|---|
| Aurora | Aflição / Destruição |
| Sir Gura | Berserker / Guardião |
| Charger | Bastião Solar / Vingança / Arauto da Luz |
| Luluzinha | Precisão / Matilha |
| Téo | Artilharia / Mecânico |
| Gandalfalo | Gelo / Trovão |
| Samira Jarn | Saqueadora / Jarl |
| Rafaelton John | Virtuose / Maestro |

Cada especialização muda o kit de **1 / 2 / 3 / R**. São três níveis de talentos,
com duas opções por nível e descrições em tooltip. **Aplicar** confirma as escolhas.
Trocas ficam disponíveis na seleção, no lobby e entre rodadas; o servidor bloqueia
alterações durante o combate. As skins são cosméticas e a escolha é salva localmente.
Veja [skins e funcionamento dos kits](docs/characters-3d.md).

Samira Jarn e Rafaelton John têm modelos 3D, animações, quatro kits e talentos
implementados. Veja [gameplay, arte e ícone do jogo](docs/frontier-heroes-3d.md).

## Salas online

O anfitrião usa **Criar sala online** e compartilha o código mostrado no
acampamento. Os amigos usam **Entrar com código**. O computador do anfitrião
mantém a simulação; o relay WebSocket no Render encaminha as mensagens.
O relay está configurado para a instância Free do projeto no Render. O primeiro
acesso após o repouso pode levar cerca de um minuto.
Veja [implantação, arquitetura, reconexão e limites](docs/online-relay.md).

## Conectar por IP

- O anfitrião escolhe o modo e **Criar por IP**. A porta do jogo é **UDP 8083**.
- Os demais usam **Entrar por IP**, preenchem o endereço do anfitrião e confirmam.
- Na mesma máquina, use `127.0.0.1`. Na mesma rede, use o IP local do anfitrião.
- Pela internet, o anfitrião precisa liberar o jogo no firewall e encaminhar UDP 8083
  no caminho dos roteadores até seu computador. Conexões sob CGNAT precisam de uma
  solução de conectividade apropriada ou a opção **Criar sala online**.
- No acampamento, todos confirmam **Estou pronto** e o anfitrião usa **Partir**. A sala suporta até
  quatro participantes, incluindo ele. Entrada tardia recebe a partida em andamento.

A janela de conexão informa erros, permite cancelar uma tentativa e lembra o
último endereço conectado com sucesso. O anfitrião simula movimento, dano,
cura, recursos, recargas e progresso; clientes enviam intenções.

## Controles durante a partida

| Controle | Ação |
|---|---|
| WASD | Mover |
| Roda do mouse | Aproximar/afastar a câmera |
| Clique esquerdo | Selecionar alvo; confirmar habilidades de chão |
| Tab | Selecionar outro inimigo vivo |
| Botão direito / Ataque | Alternar ataques básicos |
| 1 / 2 / 3 / R | Usar as quatro skills da build |
| F | Interromper uma conjuração elegível, respeitando alcance e recarga |
| Alt | Forçar autocura em habilidades compatíveis |
| E | Interagir com cenário / resgatar aliado próximo |
| M | Marcar uma posição no chão |
| Esc | Cancelar mira ou abrir/fechar opções |

Mover cancela conjurações que exigem ficar parado. A barra de conjuração usa o
tempo real da skill. DoTs próprios e de aliados têm ícones e timers acima do HP.
A fila de skills aceita a próxima intenção nos últimos 0,20 s de uma conjuração;
o servidor valida novamente os requisitos antes de executá-la.

## Arte e efeitos

Os modelos e skins usam rigs e fontes Blender editáveis. Aurora mantém o modelo
aprovado de chapéu lilás, cabelo castanho, escudo com coração e altura de 1,18 m.
Sir Gura é careca. As fontes e o pipeline estão em [Art3D](Art3D/README.md).
O combate usa Effekseer 1.80.5.1, com 42 composições originais e três perfis gráficos.
Veja [como editar os efeitos](docs/effekseer.md) e [a revisão de otimização](docs/optimization.md).

## Estrutura e validação

- `Scenes/3D/Arena3D.tscn`: entrada única do projeto.
- `Scripts/3D`: gameplay, rede, câmera e interface.
- `Scripts/Data`: definições compartilhadas das habilidades.
- `Art3D`: modelos, materiais, ícones e efeitos em uso.
- `Art3D/Source`: fontes e evidências, ignoradas na importação/distribuição.
- `Art`: acervo visual antigo, ignorado pelo Godot e excluído da distribuição.

```powershell
godot --headless --editor --path . --quit
python tools/verify_3d_entry.py
python tools/asset_pipeline/profiles.py --check
python tests/test_asset_pipeline.py
python tests/run_checks.py --godot godot --network --timeout 120
```

Capturas nativas da tela inicial:

```powershell
godot --path . res://tests/home_screen_3d_preview.tscn -- --graphics=high
```

A regressão inclui tela inicial e acampamento, quatro resoluções, os oito heróis,
combate, animação, skins, talentos e ENet, incluindo quatro processos e entrada tardia.
Consulte [a retirada do 2D e a nova interface](docs/home-screen-3d.md).
