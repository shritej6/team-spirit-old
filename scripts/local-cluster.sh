#!/usr/bin/env bash
# Builds the local arm64 cluster on a Mac (M3 or newer) in a Lima VM.
#   scripts/local-cluster.sh create    make the VM and install Virtax
#   scripts/local-cluster.sh destroy   delete the VM and the cluster's keys
# Never start a machine from a point here: it crashes the VM, and again at each boot.
set -euo pipefail
cd "$(dirname "$0")/.."
VM=virtax-dev; VERSION=0.1.29; L="$PWD/.local-cluster"

write_ssh_files() { # address
  mkdir -p "$L/bin"; rm -f "$L/known_hosts"
  cat > "$L/ssh_config" <<C
Host $1
  User $USER
  IdentityFile $HOME/.lima/_config/user
  IdentitiesOnly yes
  BatchMode yes
  StrictHostKeyChecking accept-new
  UserKnownHostsFile $L/known_hosts
  ControlMaster no
C
  for p in ssh scp; do
    printf '#!/bin/sh\nexec /usr/bin/%s -F %s/ssh_config "$@"\n' "$p" "$L" > "$L/bin/$p"; chmod +x "$L/bin/$p"
  done
}

create() {
  [ ! -e "$L/.virtax-state" ] || { echo "a cluster exists; run destroy first" >&2; exit 1; }
  limactl start --tty=false --name="$VM" infra/lima/virtax-dev.yaml
  local addr; addr=$(limactl shell --workdir / "$VM" ip -4 -br addr show lima0 | awk '{split($3,a,"/"); print a[1]}')
  write_ssh_files "$addr"
  export PATH="$L/bin:$PATH"; ssh "$addr" 'sudo cloud-init status --wait; test -e /dev/kvm'
  cd "$L"; rm -f cluster.toml; ./virtax-install init --example single-node
  sed -i '' -e "s/ubuntu@192\.0\.2\.10/$USER@$addr/; s/192\.0\.2\.10/$addr/g" \
    -e 's/^outside = .*/outside = "lima0"/' -e "s/^version = .*/version = \"$VERSION\"/" cluster.toml
  ./virtax-install up cluster.toml
  echo "$addr" > address
}

case "${1:-}" in
  create) create ;;
  destroy) limactl delete --force "$VM"; rm -rf "$L/.virtax-state" "$L/cluster.toml" "$L/address" ;;
  *) echo "usage: $0 create|destroy" >&2; exit 2 ;;
esac
