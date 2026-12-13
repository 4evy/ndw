# shellcheck shell=bash
: "${guestPath:?}" "${guestProgram:?}"
if [[ $# == 1 && $1 == --github-actions ]]; then
  if [[ ${GITHUB_ACTIONS:-} != true || ${RUNNER_ENVIRONMENT:-} != github-hosted ||
        ${RUNNER_OS:-} != macOS || ${RUNNER_ARCH:-} != ARM64 ]]; then
    echo "Refusing activation outside a GitHub-hosted Apple silicon runner" >&2
    exit 2
  fi
  exec /usr/bin/sudo -nH -- "$guestProgram"
fi
if [[ $# != 2 || $1 != --tart || ! $2 =~ ^[[:alnum:]][[:alnum:]._-]*$ ]]; then
  echo "usage: ${0##*/} --github-actions | --tart LOCAL_VM" >&2
  exit 2
fi

export TART_NO_AUTO_PRUNE=1
if ! tart list --source local --quiet | grep -Fx -- "$2" >/dev/null; then
  echo "Expected a local Tart VM named $2 with Nix and the guest agent" >&2
  exit 2
fi
vm="ndw-$(/usr/bin/uuidgen)"
pid=
cleanup() {
  local status=$?
  if [[ -n $pid ]]; then
    if ! timeout -k 5 45 tart stop "$vm"; then
      kill -KILL "$pid" 2>/dev/null || true
    fi
    wait "$pid" || true
  fi
  tart delete "$vm" || status=1
  exit "$status"
}

tart clone "$2" "$vm"
trap cleanup EXIT
trap 'exit 130' INT TERM
tart run --no-graphics --no-clipboard --no-audio --net-host "$vm" &
pid=$!
deadline=$((SECONDS + 180))
until timeout -k 2 5 tart exec "$vm" /usr/bin/true 2>/dev/null; do
  if ! kill -0 "$pid" 2>/dev/null || (( SECONDS >= deadline )); then
    echo "Tart guest agent did not start in $vm" >&2
    exit 1
  fi
  sleep 2
done

# Stream the local closure into the clone without sharing host directories
paths=$(nix-store --query --requisites "$guestPath")
mapfile -t closure <<< "$paths"
nix-store --export "${closure[@]}" |
  timeout -k 5 600 tart exec -i "$vm" /usr/bin/sudo -nH -- \
    /nix/var/nix/profiles/default/bin/nix-store --import --option require-sigs false >/dev/null
timeout -k 5 900 tart exec "$vm" /usr/bin/sudo -nH -- "$guestProgram"
