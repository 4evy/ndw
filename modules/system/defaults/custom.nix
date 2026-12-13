{ lib, pkgs, ... }:

let
  inherit (lib) types;
  inherit (lib.darwin.options) mkDefaultOption;
  valueType = (pkgs.formats.plist { }).type // {
    description = "plist value";
  };
  defaultsType = types.attrsOf (types.attrsOf valueType);
  example = {
    "NSGlobalDomain" = {
      "TISRomanSwitchState" = 1;
    };
    "com.apple.Safari" = {
      "com.apple.Safari.ContentPageGroupIdentifier.WebKit2DeveloperExtrasEnabled" = true;
    };
  };
in
{
  options.system.defaults = {
    CustomUserPreferences =
      mkDefaultOption defaultsType { } "Preferences for the primary user by domain and key."
      // {
        inherit example;
      };

    CustomSystemPreferences =
      mkDefaultOption defaultsType { } "System-wide preferences by domain and key."
      // {
        inherit example;
      };

    CustomUserPreferencesByHost =
      mkDefaultOption defaultsType { } "Preferences for the primary user on this Mac, by domain and key."
      // {
        example = {
          "com.apple.Spotlight".MenuItemHidden = true;
          "NSGlobalDomain"."com.apple.keyboard.modifiermapping.1118-1957-0" = [
            {
              HIDKeyboardModifierMappingSrc = 30064771298;
              HIDKeyboardModifierMappingDst = 30064771299;
            }
          ];
        };
      };
  };
}
