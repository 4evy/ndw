{
  config,
  lib,
  options,
  ...
}:
let
  hook = config.system.activationScripts.hjem-activate-kick;
  users = lib.attrsets.filterAttrs (_: user: user.enable) config.hjem.users;
  accounts = lib.attrsets.mapAttrsToList (_: user: user.user) users;
in
{
  options.system.activationScripts.hjem-activate-kick.text =
    lib.darwin.options.mkDefaultOption lib.types.lines ""
      "Hjem’s hook to restart its user agent after launchd loads the jobs.";

  config = {
    launchd = lib.modules.mkIf (options ? hjem.users) {
      agentUsers = {
        hjem-activate = accounts;
        link-nix-apps = accounts;
      };
      # ndw already installs app bundles from each user's package profile
      agents.link-nix-apps.enable = lib.modules.mkDefault false;
    };

    system.activation.steps = lib.modules.mkIf (hook.text != "") {
      hjem-activate-kick = {
        deps = [ "launchd" ];
        inherit (hook) text;
      };
      extra.deps = [ "hjem-activate-kick" ];
    };
  };
}
