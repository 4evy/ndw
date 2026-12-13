{
  lib,
  pkgs,
  darwin,
}:
let
  nix = pkgs.writeShellScriptBin "nix" ''
    set -eu
    test "$1" = --extra-experimental-features
    test "$2" = "nix-command flakes"
    shift 2
    printf '%s\n' "$@" > "$PWD/$1.args"
    case "$1" in
      eval) echo '{"mac.test":"darwin.configurations","old":"darwinConfigurations"}' ;;
      build)
        echo "$PWD/system"
        if [[ -e multiple ]]; then echo "$PWD/other"; fi ;;
      *) exit 99 ;;
    esac
  '';
in
pkgs.runCommand "darwin-cli-test" { } ''
  set -euo pipefail
  substitute ${lib.getExe darwin} darwin \
    --replace-fail /nix/var/nix/profiles/default/bin ${nix}/bin \
    --replace-fail /usr/bin/sudo ${pkgs.coreutils}/bin/false
  chmod +x darwin
  mkdir system
  touch system/activate
  chmod +x system/activate
  ./darwin build --flake '.#mac.test' --option foo --dry-run --cores 2 --no-link > result
  test "$(cat result)" = "$PWD/system"
  grep -Fx '.#.darwin.configurations."mac.test".system' build.args
  grep -Fx -- --no-link build.args
  grep -Fx -- --dry-run eval.args
  if grep -Fx -- --cores eval.args; then exit 1; fi
  ./darwin check --dry-run --hostname old --flake .
  grep -Fx '.#.darwinConfigurations."old".system' build.args
  for args in eval.args build.args; do grep -Fx -- --no-write-lock-file "$args"; done

  rejects() {
    local expected=$1
    shift
    if ./darwin "$@" > log 2>&1; then
      echo "unexpected success: $*" >&2
      exit 1
    fi
    grep -F -- "$expected" log || { cat log >&2; exit 1; }
  }
  rejects 'unknown Darwin configuration' build --flake '.#missing'
  rejects 'requires a path' option
  rejects 'unexpected argument' option programs.zsh.enable extra
  rejects 'evaluation flags' option programs.zsh.enable --no-link
  rejects 'requires' version --flake .
  rejects 'requires' switch --json
  rejects 'conflicting host names' build --flake '.#mac.test' --hostname old
  rejects 'only one action' check switch
  rejects 'extra installables' switch -- --expr x
  rejects 'bypasses activation' switch -- --profile foo
  rejects 'temporary build root' check --flake '.#old' --no-link
  rejects 'single path component' generations --profile-name ../foo
  rejects 'unrelated profile' generations --profile "$PWD/log"
  rejects 'requires' build --generation 1
  rejects 'choose either' generations --profile-name laptop --profile ./test
  rejects 'generation link' generations --profile ./test-2-link
  rejects 'configuration name is empty' build --flake '.#'
  rejects 'double quotes' build --flake '.#bad"name'
  rejects 'only once' build --flake . --flake .
  rejects 'missing required arguments' build --option one
  rejects 'forwarded Nix flags' repair --offline
  rejects 'generation action conflicts' check --rollback
  rejects 'expects auto' build --diff invalid
  rejects 'must resolve to a built' check --store-path "$PWD/system"
  rejects 'cannot be combined' switch --store-path "$PWD/system" --flake .
  rejects 'temporary build root' switch --flake '.#old' -- -oresult
  rejects 'required local build root' check --flake '.#old'
  touch multiple
  rejects 'expected one built Darwin system' build --flake '.#old'
  touch "$out"
''
