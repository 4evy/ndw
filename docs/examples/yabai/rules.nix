{ config, lib, ... }:
let
  inherit (lib) types;
  inherit (lib.options) mkOption;
  cfg = config.my.yabai;
  rule = types.submodule {
    options = {
      label = mkOption {
        type = types.strMatching "[a-zA-Z][a-zA-Z0-9_-]*";
        description = "Unique name for inspecting or applying the rule.";
      };
      app = mkOption {
        type = types.nonEmptyStr;
        description = "Extended regular expression for the application name.";
      };
      title = mkOption {
        type = types.nullOr types.nonEmptyStr;
        default = null;
        description = "Additional pattern for the window title.";
      };
      space = mkOption {
        type = types.nullOr types.nonEmptyStr;
        default = null;
        description = "Destination in my.yabai.spaces.";
      };
      manage = mkOption {
        type = types.nullOr types.bool;
        default = null;
        description = "Tile the window, float it or leave management unchanged.";
      };
    };
  };

  add =
    r:
    [
      "rule"
      "--add"
      "label=${r.label}"
      "app=${r.app}"
    ]
    ++ lib.lists.optional (r.title != null) "title=${r.title}"
    ++ lib.lists.optional (r.space != null) "space=ndw-${r.space}"
    # false floats the window, while null leaves earlier rules in control
    ++ lib.lists.optional (r.manage != null) "manage=${if r.manage then "on" else "off"}";
in
{
  options.my.yabai = {
    rules = mkOption {
      type = types.listOf rule;
      default = [ ];
      description = "Window rules in registration order.";
    };
    applyToExisting = lib.options.mkEnableOption "applying rules to open windows at startup";
  };

  config = lib.modules.mkIf cfg.enable {
    assertions = [
      {
        assertion = lib.lists.allUnique (lib.lists.map (r: r.label) cfg.rules);
        message = "Give each my.yabai rule a different label";
      }
    ]
    # Check destinations after every module has contributed its Spaces
    ++ lib.lists.concatMap (r: [
      {
        assertion = r.space == null || lib.attrsets.hasAttr r.space cfg.spaces;
        message = "Rule ${r.label} must target a name in my.yabai.spaces";
      }
      {
        assertion = r.space != null || r.manage != null;
        message = "Set space or manage for rule ${r.label}";
      }
    ]) cfg.rules;

    my.yabai.messages =
      lib.lists.map add cfg.rules
      # Apply the complete rule list to open windows only on request
      ++ lib.lists.optional (cfg.applyToExisting && cfg.rules != [ ]) [
        "rule"
        "--apply"
      ];
  };
}
