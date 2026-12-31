#!/usr/bin/env bash
# Proves that a fork carries on from memory: a program keeps a counter and a
# random token in memory only. The fork must show the same token and a counter
# past the captured one. A fresh machine (the control) must show another token.
#
# --no-fork stops after the capture. Use it on Apple silicon: there, starting a
# machine from a point crashes the whole Linux VM (an Apple fault, described in
# https://github.com/boxd-sh/virtax/issues/2030), so a fork is refused.
set -euo pipefail
cd "$(dirname "$0")/.."
. scripts/env.sh
FORK_TEST=yes; [ "${1:-}" != "--no-fork" ] || FORK_TEST=no
ARCH=$(vx node list --json | jq -r '[.. | .architecture? // empty] | map(select(. != "")) | first')
if [ "$FORK_TEST" = yes ] && [ "$ARCH" = arm64 ] && [ "${ALLOW_ARM64_FORK:-no}" != yes ]; then
  echo "refused: this arm64 cluster may be nested on a Mac; use --no-fork" >&2; exit 2
fi
P="${AGENT:-claude}-smoke-$$"
MACHINES=(); POINT=""; DISKS=(); NET=""

cleanup() {
  for m in ${MACHINES[@]+"${MACHINES[@]}"}; do
    vx machine stop "$m" --wait >/dev/null 2>&1 || true
    vx machine remove "$m" --disks all >/dev/null || echo "left over: $m" >&2
  done
  [ -z "$POINT" ] || vx point remove "$POINT" >/dev/null || echo "left over: $POINT" >&2
  for d in ${DISKS[@]+"${DISKS[@]}"}; do vx disk remove "$d" >/dev/null 2>&1 || true; done
  [ -z "$NET" ] || vx network remove "$NET" >/dev/null || echo "left over: $NET" >&2
}
trap cleanup EXIT

PROGRAM='t=$(cat /proc/sys/kernel/random/uuid); n=0; while :; do n=$((n+1)); echo "$t $n" > /s.new; mv /s.new /state; sleep 0.1; done'
state() { vx machine exec "$1" -- cat /state; }
id() { jq -r .id; }
fresh() { # name -> sets M
  local d; d=$(vx disk from-image docker.io/library/busybox:1.37 --architecture "$ARCH" --name "$P-$1-boot" --json | id)
  vx disk wait "$d" >/dev/null
  M=$(vx machine create "$d" --name "$P-$1" --cpus 1 --memory 256M --net "eth0=$NET" --egress eth0=none --wait --json -- sh -c "$PROGRAM" | id)
  MACHINES+=("$M")
}

NET=$(vx network create --name "$P" --json | id)
fresh source; SOURCE=$M
fresh control; CONTROL=$M
sleep 3
read -r T0 N0 <<<"$(state "$SOURCE")"
POINT=$(vx machine capture "$SOURCE" --name "$P-point" --json | id)
vx point wait "$POINT" >/dev/null
if [ "$FORK_TEST" = no ]; then
  sleep 1; read -r T1 N1 <<<"$(state "$SOURCE")"; read -r TC _ <<<"$(state "$CONTROL")"
  echo "source before capture: $T0 $N0, after: $T1 $N1"; echo "control: $TC"
  [ "$T0" = "$T1" ] && [ "$N1" -gt "$N0" ] && [ "$TC" != "$T0" ] || { echo "FAIL: the source did not carry on"; exit 1; }
  echo "PASS (no fork tested)"; exit 0
fi
COPY=$(vx disk copy "$(vx point get "$POINT" --json | jq -r '.disks[]|select(.name=="boot")|.disk')" --name "$P-fork-boot" --json | id)
DISKS+=("$COPY"); vx disk wait "$COPY" >/dev/null
FORK=$(vx machine create "$COPY" --point "$POINT" --name "$P-fork" --net "eth0=$NET" --egress eth0=none --wait --json | id)
MACHINES+=("$FORK")
sleep 1
read -r T1 N1 <<<"$(state "$FORK")"; sleep 1; read -r T2 N2 <<<"$(state "$FORK")"
read -r TC _ <<<"$(state "$CONTROL")"
echo "source before capture: $T0 $N0"; echo "fork: $T1 $N1, one second later $N2"; echo "control: $TC"
[ "$T0" = "$T1" ] && [ "$T1" = "$T2" ] && [ "$N1" -ge "$N0" ] && [ "$N2" -gt "$N1" ] || { echo "FAIL: the fork did not carry on"; exit 1; }
[ "$TC" != "$T0" ] || { echo "FAIL: the control has the same token"; exit 1; }
echo "PASS"
