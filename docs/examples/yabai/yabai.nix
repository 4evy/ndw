{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.yabai;
  # Use the same executable in the agent and the script, regardless of PATH
  yabai = lib.meta.getExe cfg.package;

  # Quote each argument separately so a pattern like ^System Settings$
  # reaches yabai as one argument
  message =
    args:
    lib.strings.escapeShellArgs (
      [
        yabai
        "-m"
      ]
      ++ args
    );
  # Set defaults first, then apply overrides before running startup hooks
  yabairc = pkgs.writeShellScript "yabairc" ''
    set -e
    exec 2>>"$HOME/Library/Logs/yabairc.log"
    trap 'echo "yabairc failed at line $LINENO" >&2' ERR
    ${yabai} -m config layout ${cfg.layout}
    ${yabai} -m config window_gap ${lib.toString cfg.windowGap}
    ${lib.strings.concatMapStringsSep "\n" message cfg.messages}
    ${lib.strings.concatMapStringsSep "\n" (
      p: lib.strings.escapeShellArg (lib.meta.getExe p)
    ) cfg.startupPrograms}
  '';
in
{
  options.my.yabai = {
    enable = lib.options.mkEnableOption "yabai window management";
    package = lib.options.mkPackageOption pkgs "yabai" { };

    layout = lib.options.mkOption {
      type = lib.types.enum [
        "bsp"
        "stack"
        "float"
      ];
      default = "bsp";
      description = "Default window layout for each Space.";
    };

    windowGap = lib.options.mkOption {
      # Zero removes the gap, so a positive integer would be too restrictive
      type = lib.types.ints.unsigned;
      default = 8;
      description = "Gap between tiled windows.";
    };

    messages = lib.options.mkOption {
      type = lib.types.listOf (lib.types.nonEmptyListOf lib.types.str);
      default = [ ];
      description = "Argument lists to send with yabai -m after the defaults.";
    };

    startupPrograms = lib.options.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      description = "Programs to run once after sending all messages.";
    };
  };

  config = lib.modules.mkIf cfg.enable {
    environment.system.packages = [ cfg.package ];

    # yabai needs the primary user's graphical session
    launchd.agents.yabai.config = {
      # Changing a setting changes the script path, so ndw reloads the job
      ProgramArguments = [
        yabai
        "--config"
        "${yabairc}"
      ];
      RunAtLoad = true;
      # Retry crashes and errors, but respect a clean shutdown
      KeepAlive = {
        SuccessfulExit = false;
        Crashed = true;
      };
    };
  };
}
