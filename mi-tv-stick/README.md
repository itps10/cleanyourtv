# Aurora Cinema no Mi TV Stick conectado à LG

O Aurora da Philco roda no Android TV do Mi TV Stick. O papel de parede e os cards foram reaproveitados. O menu de entradas da LG fica no controle da TV.

1. Ligue o Stick ao HDMI da LG e use a fonte de energia dele.
2. Na LG ative **SIMPLINK (HDMI-CEC)** e **Sincronização automática de energia**, se disponível. No Stick ative o HDMI-CEC, se disponível no menu.
3. No Stick abra **Configurações → Preferências do dispositivo → Sobre**, pressione **OK** em **Compilação** sete vezes e habilite **Depuração USB** nas opções do desenvolvedor. Anote o IP exibido nos detalhes da rede.
4. No Termux conectado à mesma rede, rode:

```bash
curl -fsSL https://raw.githubusercontent.com/itps10/cleanyourtv/aurora-lg-webos/mi-tv-stick/instalar.sh -o instalar-aurora-stick.sh && bash instalar-aurora-stick.sh IP_DO_STICK
```

Aceite a solicitação ADB na tela do Stick e execute novamente se a primeira tentativa pedir autorização. O instalador verifica o alvo, instala e abre o Aurora, aplica o tema e confirma qual app responde à ação Home.

Para uso normal, acione o botão de ligar do controle do Stick. O comportamento depende da troca HDMI por CEC entre a LG e o Stick. Teste também desligar, aguardar e ligar pelo controle da LG para ver se ela retorna ao HDMI do Stick. O Termux só é usado na instalação e na manutenção.

Para restaurar o Home que o ADB identificou antes da troca:

```bash
bash instalar-aurora-stick.sh IP_DO_STICK restaurar
```
