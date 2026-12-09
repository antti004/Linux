#!/usr/bin/env bash
set -euo pipefail

# Usage: ./install-coreos-telegraf.sh <live-iso-host-ip> [target-disk] [http-port]
# Example: ./install-coreos-telegraf.sh 192.168.1.50 /dev/sda 8000

if [ "$#" -lt 1 ]; then
  echo "Usage: $0 <live-iso-host-ip> [target-disk] [http-port]" >&2
  exit 1
fi

TARGET_IP="$1"
TARGET_DISK="${2:-/dev/sda}"
HTTP_PORT="${3:-8000}"
BU_FILE="telegraf.bu"
IGN_FILE="config.ign"

if [ ! -f "$BU_FILE" ]; then
  echo "Error: $BU_FILE not found in current directory." >&2
  exit 1
fi

HOST_IP="$(ip route get "$TARGET_IP" | awk '{for(i=1;i<=NF;i++) if ($i=="src") print $(i+1)}')"
if [ -z "$HOST_IP" ]; then
  echo "Error: Could not determine source IP toward $TARGET_IP." >&2
  exit 1
fi

echo "Compiling $BU_FILE -> $IGN_FILE using Butane..."
podman run --rm -i -v "$(pwd):/work:Z" -w /work quay.io/coreos/butane:release \
  --pretty --strict < "$BU_FILE" > "$IGN_FILE"

echo "Serving $IGN_FILE on http://${HOST_IP}:${HTTP_PORT}/${IGN_FILE} ..."
python3 -m http.server "$HTTP_PORT" --bind "$HOST_IP" >/tmp/fcos-ign-http.log 2>&1 &
HTTP_PID=$!
trap 'kill "$HTTP_PID" 2>/dev/null || true' EXIT

sleep 1

echo "Installing Fedora CoreOS onto ${TARGET_IP}:${TARGET_DISK} ..."
ssh -o StrictHostKeyChecking=accept-new "core@${TARGET_IP}" \
  "sudo coreos-installer install '${TARGET_DISK}' --ignition-url 'http://${HOST_IP}:${HTTP_PORT}/${IGN_FILE}' --insecure-ignition && sudo reboot"

echo "Installation triggered. Wait for ${TARGET_IP} to reboot into the provisioned system."