{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) types;
  inherit (lib.options) mkOption;
  cfg = config.my.yabai;
  hook = types.submodule {
    options = {
      events = mkOption {
        type = types.nonEmptyListOf (
          types.enum [
            "space_changed"
            "display_added"
            "display_removed"
            "display_changed"
            "system_woke"
          ]
        );
        description = "Events that run this hook.";
      };
      runAtStart = lib.options.mkEnableOption "also running the hook after registration";
      runtimeInputs = mkOption {
        type = types.listOf types.package;
        default = [ ];
        description = "Tools available to the hook alongside yabai.";
      };
      text = mkOption {
        type = types.lines;
        description = "Bash commands to run for each event.";
      };
    };
  };

  # Build one script per hook with its own tools on PATH
  programs = lib.attrsets.mapAttrs (
    _: h:
    pkgs.writeShellApplication {
      name = "yabai-hook";
      runtimeInputs = [ cfg.package ] ++ h.runtimeInputs;
      inherit (h) text;
    }
  ) cfg.hooks;

  # Reusing a label replaces the old signal, so include the event name
  register =
    name: h:
    lib.lists.map (event: [
      "signal"
      "--add"
      "label=${name}:${event}"
      "event=${event}"
      "action=${lib.meta.getExe programs.${name}}"
    ]) (lib.lists.unique h.events);
in
{
  options.my.yabai.hooks = mkOption {
    type = types.attrsOf hook;
    default = { };
    description = "Named programs that respond to yabai events.";
  };

  config = lib.modules.mkIf cfg.enable {
    # Register signals after the rules so hooks see the configured desktop
    my.yabai.messages = lib.modules.mkAfter (
      lib.lists.concatLists (lib.attrsets.mapAttrsToList register cfg.hooks)
    );
    my.yabai.startupPrograms = lib.attrsets.mapAttrsToList (name: _: programs.${name}) (
      lib.attrsets.filterAttrs (_: h: h.runAtStart) cfg.hooks
    );
  };
}
