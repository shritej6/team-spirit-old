#!/usr/bin/env bash
# Installs a pinned one-server Virtax cluster on the Linux host this runs on.
# For a fresh x86-64 server: a GitHub runner or a boxd machine (region fra).
set -euo pipefail
VERSION="${VIRTAX_VERSION:-0.1.29}"
POOL_SIZE="${POOL_SIZE:-24GiB}"
DIR="${CLUSTER_DIR:-$HOME/virtax-one}"
SUMS="$(cd "$(dirname "$0")/.." && pwd)/infra/virtax.sha256"
BASE=https://storage.googleapis.com/virtax-releases

check_host() {
  [ -e /dev/kvm ] || { echo "no /dev/kvm on this host" >&2; exit 1; }
  sudo -n true
  sudo apt-get update -qq
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq dkms jq openssh-server "linux-headers-$(uname -r)" >/dev/null
}

allow_ssh_to_self() {
  mkdir -p ~/.ssh && chmod 700 ~/.ssh
  [ -f ~/.ssh/id_ed25519 ] || ssh-keygen -q -t ed25519 -N '' -f ~/.ssh/id_ed25519
  grep -qxFf ~/.ssh/id_ed25519.pub ~/.ssh/authorized_keys 2>/dev/null || cat ~/.ssh/id_ed25519.pub >> ~/.ssh/authorized_keys
  chmod 600 ~/.ssh/authorized_keys
  sudo systemctl start ssh
  ssh-keyscan -T 5 "$1" >> ~/.ssh/known_hosts 2>/dev/null
  ssh -o BatchMode=yes "$USER@$1" true
}

# Docker leaves the FORWARD policy at DROP, which would cut the machines off.
# Only traffic through the outside card is let by, so Docker's own networks stay apart.
let_docker_forward() {
  sudo iptables -L DOCKER-USER >/dev/null 2>&1 || return 0
  sudo iptables -I DOCKER-USER -s 10.64.0.0/10 -o "$CARD" -j ACCEPT
  sudo iptables -I DOCKER-USER -d 10.64.0.0/10 -i "$CARD" -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT
}

download() { # program name in the release, target file
  curl -fsSL --retry 3 -o "$2" "$BASE/releases/$VERSION/$1"
  local want; want=$(awk -v f="$VERSION/$1" '$2==f{print $1}' "$SUMS")
  [ -n "$want" ] || { echo "no pinned checksum for $VERSION/$1 in $SUMS" >&2; exit 1; }
  echo "$want  $2" | sha256sum -c -
}

ROUTE=$(ip -4 route get 1.1.1.1)
CARD=$(sed -n 's/.* dev \([^ ]*\).*/\1/p' <<<"$ROUTE" | head -1)
ADDR=$(sed -n 's/.* src \([^ ]*\).*/\1/p' <<<"$ROUTE" | head -1)
echo "kernel $(uname -r), card $CARD, release $VERSION"
check_host; allow_ssh_to_self "$ADDR"; let_docker_forward
mkdir -p "$DIR"; cd "$DIR"
download "virtax-install-linux-$(uname -m)" virtax-install
download "vx-linux-$(uname -m).tar.gz" vx.tar.gz
chmod +x virtax-install; tar -xzf vx.tar.gz; sudo install -m 0755 "$(find . -name vx -type f | head -1)" /usr/local/bin/vx
[ -f cluster.toml ] || ./virtax-install init --example single-node
sed -i -e "s/ubuntu@192\.0\.2\.10/$USER@$ADDR/; s/192\.0\.2\.10/$ADDR/g" -e "s/^outside = .*/outside = \"$CARD\"/" \
  -e "s/^version = .*/version = \"$VERSION\"/" -e "s/^size = .*/size = \"$POOL_SIZE\"/" cluster.toml
./virtax-install up cluster.toml
echo "$ADDR" > address
