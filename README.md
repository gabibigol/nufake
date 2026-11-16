# DarkAfter — kit hacker iOS (v1)

App sideloaded multi-módulo para iPhone stock (sem jailbreak). iOS 16+ (feito p/ iOS 26).

## Módulos da v1

| Aba | O que faz | API real |
|---|---|---|
| **Rádio** | Scanner BLE (nome, RSSI, serviços; toque conecta e lê serviços), Radar UWB U2 (distância + ângulo de âncoras), NFC leitor NDEF + gravador | CoreBluetooth, NearbyInteraction, CoreNFC |
| **Rede** | Scanner LAN: TCP connect scan rápido (portas comuns) em /24 + descoberta Bonjour (airplay/http) + título HTTP de hosts web → identifica câmera/NAS/TV/app | sockets BSD, NSNetService, URLSession |
| **Sensores** | Detector de toque/vibração (acelerômetro, limiar calibrável, log + haptico), GPS logger (CSV persistente em Documents, exporta p/ Arquivos/AirDrop), Geofence (entra/sai de raio → notificação local) | CoreMotion, CoreLocation, UserNotifications |
| **Aparelho** | IMEI, modelo exato (hw.machine), iOS, bateria, RAM, armazenamento, uptime, Face ID/Touch, status do lock, feed de eventos e **GERAR FICHA** (arquivo de texto exportável com tudo) | CellularData, sysctl, UIDevice, LocalAuthentication |
| **Painel** | Servidor WebSocket embutido (porta config, padrão 9777): envia JSON a cada 5 s (bateria, posição, uptime, últimos eventos) e recebe mensagens. `test/panel.html` é a central no navegador do PC | Network.framework (NWListener + NWProtocolWebSocket) |

## Estrutura

```
darkafter/
├─ DarkAfter.xcodeproj        (pronto — só abrir/buildar)
├─ DarkAfter/
│  ├─ DarkAfterApp.swift      entrada
│  ├─ AppModel.swift          estado compartilhado + helpers de rede
│  ├─ ContentView.swift       tabs + estilo cyber
│  ├─ RadioView.swift          BLE + UWB + NFC
│  ├─ LANView.swift            scanner de rede local
│  ├─ SensorsView.swift        toque + GPS + geofence
│  ├─ DeviceView.swift         ficha do aparelho
│  ├─ RemotePanel.swift        servidor WS
│  ├─ Info.plist               permissões (movimento, proximidade, rede local, localização c/ background)
│  └─ Assets.xcassets          ícone "DA" verde neon 1024²
└─ test/panel.html            painel remoto p/ navegador do PC
```

## Compilar

**Opção A — MacinCloud:**
1. macincloud.com → conta → novo build com `darkafter-build.zip` (ou abra `DarkAfter.xcodeproj` na sua área).
2. Team = seu Apple ID (Automatic). Target: iOS Device.
3. Build **Release** → recebe o `.ipa`.

**Opção B — Mac com Xcode 15+:** abra `DarkAfter.xcodeproj`, Signing & Capabilities → seu team → Archive → Distribute (Development) → exportar IPA.

> Plano B se o Xcode reclamar do projeto: crie app SwiftUI vazio `DarkAfter`, troque os arquivos pela pasta `DarkAfter/`, mantenha o Info.plist com as chaves de permissão e o bundle id `br.darkafter.app`.

### Grátis: GitHub Actions (sem pagar MacinCloud)

O arquivo `.github/workflows/build.yml` já está no projeto. Passo a passo:

1. Crie conta gratuita no github.com e um **repo público** vazio, ex.: `darkafter-build`.
2. No terminal (com Git instalado):
   ```bat
   cd D:\darkafter\darkafter
   git init -b main
   git add -A
   git commit -m "v1"
   git remote add origin https://github.com/SEU_USER/darkafter-build.git
   git push -u origin main
   ```
3. O CI roda sozinho (~3 min num runner macOS) e gera o artefato **DarkAfter.ipa** na aba **Actions**. Baixe.
4. Depois de ter o app funcionando e rodando bem, considere deixar o repo privado (em repo privado os minutos macOS são pagos).

Limite gratuito: 2.000 min macOS/mês em repo público (≈ 80 builds).
O IPA sai sem assinatura — quem assina é o plumesign/Sideloadly no passo abaixo.

## Assinar e instalar (Windows, conta gratuita)

Mesmo fluxo do CapCut/PixSwap:

```bat
plumesign.exe account login -u SEU_EMAIL -p ***
plumesign.exe account devices
plumesign.exe sign --package "D:\caminho\DarkAfter.ipa" --apple-id --register-and-install --udid <UDID>
```

Válido 7 dias. ⚠️ Conta gratuita = **máx. 3 apps** ativos (CapCut já ocupa um).

## Testes rápidos após instalar

1. **Rádio** → ESCANEAR BLE: deve listar qualquer fone/relogio por perto. NFC: leia uma tag (adesivo NDEF comum) e depois GRAVE num cartão NTAG215+.
2. **Rede** → VARRER REDE na sua Wi-Fi: seu roteador deve aparecer (portas 80/53). Se tiver TV/impressora/câmera IP, aparecem com o rótulo.
3. **Sensores** → detector de toque: ligue, deixe 10 s parado na mesa, toque a mesa → deve disparar haptico + evento. GPS: ande 1 quarteirão, confira pontos no CSV.
4. **Aparelho** → IMEI deve aparecer (confira contra Ajustes → Geral → Sobre, campo IMEI). GERAR FICHA → compartilhar no WhatsApp p/ você.
5. **Painel** → suba o servidor, abra `test/panel.html` no PC, conecte `ws://IP:9777` → telemetria a cada 5 s.

## Limites honestos (iOS stock, sem jailbreak)

- Não lê SMS/chamadas, não vê tela de outros apps em background.
- Wi-Fi scan passivo amplo e senha da rede conectada exigem entitlement MDM (conta paga/enterprise) — v2 experimental.
- Gravação de vídeo/mic contínua em background (spy mode) — v2.
- Crypto lab (hashes, cifras, brute PIN), teclado keylogger, modo camaleão — v2.
- Port scan é TCP connect (sem raw sockets): portas fechadas por firewall podem dar falso negativo.
- Radar UWB só mede âncoras U2 (AirTags, carros, beacons com chip UWB) — não mede pessoas.

## v2 (fila)

1. Mic remoto (streaming áudio via WebSocket/RTSP)
2. Crypto lab (MD5/SHA, César/Vigenère/Morse, HIBP)
3. Modo camaleão (ícone/nome "calculadora")
4. Push fantasma na tela travada
5. Tentar entitlement MDM (senha Wi-Fi) — requer team pago ou enterprise
