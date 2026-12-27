# Aurora Cinema para LG webOS

Adaptação do Aurora Cinema Dark 2 da Philco para a LG LF595B com webOS 2.0. Inclui o papel de parede original, sete favoritos e atalhos de Entradas, TV ao Vivo e PS4.

## Instalar pelo Termux

Ative o Developer Mode na LG. Se for a primeira conexão, abra o app Developer Mode e ative o Key Server. Rode no Termux da mesma rede:

```bash
curl -fsSL https://raw.githubusercontent.com/itps10/cleanyourtv/aurora-lg-webos/webos/instalar-termux.sh -o instalar-aurora-lg.sh && bash instalar-aurora-lg.sh
```

Informe o IPv4 da TV e digite a passphrase exibida nela quando o SSH pedir. O instalador mantém a conexão SSH disponível por até dez minutos de inatividade para reaproveitamento no Termux. Quando o log mostrar `installed`, abra **Aurora Cinema** no Home da LG. Se o log continuar aberto, saia dele com `Ctrl+C`.

## Compilar

```bash
npx --package=@webos-tools/cli@3.2.6 -- ares-package --no-minify app
```

O código está em `app/`. A versão inicial foi conferida em Chromium a 1280 × 720. A instalação e os atalhos para apps, TV ao Vivo e HDMI ainda precisam de confirmação na LF595B. O botão Home abre o menu da LG. O card Xbox mostra instruções para entradas HDMI.
