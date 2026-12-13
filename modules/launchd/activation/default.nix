{
  config,
  lib,
  pkgs,
  functions,
  jobs,
}:
let
  cfg = config.launchd;
  installJob = pkgs.callPackage ../install.nix { };
  command = lib.strings.escapeShellArgs;
  lines = lib.strings.concatStringsSep "\n";
  environment = import ./environment.nix { inherit config lib; };
  context = import ./context.nix {
    inherit
      config
      lib
      pkgs
      installJob
      ;
  };
  inherit (import ./deploy.nix { inherit config lib context; }) preflight apply;
  prune = import ./prune.nix { inherit lib installJob jobs; };
in
{
  launchd-environment = {
    deps = [ "files" ];
    on.boot = true;
    text = environment.set.system;
  };
  launchd = {
    deps = [
      "files"
      "launchd-environment"
    ];
    runtimeInputs = lib.attrsets.attrValues { inherit (pkgs) diffutils jq; };
    history = {
      launchd_previous_environments = {
        path = "launchd/environment.json";
        merge = ".";
      };
      launchd_previous_jobs = {
        path = "launchd/jobs.json";
        legacy = ''
          if [[ -f $previous_system/systemConfig ]]; then
            # Import only the immutable upstream plists
            launchd_legacy_jobs "$previous_system" daemons "" Library/LaunchDaemons
            ${lib.strings.optionalString (config.system.primary.user != null) ''
              launchd_legacy_jobs "$previous_system" agents ${lib.strings.escapeShellArg config.system.primary.user} user/Library/LaunchAgents
            ''}
          fi
        '';
      };
    };
    checks = lines (
      lib.lists.map preflight jobs
      ++ lib.lists.optional (cfg.environment.variables != { }) ''
        uid=$(${
          command [
            "id"
            "--user"
            "--"
            config.system.primary.user
          ]
        })
        launchd_launch ${lib.strings.escapeShellArg config.system.primary.user} print "user/$uid" >/dev/null
      ''
    );
    functions = import ./functions.nix {
      inherit lib pkgs functions;
      timeout = cfg.stop.timeout;
    };
    text = lines (
      [
        ''
          ${lib.strings.optionalString
            (config.system.primary.user != null && config.system.primary.user != "")
            ''
              launchd_user_environment_changed=false
            ''
          }
          (
            ${lines (
              lib.lists.map prune [
                "daemons"
                "agents"
              ]
            )}
          )
        ''
      ]
      ++ environment.unset
      ++ [ environment.set.user ]
      ++ lib.lists.map apply jobs
    );
  };
}
