{
  lib,
  config,
  runtime,
  daemonConfig,
}:
let
  inherit (runtime) nixd nixBin initArguments;
  limits = {
    NumberOfFiles = 1048576;
    NumberOfProcesses = 1048576;
    Stack = 67108864;
  };
in
# Installer plists match nix-installer’s standard macOS jobs in v3.25.0
# Compare plist values so XML formatting changes do not block adoption
{
  determinate-daemon = {
    enable = true;
    known.sources = [ ./installer/daemon.plist ];
    on.remove.restore = ./installer/daemon.plist;
    restart.triggers = [ config.environment.files."nix/nix.custom.conf".source ];
    config = {
      Label = "systems.determinate.nix-daemon";
      ProgramArguments = [
        nixd
        "--nix-bin"
        nixBin
        "--config-file"
        (lib.toString daemonConfig)
        "daemon"
      ];
      RunAtLoad = true;
      StandardErrorPath = "/var/log/determinate-nix-daemon.log";
      StandardOutPath = "/var/log/determinate-nix-daemon.log";
      SoftResourceLimits = limits;
      HardResourceLimits = limits;
      Sockets =
        lib.attrsets.mapAttrs
          (_: path: {
            SockFamily = "Unix";
            SockPassive = true;
            SockPathName = path;
          })
          {
            "nix-daemon.socket" = "/var/run/nix-daemon.socket";
            "determinate-nixd.socket" = "/var/run/determinate-nixd.socket";
          };
    };
  };
  determinate-store = {
    enable = true;
    known.sources = [ ./installer/store.plist ];
    on.remove.restore = ./installer/store.plist;
    wait.for.store = false;
    launcher.enable = false;
    # Run init explicitly during activation, then defer this job to boot
    load.on.activation = false;
    config = {
      Label = "systems.determinate.nix-store";
      ProgramArguments = initArguments;
      RunAtLoad = true;
      StandardErrorPath = "/var/log/determinate-nix-init.log";
      StandardOutPath = "/var/log/determinate-nix-init.log";
    };
  };
  determinate-hook = {
    enable = true;
    known.sources = [ ./installer/hook.plist ];
    on.remove.restore = ./installer/hook.plist;
    wait.for.store = false;
    launcher.enable = false;
    config = {
      Label = "systems.determinate.nix-installer.nix-hook";
      ProgramArguments = [ "/usr/bin/true" ];
      RunAtLoad = true;
    };
  };
}
