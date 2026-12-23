# RU UFC (iOS)

Aplicativo nativo em SwiftUI para consultar o saldo e o histórico de refeições do cartão do Restaurante Universitário da UFC, baseado na lógica do pacote [saldo-ru-ufc](https://github.com/luisgbr1el/saldo-ru-ufc).

A consulta é feita diretamente pelo iPhone no portal público do SIPAC (`si3.ufc.br`), sem servidor intermediário, sem dependências externas e compatível com instalação via sideload (sem jailbreak).

## Capturas de tela
<img width="250" alt="IMG_3924" src="https://github.com/user-attachments/assets/bd5b3596-e883-49fa-a900-6b37e0e264cc" />

## Recursos

- **Saldo em destaque**: exibe a quantidade de créditos disponíveis, o nome do titular, o cartão, a matrícula e o horário da última atualização.
- **Histórico recente**: lista compras de créditos, almoços e jantares com data, horário e variação de saldo.
- **Atualização automática**: consulta os dados ao abrir o app e ao retornar para o primeiro plano, evitando requisições duplicadas.
- **Atualização manual**: botão de atualização na barra superior e gesto de puxar para baixo (*pull-to-refresh*).
- **Credenciais salvas localmente**: número do cartão e matrícula ficam armazenados apenas no aparelho via `@AppStorage`, podendo ser editados pelo ícone de engrenagem no topo.

## Requisitos

- iPhone ou iPad com **iOS 16.0** ou superior.
- Número do cartão do RU e matrícula vinculada (os mesmos dados usados no portal da UFC).
- Conta gratuita na Apple (Apple ID) para instalar o `.ipa` via AltStore Classic ou Sideloadly.

## Como gerar o `.ipa` pelo GitHub Actions

O repositório inclui um workflow pronto para compilar o app na nuvem sem precisar de um Mac local:

1. Faça fork ou envie este repositório para a sua conta no GitHub.
2. Abra a aba **Actions** no repositório.
3. No menu lateral, selecione **Build RU UFC IPA**.
4. Clique em **Run workflow** e aguarde a conclusão do build em `macos-latest`.
5. Ao finalizar, baixe o artifact **RUUFC-ipa** e extraia o arquivo `RUUFC.ipa`.

> Se você mover os arquivos do app para uma subpasta (por exemplo, `RUUFC/`), adicione `defaults: { run: { working-directory: RUUFC } }` no job `build` dentro de `.github/workflows/build-ru-ufc.yml`.

## Como instalar no iPhone (sem jailbreak)

### AltStore Classic

1. Instale e abra o **AltServer** no computador (Windows ou macOS) e conecte o iPhone via USB ou sincronização por Wi-Fi.
2. Envie o arquivo `RUUFC.ipa` para o iPhone (via AirDrop, iCloud Drive ou app Arquivos).
3. Abra o **AltStore** no iPhone, vá na aba **My Apps**, toque no botão **+** no canto superior esquerdo e selecione `RUUFC.ipa`.

### Sideloadly

1. Conecte o iPhone ao computador via cabo USB e abra o **Sideloadly**.
2. Arraste o arquivo `RUUFC.ipa` para a janela do programa.
3. Informe seu Apple ID, clique em **Start** e conclua a autenticação de dois fatores, se solicitada.
4. No iPhone, acesse **Ajustes > Geral > Gestão de VPN e Dispositivo**, toque no seu Apple ID e selecione **Confiar** antes de abrir o app.

## Estrutura do projeto

- `project.yml` - Definição do projeto para o XcodeGen
- `RUUFCApp.swift` - Ponto de entrada do aplicativo
- `Info.plist` - Configurações do bundle (`CFBundleDisplayName = RU UFC`)
- `Models/RUData.swift` - Modelos de saldo, operações e mensagens de erro
- `Services/RUService.swift` - Requisição `POST` nativa com `URLSession` (`ISO-8859-1`) e parser HTML
- `Views/ContentView.swift` - Interface SwiftUI e gerenciamento de estado
- `.github/workflows/build-ru-ufc.yml` - Pipeline de geração do `.ipa` sem assinatura

## Créditos

Baseado na lógica de consulta do meu próprio repositório [saldo-ru-ufc](https://github.com/luisgbr1el/saldo-ru-ufc).
