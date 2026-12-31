# Source this file: points vx at the cluster. Without VIRTAX_API_KEY in the
# environment, the address and key come from the ignored .local-cluster folder.
# shellcheck shell=bash
if [ -z "${VIRTAX_API_KEY:-}" ]; then
  _root="$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")"
  VIRTAX_API="$(cat "${_root}/.local-cluster/address")"
  VIRTAX_API_KEY="$(cat "${_root}/.local-cluster/.virtax-state/api-key")"
  unset _root
fi
export VIRTAX_API VIRTAX_API_KEY
