#!/usr/bin/env bash
set -euo pipefail

# --- Customize before running ---
DISK="/dev/sda"         # Target drive (e.g., /dev/sda or /dev/nvme0n1)
SWAP_SIZE="4G"          # Set to "0G" to skip swap partition
HOSTNAME="nixos-min"
USERNAME="admin"
TIMEZONE="Europe/Tallinn"