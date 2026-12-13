{ lib, ... }:
let
  inherit (lib) types;
  inherit (lib.darwin.options) mkNullableOption;
in

{
  options.system.defaults.NSGlobalDomain = {
    # KeyboardSettings writes Boolean objects in NSGlobalDomain for these keys
    NSSmartReplyEnabled = mkNullableOption types.bool "Suggest quick replies in supported apps.";

    NSVisualBidiSelectionEnabled = mkNullableOption types.bool "Select bidirectional text in the order it appears on screen.";

    AppleKeyboardUIMode =
      mkNullableOption
        (types.enum [
          0
          2
          3
        ])
        ''
          Keyboard navigation mode (`0` off, `2` on, `3` on for older
          macOS releases).
        '';

    ApplePressAndHoldEnabled = mkNullableOption types.bool "Show character variants when you hold down a key.";

    NSAutomaticCapitalizationEnabled = mkNullableOption types.bool "Capitalize words automatically.";

    NSAutomaticInlinePredictionEnabled = mkNullableOption types.bool "Suggest text as you type.";

    NSAutomaticDashSubstitutionEnabled = mkNullableOption types.bool "Replace repeated hyphens with typographic dashes.";

    NSAutomaticPeriodSubstitutionEnabled = mkNullableOption types.bool "Insert a period when you press the space bar twice.";

    NSAutomaticQuoteSubstitutionEnabled = mkNullableOption types.bool "Replace straight quotes with typographic quotes.";

    NSAutomaticSpellingCorrectionEnabled = mkNullableOption types.bool "Correct spelling as you type.";

    NSTextShowsControlCharacters = mkNullableOption types.bool "Show ASCII control characters in caret notation.";

    InitialKeyRepeat = mkNullableOption types.int "Delay before a held key starts repeating, in 15 ms steps.";

    KeyRepeat = mkNullableOption types.int "Interval between key repeats, in 15 ms steps.";

    "com.apple.keyboard.fnState" =
      mkNullableOption types.bool "Use the top row as standard function keys.";
  };

}
