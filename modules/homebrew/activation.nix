{
  lib,
  pkgs,
  cfg,
  brew,
  brewfile,
}:
let
  shell = lib.darwin.shell;
  activation = cfg.on.activation;
  inherit (activation) cleanup;
  command = lib.strings.escapeShellArgs;
  inherit (lib.darwin.shell) failIf;
  bundle =
    action:
    let
      onlyCheck = lib.lists.elem action [
        "validate"
        "check"
      ];
      subcommand =
        {
          validate = "list";
          check = "cleanup";
          install = "install";
          cleanup = "cleanup";
        }
        .${action};
      isCleanup = subcommand == "cleanup";
      environment = activation.extra.env // {
        # Keep cleanup separate so its package scope is explicit
        HOMEBREW_BUNDLE_INSTALL_CLEANUP = "";
        HOMEBREW_BUNDLE_FORCE_INSTALL_CLEANUP = "";
        HOMEBREW_NO_AUTO_UPDATE = if onlyCheck || !activation.auto.update then "1" else "";
      };
      path = lib.strings.makeBinPath (
        [ cfg.prefix ] ++ lib.lists.optional (cfg.mas.apps != { }) pkgs.mas
      );
      application = pkgs.writeShellApplication {
        name = "homebrew-${action}";
        # Environment values and generated arguments are literal strings
        excludeShellChecks = [ "SC2016" ];
        text = ''
          ${lib.strings.concatMapAttrsStringSep "\n" (
            name: value: "export ${name}='${lib.strings.replaceStrings [ "'" ] [ "'\\''" ] value}'"
          ) environment}
          export PATH=${lib.strings.escapeShellArg "${path}:"}"$PATH"
          cd "$HOME"
          exec ${
            command (
              [
                brew
                "bundle"
                subcommand
                "--file=${brewfile}"
              ]
              ++ lib.lists.optional (action == "validate") "--all"
              ++ lib.lists.optionals isCleanup (
                lib.lists.map (type: "--${type}") (lib.lists.unique cleanup.types)
                ++ lib.lists.optional (!onlyCheck) "--force"
                ++ lib.lists.optional (!onlyCheck && cleanup.mode == "zap") "--zap"
              )
              ++ lib.lists.optionals (action == "install") (
                [ (if activation.upgrade then "--upgrade" else "--no-upgrade") ] ++ activation.extra.flags
              )
            )
          }
        '';
      };
      user = if cfg.user == null then "" else cfg.user;
    in
    ''
      brew_uid=$(id --user -- ${lib.strings.escapeShellArg user}) || exit 1
      if [[ $brew_uid == 0 ]]; then
        ${shell.fail "error: refusing to run Homebrew as root"}
      fi
      if /bin/launchctl print "gui/$brew_uid" >/dev/null 2>&1; then
        ${
          (
            # Brew uses these markers to choose user/* even inside a GUI session
            shell.asUser user (
              [ "/usr/bin/env" ]
              ++
                lib.lists.concatMap
                  (name: [
                    "-u"
                    name
                  ])
                  [
                    "SUDO_USER"
                    "HOMEBREW_SUDO_USER"
                    "SSH_TTY"
                    "HOMEBREW_SSH_TTY"
                  ]
              ++ [ (lib.meta.getExe application) ]
            )
          )
        }
      else
        ${
          (command [
            "/usr/bin/sudo"
            "--non-interactive"
            "--user=${user}"
            "--set-home"
            "--"
            (lib.meta.getExe application)
          ])
        }
      fi
    '';
  check = action: message: ''
    if ! homebrew_check_output=$(
      {
        ${bundle action}
      } </dev/null 2>&1
    ); then
      printf >&2 '%s\n%s\n' ${lib.strings.escapeShellArg message} "$homebrew_check_output"
      exit 2
    fi
  '';
in
{
  homebrew = {
    deps = [ "launchd" ];
    checks = ''
      ${failIf "[[ ! -x ${lib.strings.escapeShellArg brew} ]]" "expected Homebrew at ${cfg.prefix}, check homebrew.prefix"}
      ${check "validate" "error: Homebrew Brewfile validation failed"}
      ${lib.strings.optionalString (cleanup.mode == "check") (
        check "check" "error: Homebrew cleanup check failed"
      )}
    '';
    text = ''
      printf 'Installing Homebrew packages...\n'
      ${bundle "install"}
      ${lib.strings.optionalString
        (lib.lists.elem cleanup.mode [
          "uninstall"
          "zap"
        ])
        ''
          ${bundle "cleanup"}
          ${check "check" "error: Homebrew cleanup verification failed"}
        ''
      }
    '';
  };
  extra.deps = [ "homebrew" ];
}
