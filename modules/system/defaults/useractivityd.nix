{ lib, ... }:
let
  inherit (lib.darwin.options) mkNullableOption;
in
{
  # AirDropHandoffExtension writes both keys for currentUser/currentHost
  options.system.defaults.useractivityd = {
    ActivityAdvertisingAllowed = mkNullableOption lib.types.bool "Offer activities from this Mac to other devices through Handoff.";

    ActivityReceivingAllowed = mkNullableOption lib.types.bool "Accept Handoff activities from other devices.";
  };
}
