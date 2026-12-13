{
  config,
  lib,
  pkgs,
  functions,
  loginUser,
}:
let
  shell = lib.darwin.shell;
  cfg = config.launchd;
  login = pkgs.callPackage ./run.nix {
    inherit lib functions;
    user = loginUser;
  };
  loginCommand = [
    (lib.meta.getExe' pkgs.coreutils "timeout")
    "--kill-after=5"
    "60"
    (lib.meta.getExe login)
  ];
in
{
  # Background agents need registration outside Aqua's discovery domain
  agents.darwin-login = {
    enable = lib.modules.mkDefault (
      config.system.primary.user != null
      && (
        cfg.environment.variables != { }
        || lib.lists.any (agent: agent.enable && agent.domain == "user" && agent.config.Disabled != true) (
          lib.attrsets.attrValues (lib.attrsets.removeAttrs cfg.agents [ "darwin-login" ])
        )
      )
    );
    load.on.activation = false;
    config = {
      ProgramArguments = loginCommand;
      LimitLoadToSessionType = [
        "Aqua"
        "StandardIO"
      ];
      RunAtLoad = true;
      KeepAlive.SuccessfulExit = false;
      ThrottleInterval = 30;
    };
  };
  daemons.darwin-user = {
    enable = lib.modules.mkDefault (cfg.agents.darwin-login.enable or false);
    load.on.activation = false;
    # Enter the user's bootstrap and identity before touching user state
    script = "exec ${shell.asUser loginUser loginCommand}";
    config = {
      RunAtLoad = true;
      KeepAlive.SuccessfulExit = false;
      ThrottleInterval = 30;
      StandardOutPath = "/var/log/darwin-user-activation.log";
      StandardErrorPath = "/var/log/darwin-user-activation.log";
    };
  };
}
