# RU UFC (iOS)

Aplicativo iOS nativo em SwiftUI para consultar o saldo e o historico recente do cartao do Restaurante Universitario da UFC, baseado na logica do repositorio `saldo-ru-ufc`.

## Estrutura

- `project.yml` - Definicao do projeto para o XcodeGen (iOS 16.0+)
- `RUUFCApp.swift` - Ponto de entrada do app
- `Models/RUData.swift` - Modelos de dados e erros
- `Services/RUService.swift` - Consulta nativa via `URLSession` e parser HTML
- `Views/ContentView.swift` - Interface SwiftUI e persistencia local via `@AppStorage`
- `Info.plist` - Configuracoes do bundle (`CFBundleDisplayName = RU UFC`)
- `.github/workflows/build-ru-ufc.yml` - Workflow para gerar o arquivo `.ipa` sem assinatura

Nota sobre o workflow: `xcodegen generate` e `xcodebuild` rodam na raiz do repositorio porque `project.yml` esta na raiz. Se voce mover o projeto para uma subpasta (ex: `RUUFC/`), adicione `defaults: { run: { working-directory: RUUFC } }` no job `build` do arquivo `.github/workflows/build-ru-ufc.yml`.

## Como gerar o `.ipa` pelo GitHub Actions

1. Suba este repositorio para o GitHub.
2. Abra a aba **Actions** no repositorio.
3. Selecione o workflow **Build RU UFC IPA**.
4. Clique em **Run workflow** e aguarde a conclusao do build.
5. Ao final da execucao, baixe o artifact **RUUFC-ipa** e extraia o arquivo `RUUFC.ipa`.

## Como instalar no iPhone (sem jailbreak)

### AltStore Classic

1. Conecte o iPhone ao computador (ou use Wi-Fi sync configurado) com o AltServer em execucao.
2. Envie o `RUUFC.ipa` para o iPhone (AirDrop, Arquivos ou iCloud Drive).
3. Abra o app **AltStore** no iPhone, toque na aba **My Apps**, toque no botao **+** no canto superior esquerdo e selecione `RUUFC.ipa`.

### Sideloadly

1. Conecte o iPhone ao computador via cabo USB e abra o **Sideloadly**.
2. Arraste o arquivo `RUUFC.ipa` para o Sideloadly.
3. Informe seu Apple ID, clique em **Start** e conclua a autenticacao se solicitado.
4. No iPhone, acesse **Ajustes > Geral > Gestao de VPN e Dispositivo** e confie no perfil do seu Apple ID antes de abrir o app.
