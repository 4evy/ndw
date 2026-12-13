{
  config,
  lib,
  options,
  pkgs,
  ...
}:
let
  inherit (lib.darwin.options) mkDefaultOption;
in
{
  options.programs.zsh = {
    enable = lib.options.mkEnableOption "system-wide Zsh startup files";
    package = lib.options.mkPackageOption pkgs "zsh" { nullable = true; };
    autocd = lib.darwin.options.mkNullableOption lib.types.bool "Change directories by typing a path.";
    cdpath = mkDefaultOption (lib.types.listOf lib.types.str) [ ] "Directories for `cd` to search.";
    dot.dir = lib.darwin.options.mkNullableOption lib.types.str "Directory for each user’s Zsh startup files, with shell variables expanded.";
    shell.aliases = mkDefaultOption (lib.types.attrsOf lib.types.str) { } "Command aliases for Zsh.";
    shell.global.aliases =
      mkDefaultOption (lib.types.attrsOf lib.types.str) { }
        "Global aliases that expand anywhere on the command line.";
    dir.hashes =
      mkDefaultOption (lib.types.attrsOf lib.types.str) { }
        "Directory shortcuts with shell variables expanded at startup.";
    completion = {
      enable = mkDefaultOption lib.types.bool true "Install Zsh completions.";
      init =
        mkDefaultOption lib.types.lines "autoload -U compinit && compinit"
          "Commands that initialize the completion system.";
    };
    enableGlobalCompInit =
      mkDefaultOption lib.types.bool config.programs.zsh.completion.enable
        "Run `compinit` independently of installing completions.";
    enableBashCompletion = lib.options.mkEnableOption "Bash completion support in Zsh";
    default.keymap = lib.darwin.options.mkNullableOption (lib.types.enum [
      "emacs"
      "viins"
      "vicmd"
    ]) "Keymap for the Zsh line editor.";
    session.variables = lib.options.mkOption {
      inherit (options.environment.variables) type;
      default = { };
      description = "Variables to export in Zsh, skipping `null` values.";
    };
    variables = mkDefaultOption (lib.types.addCheck
      (lib.types.attrsOf (lib.types.either lib.types.str (lib.types.listOf lib.types.str)))
      (values: lib.lists.all lib.strings.isValidPosixName (lib.attrsets.attrNames values))
    ) { } "Legacy login variables, with list items joined by colons.";
    local.variables =
      mkDefaultOption (lib.types.attrsOf lib.types.anything) { }
        "Local Zsh scalars, arrays, and associative arrays.";
    set.options =
      mkDefaultOption (lib.types.listOf lib.types.str) [ ]
        "Zsh options to set, with a leading `NO_` to unset an option.";
    site.functions =
      mkDefaultOption (lib.types.attrsOf lib.types.lines) { }
        "Functions to autoload from `fpath`.";
    init.content =
      mkDefaultOption lib.types.lines ""
        "Interactive Zsh commands ordered with `lib.modules.mkOrder`.";
    interactiveShellInit =
      mkDefaultOption lib.types.lines ""
        "Legacy interactive Zsh commands to run after completion starts.";
    promptInit = mkDefaultOption lib.types.lines "" "Legacy prompt setup after `interactiveShellInit`.";
    env.extra = mkDefaultOption lib.types.lines "" "Commands for every Zsh session.";
    profile.extra =
      mkDefaultOption lib.types.lines ""
        "Commands for Zsh login shells before interactive setup.";
    login.extra = mkDefaultOption lib.types.lines "" "Login commands to run after interactive setup.";
    logout.extra = mkDefaultOption lib.types.lines "" "Commands to run when a Zsh login shell exits.";
    zprof.enable = lib.options.mkEnableOption "Zsh initialization profiling";
  };
}
