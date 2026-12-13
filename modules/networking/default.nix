{
  config,
  lib,
  ...
}:

let
  inherit (lib) types;
  inherit (lib.modules) mkIf;
  inherit (lib.options) literalExpression mkOption;
  inherit (lib.strings) concatMapStringsSep escapeShellArg optionalString;
  inherit (lib.darwin.options) mkDefaultOption mkNullableOption;
  cfg = config.networking;

  hostnameRegEx = ''^(([a-zA-Z0-9]|[a-zA-Z0-9][a-zA-Z0-9\-]*[a-zA-Z0-9])\.)*([A-Za-z0-9]|[A-Za-z0-9][A-Za-z0-9\-]*[A-Za-z0-9])$'';

  # networksetup uses a line per service and reserves * for disabled ones
  operand = types.addCheck types.nonEmptyStr (
    value: lib.strings.match "[^-[:cntrl:]][^[:cntrl:]]*" value != null
  );
  serviceName = types.addCheck operand (value: !lib.strings.hasPrefix "*" value);
  dnsValue = types.addCheck operand (value: lib.strings.toLower value != "empty");
  orEmpty = values: if values == [ ] then [ "Empty" ] else values;
  networksetup =
    flag: service: args:
    lib.strings.escapeShellArgs (
      [
        "/usr/sbin/networksetup"
        flag
        service
      ]
      ++ args
    );

  # Rewriting an unchanged name makes configd rebuild network state
  # A failed read must still set the name, even if the desired value is empty
  setName =
    name: value:
    optionalString (value != null) ''
      if ! networking_current_name=$(/usr/sbin/scutil --get ${name} 2>/dev/null) \
        || [[ $networking_current_name != ${escapeShellArg value} ]]; then
        /usr/sbin/scutil --set ${name} ${escapeShellArg value}
      fi
    '';
  setNetworkServices = optionalString (cfg.knownNetworkServices != [ ]) ''
    network_services=$(/usr/sbin/networksetup -listallnetworkservices)
    # Drop the explanatory header, then compare complete literal names
    network_services=''${network_services#*$'\n'}
    ${concatMapStringsSep "\n" (srv: ''
      if /usr/bin/grep -Fxq -e ${escapeShellArg srv} -e ${escapeShellArg ("*" + srv)} <<< "$network_services"; then
        ${networksetup "-setdnsservers" srv (orEmpty cfg.dns)}
        ${networksetup "-setsearchdomains" srv (orEmpty cfg.search)}
        ${optionalString (cfg.dhcpClientId != null) (
          networksetup "-setdhcp" srv [
            (if lib.strings.toLower cfg.dhcpClientId == "empty" then "Empty" else cfg.dhcpClientId)
          ]
        )}
      fi
    '') (lib.lists.unique cfg.knownNetworkServices)}
  '';

in

{
  imports = [ ./firewall.nix ];

  options = {
    networking.computerName =
      mkNullableOption types.str "Display name in Sharing, which can include spaces and Unicode characters."
      // {
        example = "John's MacBook Pro";
      };

    networking.hostName =
      mkNullableOption (types.strMatching hostnameRegEx) "Host name for the command line and remote login."
      // {
        example = "Johns-MacBook-Pro";
      };

    networking.localHostName =
      mkDefaultOption (types.nullOr (
        types.strMatching hostnameRegEx
      )) cfg.hostName "Bonjour host name without the `.local` suffix."
      // {
        example = "Johns-MacBook-Pro";
      };

    networking.domain = mkNullableOption types.str "Domain name to combine with `hostName`." // {
      example = "home.arpa";
    };

    networking.fqdn = mkOption {
      type = types.str;
      default =
        if (cfg.hostName != null && cfg.hostName != "" && cfg.domain != null) then
          "${cfg.hostName}.${cfg.domain}"
        else
          throw ''
            Set `networking.fqdn` directly or supply both `networking.hostName`
            and `networking.domain`.
          '';
      defaultText = literalExpression ''"''${networking.hostName}.''${networking.domain}"'';
      description = "Fully qualified host name derived from `hostName` and `domain`.";
    };

    networking.fqdnOrHostName =
      mkDefaultOption (types.nullOr types.str) (
        if cfg.domain == null then cfg.hostName else cfg.fqdn
      ) "Fully qualified host name, falling back to `hostName` without a domain."
      // {
        readOnly = true;
        defaultText = literalExpression ''
          if cfg.domain == null then cfg.hostName else cfg.fqdn
        '';
      };

    networking.knownNetworkServices =
      mkDefaultOption (types.listOf serviceName) [ ]
        "Services to configure by name from `networksetup -listallnetworkservices`."
      // {
        example = [
          "Wi-Fi"
          "Ethernet Adaptor"
          "Thunderbolt Ethernet"
        ];
      };

    networking.dhcpClientId =
      mkNullableOption operand ''
        DHCP client ID, or `"empty"` to clear it.
      ''
      // {
        example = "my-client-id";
      };

    networking.dns =
      mkDefaultOption (types.listOf dnsValue) [ ]
        "DNS servers for each listed service, or `[]` to clear manual servers."
      // {
        example = [
          "8.8.8.8"
          "8.8.4.4"
          "2001:4860:4860::8888"
          "2001:4860:4860::8844"
        ];
      };

    networking.search =
      mkDefaultOption (types.listOf dnsValue) [ ]
        "Search domains for each listed service, or `[]` to clear manual domains.";

    networking.wakeOnLan.enable = mkNullableOption types.bool "Wake this Mac for network access when power permits.";
  };

  config = {

    warnings = [
      (mkIf (
        cfg.knownNetworkServices == [ ] && cfg.dns != [ ]
      ) "networking.knownNetworkServices is empty, dns servers will not be configured.")
      (mkIf (
        cfg.knownNetworkServices == [ ] && cfg.search != [ ]
      ) "networking.knownNetworkServices is empty, dns searchdomains will not be configured.")
      (mkIf (
        cfg.knownNetworkServices == [ ] && cfg.dhcpClientId != null
      ) "networking.knownNetworkServices is empty, dhcp client ID will not be configured.")
    ];

    system.activation.steps.networking = {
      deps = [ "run" ];
      text = ''
        echo "Applying network settings..." >&2

        ${setName "ComputerName" cfg.computerName}
        ${setName "HostName" cfg.hostName}
        ${setName "LocalHostName" cfg.localHostName}

        ${setNetworkServices}

        ${optionalString (cfg.wakeOnLan.enable != null) (
          lib.darwin.settings.live.systemsetup "wakeonnetworkaccess" cfg.wakeOnLan.enable
        )}

      '';
    };
    system.activation.steps.launchd.deps = [ "networking" ];
  };
}
