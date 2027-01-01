# Atualizações automáticas no Windows

O iniciador consulta a última **GitHub Release estável** ao abrir, baixa a versão
mais recente, verifica a assinatura da publicação e os arquivos e inicia o jogo.
Uma partida aberta não é interrompida. Sem internet ou com uma publicação inválida,
ele abre a versão instalada. O jogador pode escolher **Jogar versão atual** durante
a consulta/download e deixar a atualização para a próxima abertura.

**Quem já possui o executável antigo precisa receber uma primeira distribuição
com o iniciador.** O executável antigo não contém esse código e não se modifica
sozinho. Esta implementação não gera executáveis e não publica uma versão.
Pushes e testes no GitHub também não exportam nem distribuem builds.

## Estrutura e recuperação

```text
WorldOfCopycraft/
  WorldOfCopycraft.exe             ← iniciador
  WorldOfCopycraft.pck
  launcher.json
  current.json                     ← versão ativa, anterior e tentativa pendente
  versions/
    1.0.0/
      WorldOfCopycraftGame.exe
      WorldOfCopycraftGame.pck
      libeffekseer.x86_64.dll       ← ou subpasta original exportada pelo Godot
      release.json
      installed-manifest.json
      Licencas/
  .update/                         ← cache de download e confirmação de abertura
```

Extraia o ZIP completo numa pasta com permissão de gravação e abra sempre o
`WorldOfCopycraft.exe` da raiz. O atualizador requer Windows 10/11 com o extrator
`System32/tar.exe`. Não requer administrador, tarefas agendadas nem serviços.
Os saves e opções continuam no mesmo `user://` do jogo; o nome do projeto não muda.
O iniciador fica minimizado enquanto o jogo está aberto e encerra junto dele.

O download vai para `.update`; uma nova versão é extraída numa pasta temporária,
conferida e renomeada. A versão ativa só muda depois que `Arena3D` e a interface
inicial terminam de carregar e o jogo grava uma confirmação com token aleatório.
Se o processo novo fechar antes disso, o iniciador abre a versão anterior e
bloqueia novas tentativas automáticas dessa versão até uma publicação seguinte.
Uma interrupção do iniciador é resolvida na próxima abertura pela confirmação
pendente. Se o jogo continuar aberto sem confirmar, o iniciador aguarda: não mata
o processo nem declara a atualização concluída.

São mantidas as versões ativa e anterior. O botão **Restaurar versão anterior**
permite voltar manualmente quando o iniciador está ocioso e há uma versão anterior.
Pastas com arquivos extras, links ou executáveis em uso são preservadas na limpeza.
Erros de disco ou de extração mantêm a instalação anterior; o usuário deve liberar
espaço e tentar novamente. Reserve espaço para o ZIP e uma instalação adicional.

## Assinatura das publicações

O endereço do manifesto é fixo:

<https://github.com/cgcarvalho/WowCopyCraftMultiplayer/releases/latest/download/update-manifest.json>

O manifesto contém um payload JSON em base64 e uma assinatura RSA/SHA-256
verificada com `Crypto` do Godot. A chave pública está em
`tools/windows_launcher/update-public.pem`, embutida no PCK do iniciador.
A chave privada foi criada **fora do repositório**, em
`../release-secrets/windows-update-private.pem`. Guarde uma cópia privada segura:
perder a chave exige distribuir manualmente um novo iniciador com outra chave.
Nunca envie essa chave como asset, anexo, commit ou arquivo do pacote.

O SHA-256 do ZIP e de cada arquivo é assinado. Só são aceitos downloads HTTPS do
GitHub e de seus hosts de assets, do repositório e da tag indicados pelo contrato.
Caminhos externos, arquivos duplicados, links, ADS, nomes reservados do Windows e
ZIPs incompatíveis são rejeitados antes da extração. O extrator é executado
diretamente, sem shell ou scripts PowerShell no computador do jogador.

Essa assinatura autentica o pacote de atualização. A assinatura Authenticode dos
EXEs é um processo separado; nenhum aviso do Windows é desativado pelo atualizador.

## Preparar uma distribuição — somente quando solicitada

1. Execute as regressões e exporte o jogo com Godot **4.7.1**, preset
   **World of CopyCraft**, para uma pasta nova, com o nome
   `WorldOfCopycraftGame.exe` e PCK separado. Inclua as DLLs exportadas pelo
   Effekseer e as licenças Godot/Effekseer/terceiros em `Licencas/`.
2. Abra `tools/windows_launcher/project.godot` como projeto separado e exporte
   o preset **Windows Launcher** para outra pasta nova, como
   `WorldOfCopycraft.exe`, também com PCK separado. O preset inclui a chave pública.
