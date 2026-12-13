{
  evaluate,
  throws,
  rejects,
}:
{
  networkName =
    (evaluate {
      networking = {
        hostName = "mac";
        domain = "example.test";
      };
    }).config.networking.fqdn == "mac.example.test";
  invalidService =
    throws
      (evaluate {
        networking.knownNetworkServices = [ "*Wi-Fi" ];
      }).config.networking.knownNetworkServices;
  invalidDNS =
    throws
      (evaluate {
        networking.dns = [ "eMpTy" ];
      }).config.networking.dns;
  missingDomain = throws (evaluate { networking.hostName = "mac"; }).config.networking.fqdn;
  firewallRules = rejects {
    networking.applicationFirewall = {
      allowedApplications = [ "/tmp/test" ];
      blockedApplications = [ "/tmp/test" ];
    };
  } "either networking";
  firewallConflict = rejects {
    networking.applicationFirewall.enable = true;
    system.settings.applications.systemSettings.network.firewall.firewall = false;
  } "either system.settings";
}
