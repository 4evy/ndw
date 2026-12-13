{
  lib,
  pkgs,
  evaluate,
}:
let
  brew = pkgs.writeShellScriptBin "brew" ''
    set -eu
    test "$PWD" = "$HOME"
    test "$1" = bundle
    test "$3" = "--file=$expectedBrewfile"
    test "$HOMEBREW_NO_AUTO_UPDATE" = 1
    test -z "$HOMEBREW_BUNDLE_INSTALL_CLEANUP$HOMEBREW_BUNDLE_FORCE_INSTALL_CLEANUP"
    test "$EXAMPLE" = "Alice's \$HOME"
    printf '%s' "$2" >> calls
    action=$2
    shift 3
    printf ' %s' "$@" >> calls
    printf '\n' >> calls
    test ! -f "fail-$action" || exit 1
  '';
  machine = evaluate {
    users = {
      knownUsers = [
        "alice"
        "retired"
        "protected"
      ];
      knownGroups = [
        "example"
        "obsolete"
        "builtin"
      ];
      groups.example = {
        gid = 810;
        description = "Example group";
        members = [
          "alice"
          "bob"
        ];
      };
      users.alice = {
        uid = 811;
        gid = 810;
        home = "/Users/Test Account";
        createHome = true;
        description = "Test Account";
        shell = "/bin/zsh";
      };
    };
    homebrew = {
      enable = true;
      prefix = toString brew;
      user = "alice";
      brews = [ "hello" ];
      on.activation = {
        cleanup = {
          mode = "zap";
          types = [
            "cask"
            "tap"
            "cask"
          ];
        };
        extra = {
          flags = [ "--verbose" ];
          env.EXAMPLE = "Alice's $HOME";
        };
      };
    };
  };
  inherit (machine.config.system.activation) steps;
  # Resolve the synthetic root inside the fixture, including manifest targets
  runtime = pkgs.writeText "runtime.sh" (
    lib.replaceStrings
      [
        "/usr/bin/sw_vers"
        "/usr/sbin/sysctl"
        "/System/Library/Filesystems/apfs.fs/Contents/Resources/apfs.util"
        "/etc/synthetic"
        "/private/var/run"
        "/run"
        ''"/''${run_target#/}''
      ]
      [
        "version"
        "architecture"
        "mount_runtime"
        "$PWD/etc/synthetic"
        "$PWD/private/var/run"
        "$PWD/run"
        ''"$PWD/''${run_target#/}''
      ]
      ''
        ${steps.run.checks}
        if [[ $1 == check ]]; then exit 0; fi
        ${steps.run.text}
      ''
  );
  # Keep the generated checks and actions together so their data flow
  # matches activation. No directory service or account mutation is real
  mock =
    lib.replaceStrings
      [
        "/usr/bin/dscl"
        "/usr/sbin/sysadminctl"
        "/usr/sbin/createhomedir"
        "/bin/launchctl"
        "/usr/bin/sudo"
      ]
      [
        "dscl"
        "sysadminctl"
        "createhomedir"
        "launchctl"
        "as_owner"
      ];
  accounts = pkgs.writeText "accounts.sh" (mock ''
    ${steps.users.functions}
    ${steps.users.checks}
    if [[ $1 == check ]]; then exit 0; fi
    ${steps.users.prepare}
    ${steps.groups.text}
    ${steps.users.text}
  '');
  bundle = pkgs.writeText "bundle.sh" (mock ''
    ${steps.homebrew.checks}
    if [[ $1 == check ]]; then exit 0; fi
    ${steps.homebrew.text}
  '');
in
pkgs.runCommand "darwin-module-test" {
  inherit accounts bundle runtime;
  expectedBrewfile = machine.config.system.build.brewfile;
  nativeBuildInputs = [ pkgs.jq ];
} (builtins.readFile ./modules.sh)