3. Execute o empacotador abaixo, usando uma versão estável `MAJOR.MINOR.PATCH`
   maior que a anterior. O diretório de saída precisa ser novo. O empacotador
   recebe apenas exports existentes: **não exporta executáveis**.

```powershell
python tools/release/package_windows.py `
  --game-dir C:/Builds/1.0.0/game `
  --launcher-dir C:/Builds/1.0.0/launcher `
  --version 1.0.0 `
  --output C:/Builds/1.0.0/distribution `
  --godot C:/Tools/Godot_v4.7.1-stable_win64_console.exe `
  --key ../release-secrets/windows-update-private.pem `
  --notes "Descrição das mudanças desta versão."
```

O comando prepara:

- `WorldOfCopycraft-1.0.0-Windows-x64.zip`: pacote completo para primeira instalação.
- `WorldOfCopycraft-1.0.0-Windows-x64.update.zip`: somente a versão nova do jogo.
- `update-manifest.json`: manifesto assinado, com o nome fixo esperado pelo iniciador.
- `SHA256SUMS.txt`: hashes dos ZIPs para conferência manual.

Os ZIPs suportados ficam abaixo de 2 GiB e não usam ZIP64. O empacotador recusa
arquivos de origem inesperados, links, chaves, nomes inseguros e diretórios de
saída já existentes. A assinatura falha se a chave privada não corresponder à
chave pública do projeto. Não mude arquivos depois de gerar os pacotes.

## Publicar manualmente no GitHub

Teste primeiro o pacote completo numa pasta nova: abrir, fechar, saves e online.
Teste a atualização de uma instalação anterior com a nova versão antes de
distribuí-la aos jogadores. Os testes automatizados usam arquivos inertes;
um teste completo de uma build real continua necessário em cada distribuição.

Crie uma Release **em rascunho** no repositório, tag `v1.0.0`, apontando para o
commit usado na exportação. Anexe os quatro arquivos acima. Confira tudo e só
então publique como **Latest**, sem marcar prerelease. Exemplo com GitHub CLI:

```powershell
gh release create v1.0.0 --repo cgcarvalho/WowCopyCraftMultiplayer `
  --target COMMIT_DA_BUILD --title "World of Copycraft 1.0.0" `
  --notes-file C:/Builds/1.0.0/notas.md --draft `
  C:/Builds/1.0.0/distribution/WorldOfCopycraft-1.0.0-Windows-x64.zip `
  C:/Builds/1.0.0/distribution/WorldOfCopycraft-1.0.0-Windows-x64.update.zip `
  C:/Builds/1.0.0/distribution/update-manifest.json `
  C:/Builds/1.0.0/distribution/SHA256SUMS.txt

# Somente depois da conferência e da autorização de publicação:
gh release edit v1.0.0 --repo cgcarvalho/WowCopyCraftMultiplayer --draft=false --latest
```

Uma publicação `1.0.1` será baixada automaticamente por iniciadores com `1.0.0`
instalado na próxima abertura. A tag/nome do asset são derivados da versão;
o manifesto não fornece comandos nem endereços de download arbitrários.
Nunca substitua silenciosamente os arquivos de uma versão já publicada: publique
uma versão maior para corrigir problemas. Se houver falha conhecida, marque uma
Release anterior como Latest enquanto prepara uma versão de correção maior.
O iniciador não faz downgrade automático de instalações já confirmadas.

O iniciador permanece estável e não substitui seu próprio EXE. Uma mudança futura
do protocolo ou da chave pode exigir novo pacote completo; `min_launcher`
impede instalar uma publicação incompatível, preservando o jogo disponível.

## Testes sem gerar executáveis

```powershell
python tests/run_update_checks.py --godot C:/Tools/Godot_v4.7.1-stable_win64_console.exe
```

A suíte usa ZIPs minúsculos com arquivos inertes, servidor HTTP local temporário,
assinaturas de teste e o `tar.exe` real do Windows. Verifica versões, assinatura
alterada, caminhos inseguros, links, hashes, extração, confirmação, rollback,
ponteiro corrompido, retomada por HTTP Range, servidor que ignora Range, bloqueio
de redirects externos, limites, cancelamento e controles da interface.
Também percorre a atualização completa, o uso offline e o retorno após falha:
HTTP, assinatura e instalação são reais; a abertura do processo usa um simulador.
A CI executa esses testes em Windows, sem exportar ou publicar binários.

Referências: [assets da última GitHub Release](https://docs.github.com/en/repositories/releasing-projects-on-github/linking-to-releases),
[Crypto do Godot](https://docs.godotengine.org/en/stable/classes/class_crypto.html),
[processos do Godot](https://docs.godotengine.org/en/stable/classes/class_os.html).
