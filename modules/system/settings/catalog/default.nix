{ lib, settingsLib }:
{
  applications = import ./applications { inherit lib settingsLib; };
}
