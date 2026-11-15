# Conectar YouTube Music ao shell pelo Tampermonkey

O userscript [ytm_bridge.user.js](./ytm_bridge.user.js) conecta a aba do YouTube
Music à ponte local do shell. Ele publica o estado da faixa e recebe comandos de
play/pause, próxima/anterior, busca e volume.

## Instalação no Helium

1. Instale e habilite a extensão Tampermonkey no Helium.
2. Inicie o shell. Ele sobe automaticamente o servidor local em
   `http://127.0.0.1:26541`.
3. Abra `http://127.0.0.1:26541/ytm_bridge.user.js` no Helium e confirme a
   instalação no Tampermonkey.
4. Abra ou recarregue `https://music.youtube.com`.

Se a URL não abrir a tela de instalação automaticamente, crie um userscript no
Tampermonkey, substitua o conteúdo inicial pelo conteúdo completo de
[ytm_bridge.user.js](./ytm_bridge.user.js) e salve. Não remova o cabeçalho
`==UserScript==`: ele restringe o script ao YouTube Music e autoriza a conexão
com `127.0.0.1`.

## Verificar a conexão

Com o shell e o YouTube Music abertos, execute:

```sh
curl -s http://127.0.0.1:26541/state
```

Uma conexão ativa retorna `"connected":true` e `"hasYtmTab":true`. No shell,
`qs ipc call ytm status` também mostra o estado recebido do player.

O servidor escuta apenas em `127.0.0.1`; não é necessário abrir uma porta na rede.
