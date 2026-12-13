{ lib, ... }:
let
  inherit (lib) types;
  inherit (lib.darwin.options) mkNullableOption;
in

{
  options.system.defaults.universalaccess = {
    # UniversalAccessCore's getters use the typed UAPreferences accessors
    # The key constants resolve through libUAPreferences to this domain
    contrast = mkNullableOption (types.numbers.between 0 1) "Display contrast from `0` (normal) to `1` (maximum).";

    hoverTextEnabled = mkNullableOption types.bool "Hold the activation key to enlarge text under the pointer.";

    hoverTextIsAlwaysOn = mkNullableOption types.bool "Keep Hover Text active after releasing the activation key.";

    hoverTextFontSize = mkNullableOption types.numbers.positive "Hover Text size in points.";

    hoverTextHighlightCurrentElement = mkNullableOption types.bool "Highlight the item shown in Hover Text.";

    hoverTextNavigateLinesWithinWindow = mkNullableOption types.bool "Navigate between lines in the Hover Text window.";

    hoverTypingEnabled = mkNullableOption types.bool "Enlarge text as you type with Hover Typing.";

    hoverTypingFontSize = mkNullableOption types.numbers.positive "Hover Typing text size in points.";

    stickyKeyBeepOnModifier = mkNullableOption types.bool "Play a sound when Sticky Keys sets a modifier.";

    stickyKeyShowWindow = mkNullableOption types.bool "Show active Sticky Keys modifiers on screen.";

    slowKeyBeepOn = mkNullableOption types.bool "Play a sound when Slow Keys accepts a keypress.";

    slowKeyDelay = mkNullableOption types.ints.positive "Milliseconds to hold a key before Slow Keys accepts it.";

    closeViewHotkeysEnabled = mkNullableOption types.bool "Control zoom with keyboard shortcuts.";

    closeViewTrackpadGestureZoomEnabled = mkNullableOption types.bool "Zoom with a trackpad gesture.";

    closeViewSmoothImages = mkNullableOption types.bool "Smooth images while zoomed in.";

    closeViewFlashScreenOnNotificationEnabled = mkNullableOption types.bool "Flash the screen for notifications while zoomed in.";

    closeViewTemporaryDetachEnabled = mkNullableOption types.bool "Use a shortcut to temporarily detach zoom from the pointer.";

    closeViewFullscreenPoroEnabled = mkNullableOption types.bool "Toggle full-screen zoom temporarily with a keyboard shortcut.";

    closeViewShowPreview_v2 = mkNullableOption types.bool "Outline the zoom area while zoomed out.";

    keyboardAccessEnabled = mkNullableOption types.bool "Navigate controls with Full Keyboard Access.";

    keyboardAccessFocusRingTimeoutEnabled = mkNullableOption types.bool "Hide the Full Keyboard Access focus ring after inactivity.";

    keyboardAccessFocusRingTimeout = mkNullableOption types.numbers.nonnegative "Idle seconds before the focus ring hides automatically.";

    keyboardAccessLargeFocusRingEnabled = mkNullableOption types.bool "Enlarge the Full Keyboard Access focus ring.";

    keyboardAccessFocusRingHighContrastEnabled = mkNullableOption types.bool "Increase the contrast of the Full Keyboard Access focus ring.";

    mouseDriverCursorSize =
      mkNullableOption types.float "Pointer size from `1` (normal) to `4` (maximum)."
      // {
        example = 1.5;
      };

    reduceMotion = mkNullableOption types.bool "Reduce motion when opening apps and switching screens.";

    reduceTransparency = mkNullableOption types.bool "Reduce transparency in menus and other interface elements.";

    closeViewScrollWheelToggle = mkNullableOption types.bool "Hold Control and scroll to zoom.";

    closeViewZoomFollowsFocus = mkNullableOption types.bool "Follow keyboard focus while zoomed in with `closeViewScrollWheelToggle`.";
  };
}
