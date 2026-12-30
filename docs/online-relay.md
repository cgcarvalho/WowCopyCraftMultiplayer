# Salas online com relay WebSocket

O anfitrião cria uma sala e compartilha um código de seis caracteres. Até três
amigos entram usando **Entrar com código**. Ninguém precisa abrir portas no
roteador: cada computador inicia uma conexão de saída para o mesmo relay WSS.
No acampamento, clicar no código da sala copia o convite.

Instância deste projeto: **wowcopycraft-relay-9vvf**, Free, Virginia.
[Painel do serviço](https://dashboard.render.com/web/srv-dcqhufg8v5cc739a9l60)
e [saúde do relay](https://wowcopycraft-relay-9vvf.onrender.com/health).
O endpoint público já está definido em `Config/online.cfg`.
O preset Windows inclui esse arquivo explicitamente na distribuição.

```mermaid
flowchart LR
  H[Godot anfitrião<br/>simulação e autoridade] <-->|WSS| R[Render Free<br/>relay Node.js]
  A[Godot aliado 1] <-->|WSS| R
  B[Godot aliado 2] <-->|WSS| R
  C[Godot aliado 3] <-->|WSS| R
```

## Publicar no Render

1. No Render, crie um **Blueprint** a partir de
   `https://github.com/cgcarvalho/WowCopyCraftMultiplayer`, branch `feat/godot-3d`.
2. Revise o `render.yaml`: Web Service **Free**, Node 24.15.0, região Virginia,
   raiz `relay`, instalação `npm ci --omit=dev`, execução `npm start`, health check
   `/health`. A variável privada `RELAY_SECRET` é gerada pelo Render. Preserve-a
   nos próximos deploys para permitir que as salas sejam retomadas.
3. Depois do deploy, confira `https://SEU-SERVICO.onrender.com/health`.
4. Configure em `Config/online.cfg` o endpoint
   `wss://SEU-SERVICO.onrender.com/relay` e distribua essa mesma configuração
   com o jogo. O endereço real deve vir do serviço criado no Render.

O deploy automático está desativado: publicar alterações no jogo não reinicia
o relay de partidas em andamento. Use **Manual Deploy** quando necessário.
Nenhuma chave secreta deve entrar no Godot ou no Git. O código de sala é um
convite para uma partida privada; não há contas, lista pública nem ranking.

Para desenvolvimento, `user://online_3d.cfg` permite substituir o endpoint
sem alterar o projeto. A opção `--relay-url=` tem prioridade sobre os dois
arquivos. Endereços públicos precisam usar WSS; WS é permitido apenas em
`127.0.0.1` ou `localhost`.

## Como funciona

O `RelayPeer3D` implementa `MultiplayerPeerExtension`. O Godot continua usando
os mesmos RPCs, snapshots compactos, heróis, skins, casts, DoTs, perigos e
acampamento. O anfitrião mantém ID 1 e valida todas as ações. Clientes têm IDs
de 2 a 4 e só podem enviar pacotes ao anfitrião; o relay grava a identidade real
de origem. Ele não executa Godot nem simula o combate.

O protocolo usa controles JSON e pacotes binários com cabeçalho de oito bytes:
versão, modo, canal, byte reservado e destino/origem int32 little-endian.
O payload é o pacote opaco do Godot. Há limites de tamanho, frequência,
capacidade e buffers; snapshots descartáveis não formam uma fila crescente.
Mesmo RPCs marcados como não confiáveis passam por TCP no WebSocket, portanto
perdas de rede podem aumentar a latência até a retransmissão.

Uma queda breve reserva a vaga por dois minutos. Tickets de retomada assinados
com `jose` preservam a identidade; o ticket do host inclui o grupo e permite
restaurar a sala após reiniciar o relay, sem banco de dados. Tickets são
renovados durante a sessão. Após reconectar, o host reenvia o estado completo;
ações acumuladas na queda não são reproduzidas. Quando a conexão do anfitrião
cai, a simulação pausa. A saída explícita dele encerra a sala; não há migração
de host. Entrar apenas pelo código depois de fechar o jogo cria um novo membro.

## Limites do plano gratuito

O Render não define uma duração máxima fixa para uma conexão WebSocket.
Deploys e reinícios ainda podem desconectar os clientes. O plano Free pode
suspender o serviço após 15 minutos sem mensagens recebidas; o primeiro acesso
depois disso pode demorar cerca de um minuto. Durante uma sala conectada, os
heartbeats mantêm tráfego recebido. Não há serviço externo para impedir o
repouso de salas vazias.

O plano tem franquias compartilhadas de horas e tráfego: não oferece
disponibilidade ilimitada. Os quatro jogadores precisam usar versões
compatíveis do jogo. Em rede congestionada, WSS tem mais latência que o ENet
direto. **Criar por IP** e **Entrar por IP**, UDP 8083, continuam disponíveis.

Referências: [WebSockets no Render](https://render.com/docs/websocket),
[limites Free](https://render.com/docs/free),
[Blueprint](https://render.com/docs/blueprint-spec).

## Desenvolvimento e testes

```powershell
cd relay
npm ci
npm test
npm start
# Em outro terminal, na raiz:
godot --path . -- --relay-url=ws://127.0.0.1:8080/relay
python tests/run_relay_checks.py --godot godot --logs-dir reports/relay
```

O teste inicia quatro processos Godot e verifica a preparação do grupo,
movimento, skills, cura, alterações de talentos, partida e retorno. Interrompe
uma conexão e reinicia o processo Node, exigindo o mesmo código, identidades e
estado. O teste Node verifica capacidade, roteamento, pacotes inválidos,
retomada, saída e expiração. Em um serviço publicado:

```powershell
python tests/run_relay_checks.py --url wss://SEU-SERVICO.onrender.com/relay
```

Nesse caso não há reinício remoto do servidor; o teste de queda de um cliente
continua ativo. Os arquivos do relay e seus pacotes npm são excluídos da
exportação Godot.

## Validação da implantação — 30/12/2026

- Render: deploy `dep-dcqhug08v5cc739a9mc0` ativo, plano Free, `/health` HTTP 200.
- Regressão do jogo: 45 suítes e 4.289 verificações, incluindo ENet.
- Relay local: quatro processos Godot, 98 verificações de gameplay, retomada
  após queda e reinício do Node, código e personagens preservados.
- Relay público WSS no Render: quatro processos Godot, 94 verificações de
  gameplay, queda e retomada de um cliente e encerramento pelo anfitrião.
- Interface online: 12 verificações, com capturas nativas em quatro resoluções.
- Servidor Node: cinco testes de protocolo e segurança; auditoria npm sem
  vulnerabilidades conhecidas nas dependências instaladas.

O backend está no commit `9f9269e`. O deploy automático permanece desligado:
os commits seguintes que configuram o cliente não reiniciam o relay.
