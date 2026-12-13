{ lib, ... }:
let
  inherit (lib) types;
  inherit (lib.darwin.options) mkNullableOption;
in

{
  options.system.defaults.NSGlobalDomain = {
    CGDisableCursorLocationMagnification = mkNullableOption types.bool "Keep the pointer at its normal size when you shake the mouse.";

    # MouseExtension's acceleration switch stores _UseLinearAccelerationKey
    # MachineSettings resolves that constant to com.apple.mouse.linear
    "com.apple.mouse.linear" =
      mkNullableOption types.bool "Disable pointer acceleration for linear mouse tracking.";

    AppleEnableMouseSwipeNavigateWithScrolls = mkNullableOption types.bool "Navigate back and forward with a two-finger horizontal swipe.";

    AppleEnableSwipeNavigateWithScrolls = mkNullableOption types.bool "Navigate back and forward with a two-finger horizontal swipe.";

    "com.apple.mouse.tapBehavior" = mkNullableOption (types.enum [
      1
    ]) "Trackpad tap mode, with `1` for tap to click.";

    "com.apple.trackpad.enableSecondaryClick" =
      mkNullableOption types.bool "Allow secondary clicks on the trackpad.";

    "com.apple.trackpad.trackpadCornerClickBehavior" = mkNullableOption (types.enum [
      1
    ]) "Trackpad corner click mode, with `1` for a secondary click.";

    "com.apple.trackpad.scaling" =
      mkNullableOption types.float "Trackpad tracking speed from `0` to `3`.";

    "com.apple.trackpad.forceClick" = mkNullableOption types.bool "Enable Force Click on the trackpad.";

    "com.apple.springing.enabled" =
      mkNullableOption types.bool "Open folders when you drag an item over them.";

    "com.apple.springing.delay" =
      mkNullableOption types.float "Seconds to hover over a folder before it opens during a drag."
      // {
        example = 1.0;
      };

    "com.apple.swipescrolldirection" =
      mkNullableOption types.bool "Scroll in the direction your fingers move.";
  };

}
