{ config, lib, ... }:
{
  # Every Mac that imports this file gets the switch, off by default
  options.my.shortcuts.enable = lib.options.mkEnableOption "shell shortcuts";

  # Only Macs that turn it on get the aliases
  config = lib.modules.mkIf config.my.shortcuts.enable {
    environment.shell.aliases = {
      ll = "ls -lah";
      up = "cd ..";
    };
  };
}
