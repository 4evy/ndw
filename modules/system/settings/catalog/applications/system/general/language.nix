{ lib, settingsLib, ... }:
# System Settings deletes a key when the choice matches the region's
# default. these options always write it so the result doesn't depend on
# the region
let
  page = (settingsLib.systemPage "General" "com.apple.settings.general").navigate "Language & Region" open;
  inherit (page) setting select checkbox;

  inherit (settingsLib)
    global
    text
    strings
    enum
    ops
    ;

  open = [ "com.apple.systempreferences.general.languageAndRegion" ];

  dictionaries = lib.attrsets.mapAttrs (_: dictionary: { value = dictionary; });

  # System Settings stores U+202F NARROW NO-BREAK SPACE for a space group
  # separator. labels here use a plain space
  space = " ";

  # cfprefsd puts a sandboxed app's preferences in its container
  appLanguages =
    id: languages:
    let
      key = settingsLib.user id "AppleLanguages";
    in
    if languages == [ ] then ops.delete key else ops.write key languages;

  numberSymbols = decimal: group: {
    "0" = decimal;
    "1" = group;
    "10" = decimal;
    "17" = group;
  };
in
{
  preferredLanguages = setting {
    ui = "Preferred Languages";
    description = "Language tags in order of preference, starting with the primary language.";
    storage = global "AppleLanguages";
    value = strings;
  };

  region = setting {
    ui = "Region";
    description = ''
      Locale with optional region or calendar overrides, such as
      `en_NL@calendar=japanese`.
    '';
    storage = global "AppleLocale";
    value = text;
  };

  temperature = setting {
    ui = "Temperature";
    storage = global "AppleTemperatureUnit";
    value = enum {
      "Celsius (°C)" = "Celsius";
      "Fahrenheit (°F)" = "Fahrenheit";
    };
    verify = {
      expect = {
        "Celsius (°C)" = {
          "AXRadioButton:Celsius (°C) + Temperature" = 1;
        };
        "Fahrenheit (°F)" = {
          "AXRadioButton:Fahrenheit (°F) + Temperature" = 1;
        };
      };
    };
  };

  measurementSystem = setting {
    ui = "Measurement system";
    storage = {
      units = global "AppleMeasurementUnits";
      metric = global "AppleMetricUnits";
    };
    value = enum {
      Metric = {
        units = "Centimeters";
        metric = true;
      };
      US = {
        units = "Inches";
        metric = false;
      };
      UK = {
        units = "Inches";
        metric = true;
      };
    };
    verify = {
      expect = lib.attrsets.genAttrs [ "Metric" "US" "UK" ] (system: {
        "AXRadioButton:${system} + Measurement system" = 1;
      });
    };
  };

  firstDayOfWeek = select {
    ui = "First day of week";
    storage = global "AppleFirstWeekday";
    value = enum (
      dictionaries (
        lib.attrsets.listToAttrs (
          lib.lists.imap1 (number: day: lib.attrsets.nameValuePair day { gregorian = number; }) [
            "Sunday"
            "Monday"
            "Tuesday"
            "Wednesday"
            "Thursday"
            "Friday"
            "Saturday"
          ]
        )
      )
    );
    control = "AXPopUpButton:first-weekday";
    choices = [
      "Monday"
      "Sunday"
    ];
  };

  dateFormat = select {
    ui = "Date format";
    storage = global "AppleICUDateFormatStrings";
    value = enum (
      dictionaries (
        lib.attrsets.mapAttrs (_: pattern: { "1" = pattern; }) {
          "19/08/2026" = "dd/MM/y";
          "8/19/26" = "M/d/yy";
          "19/8/26" = "d/M/yy";
          "8/19/2026" = "M/d/y";
          "19.08.2026" = "dd.MM.y";
          "19-08-2026" = "dd-MM-y";
          "2026/8/19" = "y/M/d";
          "2026.08.19" = "y.MM.dd";
          "2026-08-19" = "y-MM-dd";
        }
      )
    );
    control = "AXPopUpButton:date-format";
    choices = [
      "19/08/2026"
      "2026-08-19"
    ];
  };

  numberFormat = select {
    ui = "Number format";
    storage = global "AppleICUNumberSymbols";
    value = enum (dictionaries {
      "1,234,567.89" = numberSymbols "." ",";
      "1.234.567,89" = numberSymbols "," ".";
      "1 234 567.89" = numberSymbols "." space;
      "1 234 567,89" = numberSymbols "," space;
    });
    control = "AXPopUpButton:number-format";
    choices = [
      "1,234,567.89"
      "1.234.567,89"
    ];
  };

  liveText = checkbox "Live Text" (global "AppleLiveTextEnabled") "AXCheckBox:live-text";

  applications = setting {
    ui = "Applications";
    description = ''
      Preferred languages by app bundle ID, with `[]` restoring
      the system languages for that app.
    '';
    storage = global "AppleLanguages" // {
      domain = "~/Library/Preferences/<application>";
    };
    value = {
      kind = "applications";
      type = lib.types.attrsOf (lib.types.listOf lib.types.str);
      choices = [ ];
      examples = [ { "com.example.app" = [ "nl" ]; } ];
      encode = _: apps: lib.attrsets.mapAttrsToList appLanguages apps;
      fromName = lib.strings.fromJSON;
    };
    canUnset = false;
    # system services keep copies of the global list, which Language & Region
    # doesn't show
    reads.command = ''
      printf '{'
      separator=
      /usr/bin/grep -l --null -- AppleLanguages ~/Library/Preferences/*.plist \
        ~/Library/Containers/*/Data/Library/Preferences/*.plist 2>/dev/null |
      while IFS= read -r -d "" file; do
        id=''${file##*/}
        id=''${id%.plist}
        case "$id" in .*|-*|*[!a-zA-Z0-9._-]*) continue ;; esac
        case "$file" in
          */Containers/"$id"/Data/Library/Preferences/*) ;;
          */Containers/*) continue ;;
        esac
        languages=$(/usr/bin/plutil -extract AppleLanguages json -expect array -o - -- "$file" 2>/dev/null) || continue
        /usr/bin/mdfind "kMDItemCFBundleIdentifier == '$id'" | /usr/bin/grep -q '\.app$' || continue
        printf '%s"%s":%s' "$separator" "$id" "$languages"; separator=,
      done
      printf '}'
    '';
  };
}
