# shellcheck shell=bash
set -E
trap 'printf >&2 "Test failed on line %s at %s\n" "$LINENO" "$BASH_COMMAND"' ERR
export PATH="/nix/var/nix/profiles/default/bin:$PATH:/usr/bin:/bin:/usr/sbin:/sbin"
version=$(/usr/bin/sw_vers -productVersion)
if [[ $EUID != 0 || $(uname -m) != arm64 || ${version%%.*} -lt 27 ]]; then
  echo "Darwin tests require root inside an Apple silicon macOS 27+ VM" >&2
  exit 2
fi
for path in /run/current-system /nix/var/nix/{profiles/system,gcroots/darwin}; do
  if [[ -e $path || -L $path ]]; then
    echo "Expected a clean VM, found $path" >&2
    exit 2
  fi
done

expect_failure() {
  local expected=$1 output
  shift
  if output=$("$@" 2>&1); then
    echo "Unexpected success: $*" >&2
    return 1
  fi
  printf '%s\n' "$output"
  [[ $output == *"$expected"* ]]
}

wait_until_succeeds() {
  local deadline=$((SECONDS + 60))
  until "$@"; do
    if (( SECONDS >= deadline )); then
      echo "Timed out waiting for $*" >&2
      return 1
    fi
    sleep 1
  done
}
