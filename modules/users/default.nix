{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib.darwin.options) mkDefaultOption;
  cfg = config.users;
  accountNames = lib.attrsets.mapAttrsToList (_: account: account.name);
  plan =
    names: values:
    let
      managed = lib.attrsets.filterAttrs (_: value: lib.lists.elem value.name names) values;
    in
    {
      inherit managed;
      entries = lib.attrsets.attrValues managed;
      removed = lib.lists.subtractLists (accountNames values) (lib.lists.unique names);
    };
  groups = plan cfg.knownGroups cfg.groups;
  users = plan cfg.knownUsers cfg.users;
  validGroup =
    name:
    lib.darwin.paths.isFileName name
    && lib.strings.match "[^:[:space:][:cntrl:]]+" name != null
    && !lib.strings.hasPrefix "-" name;
  packageUsers = lib.attrsets.filterAttrs (_: user: user.packages != [ ]) cfg.users;
in
{
  options.users = {
    knownGroups = mkDefaultOption (lib.types.listOf lib.types.str) [ ] ''
      Groups ndw creates or deletes to match `users.groups`.

      Exclude system groups.
    '';
    knownUsers = mkDefaultOption (lib.types.listOf lib.darwin.types.accountName) [ ] ''
      Accounts ndw creates or deletes to match `users.users`.

      Exclude administrators and system accounts.
    '';
    groups = mkDefaultOption (lib.types.attrsOf (
      lib.types.submodule ./group.nix
    )) { } "Group definitions by name.";
    users = mkDefaultOption (lib.types.attrsOf (
      lib.types.submodule ./user.nix
    )) { } "Account settings and packages by user.";
    gids =
      mkDefaultOption (lib.types.attrsOf lib.types.str) { } "Configuration keys by managed group ID."
      // {
        internal = true;
      };
    uids =
      mkDefaultOption (lib.types.attrsOf lib.types.str) { } "Configuration keys by managed user ID."
      // {
        internal = true;
      };
  };
  config = {
    assertions = [
      {
        assertion = !(lib.lists.elem "root" users.removed);
        message = "Remove root from users.knownUsers to preserve the root account";
      }
      {
        assertion =
          config.system.primary.user == null || !(lib.lists.elem config.system.primary.user users.removed);
        message = "Remove the primary account from users.knownUsers to preserve it";
      }
      {
        assertion = lib.lists.all (
          user: user.name != "root" || user.home == null || user.home == "/var/root"
        ) (lib.attrsets.attrValues cfg.users);
        message = "The root user's home must be null or /var/root";
      }
      {
        assertion = lib.lists.all validGroup (cfg.knownGroups ++ accountNames cfg.groups);
        message = "Group names must be single record names without a leading dash, colon, whitespace or control characters";
      }
      {
        assertion = lib.lists.allUnique (accountNames cfg.users);
        message = "User account names must be unique";
      }
      {
        assertion = lib.lists.allUnique (accountNames cfg.groups);
        message = "Group names must be unique";
      }
    ]
    ++ lib.lists.map (user: {
      assertion = user.uid != null;
      message = "Set a numeric UID for ${user.name} because it is in users.knownUsers";
    }) users.entries
    ++ lib.lists.concatMap (
      user:
      lib.lists.map
        (shell: {
          assertion =
            user.ignoreShellProgramCheck
            || !(lib.lists.elem (user.shell.pname or null) (
              if shell == "bash" then
                [
                  "bash"
                  "bash-interactive"
                ]
              else
                [ shell ]
            ))
            || config.programs.${shell}.enable;
          message = "Set programs.${shell}.enable for ${user.name} or enable users.users.<name>.ignoreShellProgramCheck";
        })
        [
          "bash"
          "zsh"
        ]
    ) (lib.attrsets.attrValues cfg.users);
    warnings = lib.lists.concatMap (
      user:
      lib.lists.optional (
        user.shell.pname or null == "bash"
      ) "Use pkgs.bashInteractive for ${user.name}'s interactive login shell"
    ) (lib.attrsets.attrValues cfg.users);
    users.gids = lib.modules.mkMerge (
      lib.attrsets.mapAttrsToList (key: group: { ${lib.toString group.gid} = key; }) groups.managed
    );
    users.uids = lib.modules.mkMerge (
      lib.attrsets.mapAttrsToList (key: user: { ${lib.toString user.uid} = key; }) users.managed
    );
    environment.shells = lib.lists.filter lib.types.shellPackage.check (
      lib.attrsets.mapAttrsToList (_: user: user.shell) cfg.users
    );
    environment.files = lib.attrsets.mapAttrs' (
      _: user:
      lib.attrsets.nameValuePair "profiles/per-user/${user.name}" {
        source = pkgs.buildEnv {
          name = "user-environment-${user.name}";
          paths = user.packages;
          pathsToLink = config.environment.paths.link;
          extraOutputsToInstall = config.environment.outputs.install;
          inherit (config.system.build.environment) postBuild;
          nativeBuildInputs = lib.attrsets.attrValues { inherit (pkgs) findutils; };
        };
      }
    ) packageUsers;
    environment.profiles = lib.modules.mkIf (packageUsers != { }) (
      lib.modules.mkOrder 900 [ "/etc/profiles/per-user/$USER" ]
    );
    system.activation.steps = import ./activation.nix {
      inherit
        lib
        pkgs
        cfg
        users
        groups
        ;
    };
  };
}
