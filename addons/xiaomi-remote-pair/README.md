# Parear controle Xiaomi

Utilitário de diagnóstico para Android TV. Procura o controle Xiaomi pelo
Bluetooth LE e chama o pareamento padrão do Android para o dispositivo
selecionado. O endereço do controle, se necessário, pode ser informado
localmente pelo argumento ADB `--es address ENDERECO`.

Desconecte o nRF Connect e desligue o Bluetooth do celular antes de procurar.
Selecione **Buscar XIAOMI RC** e mantenha pressionados os botões de aplicativos
e Home no Xiaomi enquanto a busca estiver ativa. Se for encontrado, selecione
**Parear XIAOMI RC** e confirme a solicitação do Android.

O status informa se a TV encontrou o controle e se concluiu o pareamento.
As teclas e o Power precisam ser testados à parte. O aplicativo é independente
do Aurora. Ele não usa rede nem guarda dispositivos descobertos.
