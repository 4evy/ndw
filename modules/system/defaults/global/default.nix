{ lib, ... }:
let
  inherit (lib) types;
  inherit (lib.darwin.options) mkNullableOption;
in

{
  imports = [
    ./appearance.nix
    ./keyboard.nix
    ./pointer.nix
    ./preferences.nix
  ];

  options.system.defaults.NSGlobalDomain = {
    # DesktopSettings reads these from the current user's global domain
    # The double-click action is stored as one of the four strings below
    AppleActionOnDoubleClick =
      mkNullableOption
        (types.enum [
          "Minimize"
          "Maximize"
          "Fill"
          "None"
        ])
        ''
          Action when you double-click a title bar, with `Maximize`
          for zoom and `Fill` for the entire desktop.
        '';

    NSQuitAlwaysKeepsWindows = mkNullableOption types.bool "Restore open windows when you reopen an app.";

    NSCloseAlwaysConfirmsChanges = mkNullableOption types.bool "Ask before saving changes when closing a document.";

    AppleShowAllFiles = mkNullableOption types.bool "Show hidden files in Finder.";

    AppleShowAllExtensions = mkNullableOption types.bool "Show filename extensions in Finder.";

    AppleSpacesSwitchOnActivate = mkNullableOption types.bool "Switch to a Space with an open window when you activate an app.";

    NSAutomaticWindowAnimationsEnabled = mkNullableOption types.bool "Animate windows and popovers as they open and close.";

    NSDisableAutomaticTermination = mkNullableOption types.bool "Keep macOS from quitting inactive apps automatically.";

    NSDocumentSaveNewDocumentsToCloud = mkNullableOption types.bool "Save new documents to iCloud by default.";

    AppleWindowTabbingMode = mkNullableOption (types.enum [
      "manual"
      "always"
      "fullscreen"
    ]) "When to open documents in tabs.";

    NSNavPanelExpandedStateForSaveMode = mkNullableOption types.bool "Open the Save dialog in expanded view.";

    NSNavPanelExpandedStateForSaveMode2 = mkNullableOption types.bool "Open the Save dialog in expanded view.";

    NSWindowResizeTime =
      mkNullableOption types.float "Duration of window resize animations in seconds."
      // {
        example = 0.20;
      };

    NSWindowShouldDragOnGesture = mkNullableOption types.bool "Allow dragging a window from anywhere inside it.";

    PMPrintingExpandedStateForPrint = mkNullableOption types.bool "Open the Print dialog in expanded view.";

    PMPrintingExpandedStateForPrint2 = mkNullableOption types.bool "Open the Print dialog in expanded view.";

    "com.apple.sound.beep.volume" =
      mkNullableOption types.float "Alert volume from `0` (muted) to `1` (maximum) on a nonlinear scale.";

    "com.apple.sound.beep.feedback" =
      mkNullableOption types.int "Play feedback when the volume changes (`1` on, `0` off).";

    AppleMeasurementUnits = mkNullableOption (types.enum [
      "Centimeters"
      "Inches"
    ]) "Unit of length for measurements.";

    AppleMetricUnits = mkNullableOption (types.enum [
      0
      1
    ]) "Use metric units.";

    AppleTemperatureUnit = mkNullableOption (types.enum [
      "Celsius"
      "Fahrenheit"
    ]) "Unit for displaying temperatures.";

    AppleICUForce24HourTime = mkNullableOption types.bool "Use a 24-hour clock.";
  };

}
