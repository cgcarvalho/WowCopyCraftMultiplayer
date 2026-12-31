# Entrada exclusiva em 3D e tela inicial

O fluxo de entrada agora continua no [acampamento 3D](camp-3d.md), antes da partida.
As evidências desta página registram a revisão original da tela inicial (`ac64caf`).

O projeto abre diretamente em `Scenes/3D/Arena3D.tscn`. A tela inicial usa o
personagem e a arena reais ao fundo, com um painel azul escuro, destaques dourados
e ações separadas para jogar sozinho, criar sala e entrar por IP.

## Seleção e conexão

- Os cartões **Arena**, **Expedição** e **Treino** selecionam o modo antes de iniciar.
- O carrossel e os seis atalhos de classe selecionam o mesmo personagem.
- A linha **Visual** aparece quando o herói tem skins alternativas.
- Os quatro ícones exibem as skills da build atual, com descrição em tooltip.
- **Talentos** abre a árvore real; **Builds salvas** abre a biblioteca local.
- O guia **Como jogar**, nas janelas mais altas, explica a mecânica da especialização.
- A escolha da arena atualiza o cenário ao fundo. A expedição aplica seu roteiro ao iniciar.
- **Entrar por IP** abre uma janela com foco no endereço. Enter conecta e Esc volta.
  Durante uma tentativa, a confirmação fica bloqueada e Voltar cancela a conexão.
  Erros aparecem na própria janela. Só uma conexão bem-sucedida salva o endereço
  em `user://front_door_3d.cfg`.
- **Opções** oferece gráficos e tremor. A saída da sala aparece durante a partida;
  o botão **Sair** da tela inicial encerra o jogo.

Os controles usam foco visível. As janelas impedem navegação pelo painel atrás
delas e restauram o foco ao fechar. Salvar uma build reconstrói seus controles
e restabelece a navegação por teclado.

O layout foi conferido em **800×600**, **960×540**, **1280×720** e **1920×1080**.
A interface compacta reduz espaços e omite o guia de gameplay; personagens,
skins, talentos, arenas e ações de entrada continuam disponíveis sem rolagem.
O enquadramento da seleção foi aproximado; a câmera elevada do combate mantém
seu comportamento anterior.

## Retirada do jogo 2D

Foram retirados **346 arquivos versionados**: a antiga `Main.tscn`, seus temporários,
cenas e scripts exclusivos de 2D e seus testes. Os quatro autoloads antigos foram
removidos do projeto, assim como a função e o botão de retorno ao 2D.
O registro completo está em
[`retired-2d.json`](../Art3D/Source/HomeScreen/Validation/retired-2d.json).
O código anterior permanece no histórico Git, no commit `cc70022`.

As definições em `Scripts/Data` e os recursos em `Art3D` continuam ativos.
O acervo `Art` foi preservado como referência: `.gdignore` o retira da varredura
do Godot e todos os presets o excluem da distribuição. Não há uma versão 2D
executável nesse acervo.

O verificador `tools/verify_3d_entry.py` protege a entrada 3D e rejeita referências
de código ativo às cenas e scripts retirados. Ele também confere os antigos
autoloads, o acervo ignorado e sua exclusão dos presets de exportação. O CI
executa essa verificação antes da importação e da regressão.

## Evidências

Os relatórios e onze capturas nativas estão em
[`Art3D/Source/HomeScreen/Validation`](../Art3D/Source/HomeScreen/Validation).

- Regressão completa: **4.102 verificações**, **43 suítes**, incluindo **15 de rede**.
- Checagem final do menu: **100 verificações**, incluindo cliques encaminhados
  pelo sistema de GUI do Godot, foco, cancelamento, salvamento de build e início solo.
- Nova execução de `adventure_3d` e `entry_3d`: **88 verificações**.
- Ferramentas de assets: cinco testes Python; 24 modelos semanticamente válidos.
- Importação no Godot 4.7.1 sem erros; capturas em Forward+ numa RTX 3070.

A regressão de rede usa processos locais e inclui entrada tardia e quatro jogadores.
Ela não comprova acesso por roteadores externos. As capturas de layout e renderização
não representam uma medição de desempenho em outros computadores. Nenhum executável
foi gerado para esta alteração.

```powershell
python tools/verify_3d_entry.py
python tests/run_checks.py --suite home_screen_3d --suite entry_3d
python tests/run_checks.py --network --timeout 120
godot --path . res://tests/home_screen_3d_preview.tscn -- --graphics=high
```
