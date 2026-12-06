# ROS 2 Jazzy C++ Dev Container (WSLg GPU + Netshoot)

WSL2 + WSLg 環境向けの ROS 2 Jazzy C++ Dev Container テンプレートです。

## 特徴

- **WSLg ネイティブ GUI + GPU ハードウェアアクセラレーション**: noVNC などのブラウザ経由ではなく、WSLg に直接表示します。`/dev/dxg` + `/usr/lib/wsl` + Mesa D3D12 (`GALLIUM_DRIVER=d3d12`) により NVIDIA / AMD / Intel いずれの GPU でもアクセラレーションが有効です。
- **ネットワークデバッグ環境**:
  - `nicolaka/netshoot` サイドカーコンテナ (`ros2-netshoot`) を `network_mode: host` + `NET_ADMIN` / `NET_RAW` で同時起動します。
  - `ros2` コンテナ本体にも `iproute2`, `net-tools`, `iputils-ping`, `dnsutils`, `traceroute`, `tcpdump`, `netcat-openbsd`, `socat`, `nmap`, `curl`, `iperf3`, `mtr-tiny`, `ethtool` を同梱しています。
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

## 動作確認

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
