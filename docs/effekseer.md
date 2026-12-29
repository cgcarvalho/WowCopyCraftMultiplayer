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
quadriláteros e draw calls. A instalação mantém os padrões oficiais.

## Efeitos do jogo

A apresentação do combate 3D usa **42 composições originais**, com variantes
Leve, Equilibrado e Alto: **126 arquivos `.efkefc`**. As treze texturas de partículas
são procedurais, em 256 × 256, com transparência e mipmaps. Não foram usados
efeitos de demonstração de terceiros.

Os efeitos foram reforçados para a câmera elevada: partículas com silhuetas
maiores, cores mais presentes e brilho HDR controlado. Chamas, cristais facetados,
folhas, feixes de luz e ondas de choque têm formas próprias. Os impactos comuns
usam 85% da escala base, e cura/absorção usam 95%; a primeira versão usava 45% e
60%. O Shadow Bolt tem caveira maior e um rastro de fogo mais espesso e longo,
mantendo o roxo escuro.

Flechas, projéteis de gelo, Assombrar e rebites usam rastros contínuos com um único
buffer de geometria por projétil, que desaparecem suavemente após o contato.
Os golpes corpo a corpo também usam material emissivo nos rastros das armas.
Explosões, críticos e impactos fortes iluminam brevemente o cenário com luzes
sem sombras, limitadas a **6 / 10 / 14** nos três níveis gráficos. A geometria
das áreas de perigo continua acompanhando o alcance real da habilidade.

| Kit | Apresentação |
| --- | --- |
| Aurora | Preparação sombria, aparição do Assombrar, Corrupção e Agonia persistentes, renovação dos DoTs e explosões do Caos. O Shadow Bolt preserva sua esfera/caveira e recebe chamas e impacto Effekseer. |
| Gandalfalo | Névoa e fragmentos de gelo, fratura extra nos críticos, armadura e nevasca; preparação elétrica, raios ramificados e áreas de tempestade. |
| Charger | Preparação sagrada, cura no alvo, reação do escudo ao absorver dano, runas de consagração e faróis. |
| Tiagolas / Sir Gura | Rastros das armas acompanhando as especializações, contatos de aço, impactos carmesins e sangramento persistente. |
| Lulu | Rastros maiores nos tiros fortes, partículas de natureza, marca de presa e impacto da mordida na chegada real do lobo. |
| Téo | Rastros de rebites, foguete visual no fim da conjuração, explosões, fumaça de aquecimento, dispositivos e sobrecarga da torreta. |
| Jefferson e arenas | Acúmulo de energia, ruptura, lança e cataclismo; partículas para vapor, espinhos, gelo e descargas. Os contornos de perigo mantêm o tamanho da área real. |

`EffekseerVFX3D` seleciona recursos por habilidade, personagem, especialização e
qualidade. Os limites locais são **24 / 40 / 64 emissores simultâneos**, com espaço
reservado para impactos importantes. As composições de qualidade inferior usam
menos partículas. Efeitos contínuos reutilizam um emissor com clipes finitos;
sair da árvore, interromper um estado ou devolver um efeito ao pool encerra sua
reprodução. A troca de qualidade substitui o recurso de cada emissor ativo.

Os eventos visuais usam o fluxo multiplayer existente. Dano, colisão, alcance,
recarga e duração das habilidades continuam sob controle do servidor. DoTs,
escudos, campos e marcas persistentes acompanham os estados replicados, inclusive
ao entrar durante uma luta. Servidores headless e `--no-presentation-3d` não criam
os novos emissores cosméticos.

Abra `tests/effekseer_3d_preview.tscn` com F6 para a galeria. Os argumentos
`--page=0`, `--page=1` e `--page=2` mostram os grupos de efeitos. O teste
`tests/effekseer_3d.tscn` verifica recursos, dependências e integração; com renderização
normal também exercita as 15 especializações, limites e limpeza na arena.

## Editar e reconstruir

Os projetos editáveis ficam em `Art3D/Source/Effekseer`; os recursos do jogo,
em `Art3D/Spells/Effekseer`. O manifesto registra fontes e hashes dos binários.
O script `tools/build_effekseer.py` gera as composições originais e as exporta pelo
CLI oficial. Use a versão 1.80.5 do editor para reproduzir a compilação:

```powershell
python tools/build_effekseer.py --tool "C:/caminho/Effekseer/Tool/bin/Effekseer.exe"
```

Para iterar em uma composição, acrescente `--only haunt`, por exemplo. O comando
sem `--tool` apenas escreve as fontes e texturas. Os projetos XML usam os campos
modernos de cor e geração do Effekseer 1.80, com duração de partículas em frames
inteiros. Após editar, aguarde a reimportação no Godot.

Editor usado: [Effekseer 1.80.5 oficial](https://github.com/effekseer/Effekseer/releases/tag/1805),
arquivo `Effekseer1.80.5Win.zip`, SHA-256
`301204073b4982c278b0160d04abd7168b13aeff83e2a9e770858ed5e7dfd0e7`.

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
