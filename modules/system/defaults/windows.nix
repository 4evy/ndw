{ lib, ... }:
let
  inherit (lib) types;
  inherit (lib.darwin.options) mkNullableOption;
in

{
  options.system.defaults.WindowManager = {
    GloballyEnabled = mkNullableOption types.bool "Organize windows with Stage Manager.";

    EnableStandardClickToShowDesktop = mkNullableOption types.bool "Reveal the desktop when you click the wallpaper.";

    AutoHide = mkNullableOption types.bool "Hide the strip of recent apps in Stage Manager.";

    # WindowManager's AppWindowGroupingBehavior stores an integer enum
    # Its rawValue initializer accepts 0, 1, and 2
    AppWindowGroupingBehavior =
      mkNullableOption (types.either types.bool (
        types.enum [
          0
          1
          2
        ]
      )) "Stage Manager windows per app (`0` one at a time, `1` all at once)."
      // {
        apply = lib.trivial.mapNullable (
          value: if lib.trivial.isBool value then (if value then 1 else 0) else value
        );
      };

    StandardHideDesktopIcons = mkNullableOption types.bool "Hide desktop icons outside Stage Manager.";

    HideDesktop = mkNullableOption types.bool "Hide desktop items in Stage Manager.";

    EnableTilingByEdgeDrag = mkNullableOption types.bool "Tile windows by dragging them to screen edges.";

    EnableTopTilingByEdgeDrag = mkNullableOption types.bool "Fill the screen by dragging a window to the menu bar.";

    EnableTilingOptionAccelerator = mkNullableOption types.bool "Hold Option while dragging a window to tile it.";

    EnableTiledWindowMargins = mkNullableOption types.bool "Leave margins between tiled windows.";

    TiledWindowSpacing = mkNullableOption types.numbers.nonnegative "Space in points between tiled windows when margins are on.";

    TilingHotzoneDelay = mkNullableOption types.numbers.nonnegative "Seconds to hold a window in a tiling region before it snaps into place.";

    StandardHideWidgets = mkNullableOption types.bool "Hide desktop widgets outside Stage Manager.";

    StageManagerHideWidgets = mkNullableOption types.bool "Hide desktop widgets in Stage Manager.";
  };
}
