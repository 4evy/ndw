{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib.darwin.options) mkDefaultOption;
  cfg = config.launchd;
  functions = import ./functions.nix;
  loginUser = if config.system.primary.user == null then "" else config.system.primary.user;
  environmentValue = lib.types.either lib.types.str (lib.types.listOf lib.types.str);
  environmentType = lib.types.addCheck (lib.types.attrsOf environmentValue) (
    values:
    lib.lists.all (name: name != "" && !lib.strings.hasInfix "=" name) (lib.attrsets.attrNames values)
  );
  normalizeEnvironment = lib.attrsets.mapAttrs (
    _: value: if lib.lists.isList value then lib.strings.concatStringsSep ":" value else value
  );
  job = lib.types.submodule (
    import ./job.nix {
      inherit
        lib
        pkgs
        environmentType
        normalizeEnvironment
        ;
      inherit (cfg) labelPrefix;
    }
  );
  enabled = lib.attrsets.filterAttrs (_: value: value.enable);
  agents = enabled cfg.agents;
  plan = import ./plan.nix {
    inherit
      lib
      pkgs
      agents
      loginUser
      ;
    inherit (cfg) agentUsers;
    daemons = enabled cfg.daemons;
  };
  inherit (plan) definitions manifest;
in
{
  imports = [
    (lib.modules.mkAliasOptionModule [ "launchd" "user" "agents" ] [ "launchd" "agents" ])
    (lib.modules.mkAliasOptionModule
      [ "launchd" "envVariables" ]
      [
        "launchd"
        "system"
        "environment"
        "variables"
      ]
    )
    (lib.modules.mkAliasOptionModule
      [ "launchd" "user" "envVariables" ]
      [
        "launchd"
        "environment"
        "variables"
      ]
    )
  ];

  options.launchd = {
    stop.timeout =
      mkDefaultOption lib.types.ints.positive 120
        "Seconds to wait for a job to unload before activation fails.";
    labelPrefix =
      mkDefaultOption lib.types.str "org.nixos"
        "Prefix for automatically generated job labels.";
    agents = mkDefaultOption (lib.types.attrsOf job) { } "Agents to install for `system.primary.user`.";
    agentUsers = lib.options.mkOption {
      type = lib.types.attrsOf (lib.types.listOf lib.darwin.types.accountName);
      default = { };
      internal = true;
      description = "Accounts for each GUI agent, defaulting to the primary user.";
    };
    daemons = mkDefaultOption (lib.types.attrsOf job) { } "Daemons to install system-wide.";
    environment.variables =
      mkDefaultOption environmentType { } "Variables for the primary user’s launchd session."
      // {
        apply = normalizeEnvironment;
      };
    system.environment.variables =
      mkDefaultOption environmentType { } "Variables for root’s launchd session at activation and boot."
      // {
        apply = normalizeEnvironment;
      };
  };
  config = {
    launchd = import ./login {
      inherit
        config
        lib
        pkgs
        functions
        loginUser
        ;
    };
    assertions = [
      {
        assertion = lib.lists.allUnique (
          lib.lists.map (item: "${item.kind}/${lib.strings.toLower item.label}") definitions
        );
        message = "Use unique launchd labels in each job directory, ignoring ASCII case";
      }
      {
        assertion =
          (agents == { } && cfg.environment.variables == { }) || config.system.primary.user != null;
        message = "Set system.primary.user to configure launchd agents or user environment variables";
      }
    ]
    ++ lib.lists.map (item: {
      assertion = item.valid;
      message = ''
        Check the command and launcher for ${item.label}.
        Use an absolute path for Program and keep slashes out of the label
        and launcher name.
      '';
    }) definitions;
    system.build.launchd = pkgs.linkFarm "launchd" (
      lib.lists.map (item: {
        name = "${item.kind}/${item.label}.plist";
        path = item.source;
      }) definitions
      ++ [
        {
          name = "jobs.json";
          path = (pkgs.formats.json { }).generate "jobs.json" manifest;
        }
        {
          name = "environment.json";
          path = (pkgs.formats.json { }).generate "environment.json" {
            system = cfg.system.environment.variables;
            user = cfg.environment.variables;
            owner = config.system.primary.user;
          };
        }
        {
          name = "restore";
          path = lib.meta.getExe (
            pkgs.callPackage ./login/restore.nix {
              inherit lib functions;
              user = loginUser;
              environment = cfg.environment.variables;
              jobs = manifest;
            }
          );
        }
      ]
    );
    system.activation.steps = import ./activation {
      inherit
        config
        lib
        pkgs
        functions
        ;
      inherit (plan) jobs;
    };
  };
}
