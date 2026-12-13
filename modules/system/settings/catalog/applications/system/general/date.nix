{ settingsLib, ... }:
let
  page = (settingsLib.systemPage "General" "com.apple.settings.general").navigate "Date & Time" open;
  inherit (page) setting toggle;

  inherit (settingsLib)
    boolKeys
    inverted
    bool
    global
    system
    file
    text
    onlyWhen
    ;

  open = [ "com.apple.systempreferences.general.dateAndTime" ];

  inherit (settingsLib.live) systemsetup;
  option = name: "applications.systemSettings.general.dateAndTime.${name}";
in
{
  "24HourTime" = toggle {
    ui = "24-hour time";
    storage = {
      force24 = global "AppleICUForce24HourTime";
      force12 = global "AppleICUForce12HourTime";
    };
    value = boolKeys {
      force24 = bool;
      force12 = inverted bool;
    };
    control = "AXCheckBox:24-hour time";
  };

  # timed keeps this in /var/db/timed, readable only by root
  setTimeAndDateAutomatically = toggle {
    ui = "Set time and date automatically";
    storage = system "com.apple.timed" "TMAutomaticTimeOnlyEnabled";
    apply = systemsetup "usingnetworktime";
  };

  source = setting {
    ui = "Source";
    description = "Network time server hostname.";
    storage = file "/etc/ntp.conf";
    value = text;
    apply = systemsetup "networktimeserver";
    reads.command = "/usr/bin/awk '/^server / { print $2; exit }' /etc/ntp.conf";
    relations = [
      (onlyWhen (option "setTimeAndDateAutomatically") (
        enabled: enabled
      ) "network time requires automatic date and time")
    ];
  };

  setTimeZoneAutomaticallyUsingYourCurrentLocation = toggle {
    ui = "Set time zone automatically using your current location";
    storage = system "com.apple.timezone.auto" "Active";
  };

  timeZone = setting {
    ui = "Time zone";
    description = "Time zone from `systemsetup -listtimezones`.";
    storage = file "/etc/localtime";
    value = text;
    apply = systemsetup "timezone";
    reads.command = "/usr/bin/readlink /etc/localtime | /usr/bin/sed 's|.*/zoneinfo/||'";
    relations = [
      (onlyWhen (option "setTimeZoneAutomaticallyUsingYourCurrentLocation") (
        enabled: !enabled
      ) "automatic time zones follow your location")
    ];
  };
}
