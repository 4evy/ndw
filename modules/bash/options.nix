{
  lib,
  options,
  pkgs,
  ...
}:
let
  inherit (lib.darwin.options) mkDefaultOption;
in
{
  options.programs.bash = {
    enable = lib.options.mkEnableOption "system-wide Bash startup files";
    package = lib.options.mkPackageOption pkgs "bash" {
      default = "bashInteractive";
      nullable = true;
    };
    completion.enable = mkDefaultOption lib.types.bool true "Load Bash completions.";
    completion.package = lib.options.mkPackageOption pkgs "bash-completion" { };
    interactiveShellInit =
      mkDefaultOption lib.types.lines ""
        "Legacy Bash commands to run before completion starts.";
    history = {
      size =
        mkDefaultOption (lib.types.nullOr lib.types.int) 10000
          "Maximum history lines to keep in memory.";
      file.path = lib.darwin.options.mkNullableOption lib.types.str "History file path with shell variables expanded at startup.";
      file.size =
        mkDefaultOption (lib.types.nullOr lib.types.int) 100000
          "Maximum lines to save in the Bash history file.";
      control = mkDefaultOption (lib.types.listOf (
        lib.types.enum [
          "erasedups"
          "ignoredups"
          "ignorespace"
          "ignoreboth"
        ]
      )) [ ] "`HISTCONTROL` flags that filter Bash history.";
      ignore =
        mkDefaultOption (lib.types.listOf lib.types.str) [ ]
          "Command patterns to exclude from Bash history.";
    };
    shell.options = mkDefaultOption (lib.types.listOf lib.types.str) [
      "histappend"
      "extglob"
      "globstar"
      "checkjobs"
    ] "Bash options to set, with a leading `-` to unset an option.";
    shell.aliases = mkDefaultOption (lib.types.attrsOf lib.types.str) { } "Command aliases for Bash.";
    session.variables = lib.options.mkOption {
      inherit (options.environment.variables) type;
      default = { };
      description = "Variables to export in Bash, skipping `null` values.";
    };
    profile.extra = mkDefaultOption lib.types.lines "" "Commands for Bash login shells.";
    init.extra = mkDefaultOption lib.types.lines "" "Commands for interactive Bash sessions.";
    bashrc.extra =
      mkDefaultOption lib.types.lines ""
        "Commands for every shell that reads `/etc/bashrc`.";
    logout.extra =
      mkDefaultOption lib.types.lines ""
        "Commands for the packaged Bash when a login shell exits.";
  };
}
