{
  lib,
  pkgs,
  cfg,
  runtime,
}:
let
  inherit (runtime) nixd nixBin verifyNixd;
  installerNixd = "/usr/local/bin/determinate-nixd";
  readyNixd = if cfg.enable then nixd else installerNixd;
  command = lib.strings.escapeShellArgs;
  failIf = lib.darwin.shell.failIf;
  readyBin = if cfg.enable then nixBin else "/nix/var/nix/profiles/default/bin";
  restoringInstaller = ''
    jq --exit-status 'any(.[]; .kind == "daemons" and .domain == "system"
      and .user == "" and .label == "systems.determinate.nix-daemon" and .restore != null)' \
      <<< "$launchd_previous_jobs" >/dev/null
  '';
  checkDaemon = ''
    # Several Determinate releases can report the same upstream Nix version
    # Check the process that owns the launchd job after the socket responds
    determinate_expected_version=$(NIX_CONF_DIR=/var/empty NIX_USER_CONF_FILES=/dev/null NIX_CONFIG="" ${
      command [
        "${readyBin}/nix-daemon"
        "--version"
      ]
    })
    determinate_store=$(timeout --foreground --kill-after=5 30 ${
      command [
        "${readyBin}/nix"
        "--extra-experimental-features"
        "nix-command"
        "store"
        "info"
        "--json"
        "--store"
        "daemon"
      ]
    })
    ${failIf ''! jq --exit-status --arg version "''${determinate_expected_version##* }" '.version == $version' <<< "$determinate_store" >/dev/null'' "the running Nix daemon does not match the selected runtime"}
    determinate_pid=$(/bin/launchctl print system/systems.determinate.nix-daemon \
      | /usr/bin/awk '$1 == "pid" && $2 == "=" { print $3 }')
    ${failIf "[[ ! $determinate_pid =~ ^[0-9]+$ ]]" "cannot identify the running Determinate Nixd"}
    determinate_process=$(/bin/ps -ww -p "$determinate_pid" -o comm=)
    ${failIf ''[[ ! "$determinate_process" -ef ${command [ readyNixd ]} ]]'' "the running Determinate Nixd does not match the selected executable"}
  '';
in
{
  determinate-ready = {
    deps = [ "launchd" ];
    runtimeInputs =
      lib.attrsets.attrValues { inherit (pkgs) jq; } ++ lib.lists.optional cfg.enable cfg.package;
    text =
      if cfg.enable then
        checkDaemon
      else
        ''
          # A disabled generation must verify an installer handback before
          # committing its profile, just as an enabled generation does
          if ${restoringInstaller}then
            ${checkDaemon}
          fi
        '';
  };
  determinate-handback = lib.modules.mkIf (!cfg.enable) {
    deps = [ "files" ];
    runtimeInputs = lib.attrsets.attrValues { inherit (pkgs) jq; };
    text = ''
      if ${restoringInstaller}then
        # Regenerate the base configuration with the installer runtime
        # before starting its daemon, including on version downgrades
        ${installerNixd} --nix-bin /nix/var/nix/profiles/default/bin \
          init --stop-after nix-configuration
      fi
    '';
  };
  launchd = lib.modules.mkIf (!cfg.enable) {
    deps = [ "determinate-handback" ];
    # Discovery in the core launchd checks must run before this check
    checks = lib.modules.mkAfter ''
      if ${restoringInstaller}then
        ${lib.strings.concatMapStringsSep "\n"
          (
            path:
            failIf "[[ ! -x ${command [ path ]} ]]" "cannot restore the installer runtime, missing executable: ${path}"
          )
          [
            installerNixd
            "/nix/var/nix/profiles/default/bin/nix"
            "/nix/var/nix/profiles/default/bin/nix-daemon"
          ]
        }
        ${verifyNixd} ${installerNixd}
      fi
    '';
  };
  extra.deps = [ "determinate-ready" ];
}
