# Effekseer no Godot

O projeto inclui **Effekseer for Godot 4, versão 1.80.5.1**, habilitado em
`Projeto → Configurações do Projeto → Plugins`. Essa versão estável contém
a correção de script para Godot 4.7. O jogo usa Godot 4.7.1 com Forward+.

## Usar um efeito

1. Copie o arquivo `.efkefc` e suas dependências para uma pasta dentro do projeto,
   preservando os caminhos relativos de texturas, modelos, materiais e sons.
2. Aguarde a importação pelo editor. O arquivo será um recurso `EffekseerEffect`;
   selecione-o para ver a prévia no Inspector.
3. Adicione um nó `EffekseerEmitter3D` na cena 3D e arraste o recurso para **Effect**.
   Para cenas 2D, use `EffekseerEmitter2D`.
4. Use **Autoplay** ou chame `play()`. Para efeitos descartáveis em runtime,
   **Autofree** remove o emissor quando o efeito termina.

O menu `Effekseer` nas configurações do projeto controla os limites de instâncias,
quadriláteros e draw calls. A instalação mantém os padrões oficiais. Os efeitos
atuais do combate continuam usando as implementações existentes; instalar o plugin
não os converte automaticamente.

O editor independente de efeitos não é necessário para reproduzir `.efkefc`.
Para usar **Open in Effekseer**, instale o aplicativo separadamente e indique seu
executável em `Configurações do Editor → Effekseer → Editor Path`.

## Distribuição e atualização

- Origem: [release oficial 1.80.5.1](https://github.com/effekseer/EffekseerForGodot4/releases/tag/1.80.5.1).
- Arquivo: `EffekseerForGodot4-180_5_1.zip`.
- SHA-256 do ZIP: `1a4987f748156b4707659e9b96b9e28dad42614e2862dc63ec0da8408e089cb6`.
- Plugin instalado em `addons/effekseer`; licença MIT preservada em `LICENSE`.
- Binários oficiais incluídos: **Windows x86_64** (editor e exportação atual)
  e **Linux x86_64** (regressões no GitHub Actions).
- Os scripts do plugin e os binários são os do pacote oficial. O manifesto
  `effekseer.gdextension` lista apenas esses dois destinos e exige Godot 4.6 ou
  superior, conforme a compatibilidade das versões atuais do plugin.
- Para outro destino, obtenha os binários do pacote oficial e acrescente ao
  manifesto os seletores correspondentes. Os binários de iOS, Android, macOS,
  Web, Windows ARM64 e arquiteturas de 32 bits não fazem parte desta instalação.

Referência: [manual oficial de instalação e uso](https://effekseer.github.io/Help_Godot/v4/en/how-to-use.html).
