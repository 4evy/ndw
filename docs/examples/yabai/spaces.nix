{
  config,
  lib,
  options,
  ...
}:
let
  inherit (lib) types;
  inherit (lib.options) mkOption;
  cfg = config.my.yabai;
  space = types.submodule {
    options = {
      index = mkOption {
        type = types.ints.positive;
        description = "Mission Control position, starting at 1.";
      };
      layout = mkOption {
        # Reuse the global choices and allow each Space to inherit the layout
        type = types.nullOr options.my.yabai.layout.type;
        default = null;
        description = "Layout override for this Space.";
      };
      windowGap = mkOption {
        # null skips the command, while 0 explicitly removes the gap
        type = types.nullOr types.ints.unsigned;
        default = null;
        description = "Gap override for this Space.";
      };
    };
  };

  messages =
    name: s:
    let
      # Keep names like "next" distinct from yabai's built-in selectors
      label = "ndw-${name}";
      set = key: value: [
        "config"
        "--space"
        label
        key
        (lib.toString value)
      ];
    in
    [
      [
        "space"
        (lib.toString s.index)
        "--label"
        label
      ]
    ]
    ++ lib.lists.optional (s.layout != null) (set "layout" s.layout)
    ++ lib.lists.optional (s.windowGap != null) (set "window_gap" s.windowGap);
in
{
  options.my.yabai.spaces = mkOption {
    type = types.attrsOf space;
    default = { };
    description = "Existing Spaces keyed by a short name.";
  };

  config = lib.modules.mkIf cfg.enable {
    # A type checks one index at a time, so check the merged set here
    assertions = [
      {
        assertion = lib.lists.allUnique (lib.attrsets.mapAttrsToList (_: s: s.index) cfg.spaces);
        message = "Give each my.yabai.spaces entry a different Mission Control index";
      }
    ];

    # yabai resolves Space labels while registering rules
    my.yabai.messages = lib.modules.mkBefore (
      lib.lists.concatLists (lib.attrsets.mapAttrsToList messages cfg.spaces)
    );
  };
}
