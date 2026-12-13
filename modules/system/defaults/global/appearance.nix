{ lib, ... }:
let
  inherit (lib) types;
  inherit (lib.darwin.options) mkNullableOption;
in

{
  options.system.defaults.NSGlobalDomain = {
    AppleFontSmoothing = mkNullableOption (types.enum [
      0
      1
      2
    ]) "Font smoothing level for displays that support it.";

    AppleInterfaceStyle = mkNullableOption (types.enum [ "Dark" ]) ''
      Use Dark appearance after the next login.

      To return to Light, set `null` and run
      `defaults delete -g AppleInterfaceStyle`.
    '';

    AppleIconAppearanceTheme =
      mkNullableOption
        (types.enum [
          "RegularDark"
          "RegularAutomatic"
          "ClearLight"
          "ClearDark"
          "ClearAutomatic"
          "TintedLight"
          "TintedDark"
          "TintedAutomatic"
        ])
        ''
          Icon and widget style after the next login.

          To restore the default, set `null` and run
          `defaults delete -g AppleIconAppearanceTheme`.
        '';

    AppleInterfaceStyleSwitchesAutomatically = mkNullableOption types.bool "Switch between Light and Dark appearance automatically.";

    AppleShowScrollBars = mkNullableOption (types.enum [
      "WhenScrolling"
      "Automatic"
      "Always"
    ]) "When scroll bars appear.";

    AppleScrollerPagingBehavior = mkNullableOption types.bool "Jump to the position you click in a scroll bar.";

    NSTableViewDefaultSizeMode = mkNullableOption (types.enum [
      1
      2
      3
    ]) "Finder sidebar icon size (`1` small, `2` medium, `3` large).";

    NSUseAnimatedFocusRing = mkNullableOption types.bool "Animate the keyboard focus ring.";

    NSScrollAnimationEnabled = mkNullableOption types.bool "Animate scrolling smoothly.";

    NSStatusItemSpacing = mkNullableOption types.int "Space between menu bar status icons." // {
      example = 12;
    };

    NSStatusItemSelectionPadding =
      mkNullableOption types.int "Padding around menu bar status icons."
      // {
        example = 6;
      };

    _HIHideMenuBar = mkNullableOption types.bool "Hide the menu bar automatically.";

    AppleReduceDesktopTinting = mkNullableOption types.bool "Reduce the wallpaper tint in window backgrounds.";
  };

}
