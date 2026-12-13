{
  lib,
  evaluate,
  rejects,
}:
let
  # Model the external options consumed by the integrations
  home = { lib, ... }: {
    options = {
      home-manager.users = lib.mkOption { type = lib.types.attrs; };
      home-manager.sharedModules = lib.mkOption { type = lib.types.listOf lib.types.raw; };
      home-manager.useUserPackages = lib.mkOption { default = true; };
      hjem.users = lib.mkOption { type = lib.types.attrs; };
    };
  };
  withHome = {
    imports = [ home ];
    system.primary.user = "alice";
    hjem.users = {
      a = {
        enable = true;
        user = "alice";
      };
      b = {
        enable = false;
        user = "bob";
      };
    };
    home-manager.users.alice = {
      home = {
        username = "alice";
        homeDirectory = "/Users/alice";
        uid = 501;
      };
      launchd.agents.example = {
        enable = true;
        config.Label = "org.test.AGENT";
      };
    };
  };
  integrated = (evaluate withHome).config;
in
{
  invalidProgram = rejects {
    launchd.daemons.bad.config.Program = "relative";
  } "command and launcher";
  disabledLauncher = rejects {
    launchd.daemons.bad = {
      launcher.enable = false;
      script = "true";
    };
  } "command and launcher";
  launchdLabels = rejects {
    launchd.daemons = {
      example.command = "true";
      other = {
        command = "true";
        config.Label = "ORG.NIXOS.EXAMPLE";
      };
    };
  } "unique launchd labels";
  agentOwner = rejects { launchd.agents.example.command = "true"; } "primary.user";
  agentConflict = rejects (
    withHome
    // {
      launchd.agents.example = {
        command = "true";
        config.Label = "org.test.agent";
      };
    }
  ) "both install";
  homeSession =
    integrated.environment.variables.__NIX_DARWIN_SET_ENVIRONMENT_DONE == "1"
    && !(builtins.head integrated.home-manager.sharedModules).targets.darwin.copyApps.enable.content
    && lib.hasInfix "unexpected UID" integrated.system.activation.checks;
  hjemAccounts =
    integrated.launchd.agentUsers.hjem-activate == [ "alice" ]
    && !integrated.launchd.agents.link-nix-apps.enable;
}
