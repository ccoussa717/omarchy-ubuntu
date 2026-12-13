#!/usr/bin/env bash
# One-line bootstrap installer for Omarchy Quattro on Ubuntu 26.04 LTS (amd64)
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/ccoussa717/omarchy-ubuntu/ubuntu/install/ubuntu/boot.sh | bash
set -euo pipefail

REPO_URL="${OMARCHY_UBUNTU_GIT_URL:-https://github.com/ccoussa717/omarchy-ubuntu.git}"
REPO_BRANCH="${OMARCHY_UBUNTU_BRANCH:-ubuntu}"
INSTALL_DIR="${OMARCHY_UBUNTU_DIR:-$HOME/.local/share/omarchy-ubuntu}"

echo "============================================================"
echo "  Omarchy Quattro (v4.6.1) for Ubuntu 26.04 LTS"
echo "============================================================"

# Verify architecture
ARCH="$(dpkg --print-architecture 2>/dev/null || uname -m)"
if [[ "$ARCH" != "amd64" && "$ARCH" != "x86_64" ]]; then
  echo "ERROR: Prebuilt packages currently target amd64/x86_64 (detected: $ARCH)." >&2
  echo "You can still clone the repo and build from source with Docker:" >&2
  echo "  ./packaging/ubuntu/scripts/build-all.sh" >&2
  exit 1
fi

# Verify Ubuntu 26.04
if [[ -r /etc/os-release ]]; then
  # shellcheck disable=SC1091
  . /etc/os-release
  if [[ "${ID:-}" != "ubuntu" || "${VERSION_ID:-}" != "26.04" ]]; then
    echo "WARNING: Detected ${PRETTY_NAME:-unknown}. This port is built and tested for Ubuntu 26.04 LTS." >&2
    echo "Press Ctrl+C within 5 seconds to cancel, or wait to continue..." >&2
    sleep 5
  fi
fi

# Ensure git and curl are present
if ! command -v git >/dev/null 2>&1 || ! command -v curl >/dev/null 2>&1; then
  echo "==> Installing git and curl..."
  sudo apt-get update -qq
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends git curl ca-certificates
fi

# Clone or update repository
if [[ -d "$INSTALL_DIR/.git" ]]; then
  echo "==> Updating existing checkout at $INSTALL_DIR..."
  git -C "$INSTALL_DIR" fetch origin "$REPO_BRANCH" --depth=1
  git -C "$INSTALL_DIR" checkout "$REPO_BRANCH"
  git -C "$INSTALL_DIR" reset --hard "origin/$REPO_BRANCH"
else
  echo "==> Cloning $REPO_URL (branch $REPO_BRANCH) into $INSTALL_DIR..."
  mkdir -p "$(dirname "$INSTALL_DIR")"
  git clone --depth=1 --branch "$REPO_BRANCH" "$REPO_URL" "$INSTALL_DIR"
fi

cd "$INSTALL_DIR"

if [[ "${OMARCHY_UBUNTU_BUILD_FROM_SOURCE:-0}" == "1" ]]; then
  echo "==> Building all 31 .deb packages from source via Docker..."
  ./packaging/ubuntu/scripts/build-all.sh
fi

echo "==> Running Omarchy Ubuntu installer..."
exec ./install/ubuntu/install.sh
