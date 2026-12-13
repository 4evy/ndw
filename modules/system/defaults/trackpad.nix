{ lib, ... }:
let
  inherit (lib) types;
  inherit (lib.darwin.options) mkNullableOption;
  threeState = mkNullableOption (
    lib.types.enum [
      0
      1
      2
    ]
  );
  toggleGesture = mkNullableOption (
    lib.types.enum [
      0
      2
    ]
  );
in

{
  options.system.defaults.trackpad = {
    Clicking = mkNullableOption types.bool "Tap the trackpad to click.";

    Dragging = mkNullableOption types.bool "Tap to start dragging.";

    TrackpadRightClick = mkNullableOption types.bool "Tap or click with two fingers for a secondary click.";

    TrackpadThreeFingerDrag = mkNullableOption types.bool "Drag items with three fingers.";

    ActuationStrength = mkNullableOption (types.enum [
      0
      1
    ]) "Silent clicking (`0` on, `1` off).";

    FirstClickThreshold = threeState "Click pressure (`0` light, `1` medium, `2` firm).";

    SecondClickThreshold = threeState "Force Click pressure (`0` light, `1` medium, `2` firm).";

    TrackpadThreeFingerTapGesture = toggleGesture "Three-finger tap for Look Up and data detectors (`2` on, `0` off).";

    ActuateDetents = mkNullableOption types.bool "Provide haptic feedback when clicking.";

    DragLock = mkNullableOption types.bool "Keep dragging after lifting your finger.";

    ForceSuppressed = mkNullableOption types.bool "Disable Force Click.";

    TrackpadCornerSecondaryClick = threeState "Secondary click corner (`0` off, `1` bottom left, `2` bottom right).";

    TrackpadFourFingerHorizSwipeGesture = toggleGesture "Four-finger swipe between full-screen apps (`2` on, `0` off).";

    TrackpadFourFingerPinchGesture = toggleGesture ''
      Four-finger gestures for Desktop and Launchpad (`2` on, `0`
      off), subject to Dock gesture settings.
    '';

    TrackpadFourFingerVertSwipeGesture = toggleGesture ''
      Four-finger vertical swipes (`2` on, `0` off) when
      three-finger swipes are off.
    '';

    TrackpadMomentumScroll = mkNullableOption types.bool "Keep scrolling after lifting your fingers.";

    TrackpadPinch = mkNullableOption types.bool "Pinch with two fingers to zoom.";

    TrackpadRotate = mkNullableOption types.bool "Rotate with two fingers.";

    TrackpadThreeFingerHorizSwipeGesture = threeState "Three-finger horizontal swipe (`0` off, `1` pages, `2` full-screen apps).";

    TrackpadThreeFingerVertSwipeGesture = toggleGesture ''
      Three-finger vertical swipes for Mission Control and App
      Exposé (`2` on, `0` off).
    '';

    TrackpadTwoFingerDoubleTapGesture = mkNullableOption types.bool "Double-tap with two fingers for Smart Zoom.";

    TrackpadTwoFingerFromRightEdgeSwipeGesture = mkNullableOption (types.enum [
      0
      3
    ]) "Swipe from the right edge for Notification Center (`3` on, `0` off).";
  };
}
