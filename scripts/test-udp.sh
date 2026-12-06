#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage:
  ./scripts/test-udp.sh status [port]          Show NIC IPs and UDP listening sockets (default port: 4002)
  ./scripts/test-udp.sh sniff [port]           Capture UDP packets with tcpdump (default port: 4002)
  ./scripts/test-udp.sh listen [port]          Listen and dump raw UDP payload with nc (default port: 4002)
  ./scripts/test-udp.sh send <ip> <port> [msg] Send a test UDP packet (default msg: "hello-udp")
EOF
}

cmd="${1:-status}"
case "$cmd" in
  status)
    port="${2:-4002}"
    echo "=== Network Interfaces ==="
    ip -br a
    echo ""
    echo "=== UDP Listening Sockets (port $port) ==="
    ss -ulnp | grep -E "State|:${port}\b" || true
    ;;
  sniff)
    port="${2:-4002}"
    echo "Sniffing UDP port $port on all interfaces (Ctrl+C to stop)..."
    sudo tcpdump -i any -nn -X "udp port ${port}"
    ;;
  listen)
    port="${2:-4002}"
    echo "Listening on UDP port $port (Ctrl+C to stop)..."
    nc -u -l -p "${port}" | hexdump -C
    ;;
  send)
    if [ $# -lt 3 ]; then
      usage
      exit 1
    fi
    target_ip="$2"
    target_port="$3"
    msg="${4:-hello-udp}"
    printf '%s' "$msg" | nc -u -w1 "$target_ip" "$target_port"
    echo "Sent '$msg' to ${target_ip}:${target_port}"
    ;;
  *)
    usage
    exit 1
    ;;
esac
