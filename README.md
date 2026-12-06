# ROS 2 Jazzy C++ Dev Container (WSLg GPU + Netshoot + MCU UDP)

WSL2 + WSLg 環境向けの ROS 2 Jazzy C++ Dev Container テンプレートです。
マイコン ⇄ Windows ⇄ WSL2 ⇄ Docker の UDP 通信にも対応しています。

## 特徴

- **WSLg ネイティブ GUI + GPU ハードウェアアクセラレーション**: noVNC などのブラウザ経由ではなく、WSLg に直接表示します。`/dev/dxg` + `/usr/lib/wsl` + Mesa D3D12 (`GALLIUM_DRIVER=d3d12`) により NVIDIA / AMD / Intel いずれの GPU でもアクセラレーションが有効です。
- **ネットワークデバッグ環境**:
  - `nicolaka/netshoot` サイドカーコンテナ (`ros2-netshoot`) を `network_mode: host` + `NET_ADMIN` / `NET_RAW` で同時起動します。
  - `ros2` コンテナ本体にも `iproute2`, `net-tools`, `iputils-ping`, `dnsutils`, `traceroute`, `tcpdump`, `netcat-openbsd`, `socat`, `nmap`, `curl`, `iperf3`, `mtr-tiny`, `ethtool` を同梱しています。
- **マイコン ⇄ Docker UDP 通信対応**:
  - コンテナは `network_mode: host` で動作するため、WSL2 とネットワークスタックを共有します。
  - Windows 側の Mirrored ネットワーク + Hyper-V / Windows ファイアウォール設定スクリプト、および NAT 環境用 UDP フォワーダースクリプトを同梱しています。
- **`sudo` 対応ユーザー**: ユーザー名 `dev` / パスワード `pass` で `sudo` を利用できます。

## 前提環境

- Windows 11 (WSL2 + WSLg)
- Docker Desktop (WSL2 backend) または WSL2 内 Docker Engine
- VS Code + Dev Containers 拡張機能

## 使い方

1. リポジトリをクローンして VS Code で開く:
   ```bash
   git clone <this-repo-url>
   code ros2-jazzy-wslg-devcontainer
   ```
2. VS Code で `Ctrl+Shift+P` → **Dev Containers: Reopen in Container** を実行。

## マイコン ⇄ Windows ⇄ WSL2 ⇄ Docker の UDP 通信設定

```text
マイコン (例: 192.168.21.111)
   │  UDP (例: 4001送信 / 4002受信)
   ▼
Windows NIC (例: 192.168.21.2)
   │  [Hyper-V Firewall / Windows Firewall 許可]
   ▼
WSL2 (networkingMode=mirrored により同一IP共有)
   │  [Docker network_mode: host]
   ▼
Docker コンテナ (ROS 2 ノード: INADDR_ANY:4002 等)
```

### 方法 A（推奨）: WSL2 Mirrored モード + ファイアウォール開放

Windows 11 + WSL 2.0 以降では **Mirrored モード** を使うことで、Windows と WSL2 と Docker が同じ IP アドレスを共有し、手動のポート転送なしで双方向 UDP 通信ができます。

1. **Windows 側で管理者 PowerShell を開き、セットアップスクリプトを実行**:
   ```powershell
   # デフォルトで UDP 4001, 4002 を開放（ポートは適宜変更してください）
   powershell -ExecutionPolicy Bypass -File .\scripts\windows\setup-wsl-udp.ps1 -Ports 4001,4002
   ```
   - `%USERPROFILE%\.wslconfig` に `networkingMode=mirrored` を設定
   - Hyper-V ファイアウォール（WSL2 宛インバウンド UDP）を開放
   - Windows Defender ファイアウォール（インバウンド UDP）を開放
2. `.wslconfig` を新規変更した場合は、PowerShell で `wsl --shutdown` を実行して WSL / Docker を再起動。
3. **Docker Desktop を使用している場合**:
   - **Settings → Resources → Network → Enable host networking** を ON にして Apply & Restart してください。
   - （WSL2 内のネイティブ Docker Engine を使っている場合は不要です。）

### 方法 B（フォールバック）: NAT モード環境で UDP フォワーダーを使う

Windows 10 や何らかの理由で `networkingMode=mirrored` を使えない場合、Windows の `netsh interface portproxy` は TCP 専用で UDP を転送できないため、同梱の UDP フォワーダーを使用します。

```powershell
# Windows 側 PowerShell で実行（UDP 4002 を自動で検出した WSL2 IP へ転送）
powershell -ExecutionPolicy Bypass -File .\scripts\windows\udp-forward-to-wsl.ps1 -Ports 4002 -ShowPackets
```

※ Windows ファイアウォールで対象 UDP ポートの受信を許可しておく必要があります。

### UDP 疎通確認・切り分け（コンテナ内）

```bash
chmod +x ./scripts/test-udp.sh

# 1. コンテナから見えている IP と待ち受け UDP ソケットを確認
./scripts/test-udp.sh status 4002

# 2. 実際に UDP パケットがコンテナまで届いているか tcpdump で確認（パスワード: pass）
./scripts/test-udp.sh sniff 4002

# 3. 簡易受信テスト（ROS 2 ノードを止めた状態で実行）
./scripts/test-udp.sh listen 4002

# 4. 簡易送信テスト（マイコン宛にテストパケット送信）
./scripts/test-udp.sh send 192.168.21.111 4001 "test"
```

## 動作確認（GUI / netshoot / sudo）

- **GPU ハードウェアアクセラレーション確認**（コンテナ内）:
  ```bash
  glxinfo -B | grep -E "OpenGL renderer|Accelerated"
  ```
  `D3D12 (...)` および `Accelerated: yes` が表示されれば有効です。
- **GUI 確認**（コンテナ内）:
  ```bash
  ros2 run turtlesim turtlesim_node
  # または
  rviz2
  ```
- **netshoot コンテナに入る**（WSL 側）:
  ```bash
  docker exec -it ros2-netshoot zsh
  ```
- **sudo 確認**（コンテナ内、パスワードは `pass`）:
  ```bash
  sudo id
  ```
