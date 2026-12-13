{
  lib,
  pkgs,
  driver,
}:
let
  # Treat every guest command as data. Never forward one to the build host
  sudo = pkgs.writeShellScript "record-hosted-invocation" ''
    set -eu
    test "$#" = 3
    test "$1" = -nH
    test "$2" = --
    test -x "$3"
    printf '%s\n' "$3" > hosted
  '';
  tart = pkgs.writeShellScriptBin "tart" ''
    set -eu
    test "$TART_NO_AUTO_PRUNE" = 1
    case $1 in
      list) echo base ;;
      clone)
        test "$2" = base
        [[ $3 == ndw-* ]]
        mkdir "$3"
        echo "$3" > clone
        ;;
      run)
        test "$*" = "run --no-graphics --no-clipboard --no-audio --net-host $(cat clone)"
        if [[ $stage == startup ]]; then exit 1; fi
        touch running
        while [[ ! -e stopped ]]; do sleep 0.1; done
        ;;
      exec)
        shift
        if [[ $1 == -i ]]; then
          shift
          test "$1" = "$(cat clone)"
          test "$5" = /nix/var/nix/profiles/default/bin/nix-store
          test "$6" = --import
          test "$(cat)" = closure
          if [[ $stage == import ]]; then exit 27; fi
          touch imported
        elif [[ $2 == /usr/bin/true ]]; then
          test "$1" = "$(cat clone)"
          test -f running
        else
          test "$1" = "$(cat clone)"
          test "$2" = /usr/bin/sudo
          test "$5" = "$(cat ../hosted)"
          test -f imported
          touch tested
          if [[ $stage == guest ]]; then exit 42; fi
        fi
        ;;
      stop)
        test "$2" = "$(cat clone)"
        touch stopped ;;
      delete)
        test "$2" = "$(cat clone)"
        test -f stopped
        rmdir "$2"
        if [[ $stage == delete ]]; then exit 1; fi ;;
      *) exit 99 ;;
    esac
  '';
  store = pkgs.writeShellScriptBin "nix-store" ''
    set -eu
    case $1 in
      --query)
        test "$2" = --requisites
        test -d "$3"
        if [[ $stage == query ]]; then exit 25; fi
        printf '%s\n' dependency "$3" ;;
      --export)
        test "$2" = dependency
        test -d "$3"
        echo closure
        if [[ $stage == export ]]; then exit 26; fi ;;
      *) exit 99 ;;
    esac
  '';
in
pkgs.runCommand "darwin-vm-driver"
  {
    nativeBuildInputs = [
      tart
      store
    ];
  }
  ''
    set -euo pipefail
    driver=$PWD/driver
    substitute ${lib.getExe driver} "$driver" \
      --replace-fail /usr/bin/sudo ${sudo}
    chmod +x "$driver"
    export GITHUB_ACTIONS=true RUNNER_ENVIRONMENT=github-hosted RUNNER_OS=macOS RUNNER_ARCH=ARM64
    for override in GITHUB_ACTIONS=false RUNNER_ENVIRONMENT=self-hosted RUNNER_OS=Linux RUNNER_ARCH=X64; do
      if env "$override" "$driver" --github-actions > log 2>&1; then exit 1; fi
      grep -F 'Refusing activation' log
      test ! -f hosted
    done
    "$driver" --github-actions
    test -s hosted
    for base in missing ../base -base ghcr.io/example/image:latest; do
      if "$driver" --tart "$base" > log 2>&1; then exit 1; fi
    done
    test ! -e clone

    exercise() {
      local stage=$1 expected=$2 actual=0
      mkdir "$stage"
      cd "$stage"
      stage=$stage "${lib.getExe driver}" --tart base || actual=$?
      test "$actual" = "$expected"
      case "$stage" in
        success|guest|delete) test -f tested ;;
        *) test ! -e tested ;;
      esac
      test -f stopped
      test ! -d "$(cat clone)"
      cd ..
    }
    exercise success 0
    exercise startup 1
    exercise query 25
    exercise export 26
    exercise import 27
    exercise guest 42
    exercise delete 1
    touch "$out"
  ''
