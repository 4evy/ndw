{ lib, ... }:
let
  inherit (lib.darwin.options) mkNullableOption;
  # macOS stores the selected value as its index in this list
  choices = [
    "System Setting"
    "Sunday"
    "Monday"
    "Tuesday"
    "Wednesday"
    "Thursday"
    "Friday"
    "Saturday"
  ];
in

{
  options.system.defaults.iCal = {
    "first day of week" =
      mkNullableOption (lib.types.enum choices) "First day of the week, with `System Setting` following Language & Region."
      // {
        apply = lib.trivial.mapNullable (key: lib.lists.findFirstIndex (value: value == key) null choices);
      };

    CalendarSidebarShown = mkNullableOption lib.types.bool "Show the calendar list after you restart Calendar.";

    "TimeZone support enabled" =
      mkNullableOption lib.types.bool "Allow events in different time zones.";
  };
}
