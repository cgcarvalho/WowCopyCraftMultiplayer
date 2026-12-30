# Refúgio da Última Chama

O acampamento é o lobby 3D antes da partida. **Jogar solo** abre uma preparação
local; **Criar sala** abre o mesmo espaço para até quatro pessoas em UDP 8083.
Os convidados usam **Entrar por IP** e aparecem juntos ao redor da fogueira.

![Acampamento no Godot](../Art3D/Source/Camp/Validation/camp-1280x720.png)

## Preparar o grupo

Use **WASD** para caminhar, o carrossel para trocar de personagem e a linha
**Visual** para escolher as roupas disponíveis. **Talentos** e **Builds** abrem
as mesmas árvores e a biblioteca local usadas na tela inicial.

Cada participante confirma **Estou pronto**. O anfitrião usa **Partir** quando
todos confirmarem. Trocar personagem, skin ou build desmarca o próprio jogador.
Alterar o plano ou mudar a composição do grupo exige confirmar novamente.
Quem está pronto continua podendo caminhar, mas precisa desmarcar a confirmação
para voltar a treinar skills. O grupo não precisa de uma composição fixa de classes.

As estações têm nomes visíveis no cenário. Aproxime-se e pressione **E**:

| Estação | Função |
|---|---|
| Fogueira | Restaura sua vida, recurso e recargas e limpa os efeitos do treino. |
| Visuais | Foca o seletor das skins disponíveis para o personagem. |
| Expedição | Abre a mesa de planejamento compartilhada. O anfitrião escolhe; os aliados consultam. |
| Treinamento | Seleciona o manequim e mostra os controles das skills. |

**Percurso**, no alto da tela, também abre a mesa. **Ir treinar** posiciona somente
o solicitante perto do manequim. **Restaurar** oferece o mesmo preparo da fogueira;
**Simular ferimentos** reduz apenas sua própria vida, permitindo experimentar cura.

## Treino real, sem perigos

As teclas **1 / 2 / 3 / R**, os ataques básicos, as conjurações e os DoTs usam
as implementações reais dos kits e a simulação do anfitrião. O manequim é compartilhado,
tem 1.000.000 PV e não pode morrer. Ele não ataca; jogadores não causam dano uns aos outros.
Não há ondas, perigos ambientais, avanço de expedição ou acúmulo de estatísticas de combate
durante o acampamento. O relatório anterior permanece disponível nas opções.

Confirmar a preparação limpa recargas, casts e efeitos do próprio treino. Ao partir,
todos são reposicionados e reinicializados pelas regras normais do encontro: recurso
inicial, escudos, buffs e DoTs não são levados do manequim para o boss.

## Mesa e percursos

O anfitrião escolhe **Arena**, **Expedição** ou **Treino**. Arena e Treino usam a
arena selecionada. A Expedição oferece dois percursos completos, reutilizando as seis arenas:

| Percurso | Etapas |
|---|---|
| Trilha Arcana | Ruínas → Forja → evento no Jardim → Porto |
| Travessia Invernal | Glacial → Coliseu → evento no Jardim → Porto |

Cada percurso mantém as bênçãos entre os trechos. O Coliseu preserva suas ondas;
o Jardim mantém o evento de purificação. A mesa mostra a sequência escolhida a todos.

Depois de uma vitória ou derrota, o anfitrião pode abrir **Esc → Nova preparação •
Acampamento**. Isso reúne as mesmas conexões e personagens no refúgio e reinicia
o percurso, sem as bênçãos da expedição anterior. O tooltip do botão informa esse efeito.
Sair da sala continua voltando à tela inicial 3D.

## Implementação e fontes

- `CampSession3D`: confirmação por participante, revisões do plano, estações e restauração.
- `CampHUD3D`: grupo, personalização, mesa e partida, com foco de teclado e layout adaptável.
- `CampScenery3D`: colisões, iluminação, nomes das estações, fogo e brasas.
- `RunDirector3D`: preserva a rota original e acrescenta a Travessia Invernal.
- `Art3D/Camp/Camp.glb` e `Art3D/CampDummy/CampDummy.glb`: modelos originais do novo cenário.
- `Art3D/Source/Camp`: fontes Blender editáveis, relatório de geração e evidências.
- `tools/blender/build_camp.py`: geração reproduzível com o kit Blender do projeto.

O cenário tem cerca de 50 mil vértices, agrupados em vinte lotes de material;
o manequim tem cinco lotes. Materiais e acabamento reaproveitam o estilo das arenas.
As árvores e rochas externas enquadram uma clareira delimitada; os personagens
usam os modelos, rigs e skins já aprovados. Não há transferência de imagens para serviços externos.

Os pedidos de preparação passam por RPCs que usam o remetente real, conferem a
revisão do plano e restringem a configuração ao anfitrião. Clientes não enviam
posições de teleporte nem IDs de outro participante. A volta do encontro invalida
os comandos ainda em trânsito. Mensagens de movimento e combate mantêm as validações
de alcance, custo, recarga e rodada existentes.

## Verificar

```powershell
python tests/run_checks.py --suite camp_3d
python tests/run_checks.py --network-only --suite camp_3d_network
godot --path . res://tests/camp_3d_preview.tscn -- --graphics=high
```

O teste de rede usa quatro processos reais: chegada tardia, movimento por WASD,
skills e cura, preparação, bloqueio de alterações indevidas, troca de talentos,
saída para a arena e retorno com as conexões preservadas. A prévia visual organiza
quatro personagens localmente para as capturas; a sincronização é validada pelo teste separado.

As capturas nativas cobrem 800×600, 960×540, 1280×720 e 1920×1080 e os três perfis
gráficos em Forward+ numa RTX 3070. Os testes locais de ENet não comprovam acesso
pela internet através de roteadores externos, nem desempenho em computadores menos potentes.

A regressão completa aprovou 4.282 verificações em 45 suítes, incluindo 16 de rede.
As execuções finais cobrem 96 verificações do acampamento, 84 do seu teste com
quatro processos e 551 da interface de talentos. O teste atualizado de rede das
arenas, integrado da branch remota, também passou em suas 24 verificações.
