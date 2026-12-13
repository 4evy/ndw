{ config, lib, ... }:
let
  inherit (lib.darwin.options) mkDefaultOption mkNullableOption;
  cfg = config.networking.applicationFirewall;
  # types.path also accepts packages. Resolve their executables before
  # deduplication so a package and an explicit path denote the same rule
  pathsFor =
    entries:
    lib.lists.unique (
      lib.lists.map (
        entry: if lib.attrsets.isDerivation entry then lib.meta.getExe entry else lib.toString entry
      ) entries
    );
  allowed = pathsFor cfg.allowedApplications;
  blocked = pathsFor cfg.blockedApplications;
  applications =
    option: paths:
    lib.strings.concatMapStringsSep "\n" (
      path:
      lib.darwin.shell.commandLines [
        [
          "/usr/libexec/ApplicationFirewall/socketfilterfw"
          "--add"
          path
        ]
        [
          "/usr/libexec/ApplicationFirewall/socketfilterfw"
          "--${option}"
          path
        ]
      ]
    ) paths;

  socketfilterfw =
    option: value:
    lib.strings.concatStringsSep " " [
      "/usr/libexec/ApplicationFirewall/socketfilterfw"
      "--${option}"
      (if value then "on" else "off")
    ];
in
{
  options.networking.applicationFirewall = {
    enable = mkNullableOption lib.types.bool "Turn on the macOS application firewall." // {
      example = true;
    };

    blockAllIncoming = mkNullableOption lib.types.bool "Block all incoming connections." // {
      example = true;
    };

    allowSigned =
      mkNullableOption lib.types.bool "Allow incoming connections to built-in software."
      // {
        example = true;
      };

    allowSignedApp =
      mkNullableOption lib.types.bool "Allow incoming connections to signed software you download."
      // {
        example = true;
      };

    enableStealthMode =
      mkNullableOption lib.types.bool "Use stealth mode for the application firewall."
      // {
        example = true;
      };

    allowedApplications = mkDefaultOption (lib.types.listOf lib.types.path) [ ] ''
      Apps that may receive incoming connections unless
      `blockAllIncoming` is on.

      Removing an entry leaves its rule in place.
    '';

    blockedApplications = mkDefaultOption (lib.types.listOf lib.types.path) [ ] ''
      Apps to block from receiving incoming connections.

      Removing an entry leaves its rule in place.
    '';
  };

  config = {
    assertions = [
      {
        assertion = lib.lists.intersectLists allowed blocked == [ ];
        message = "List each app in either networking.applicationFirewall.allowedApplications or blockedApplications";
      }
    ];
    system.activation.steps.networking.checks = lib.strings.concatMapStringsSep "\n" (path: ''
      if [[ ! -e ${lib.strings.escapeShellArg path} ]]; then
        printf >&2 'error: firewall application does not exist: %s\n' ${lib.strings.escapeShellArg path}
        exit 2
      fi
    '') (allowed ++ blocked);
    system.activation.steps.networking.text = ''
      echo "Applying firewall rules..." >&2

      ${lib.strings.optionalString (cfg.enable != null) (socketfilterfw "setglobalstate" cfg.enable)}
      ${lib.strings.optionalString (cfg.blockAllIncoming != null) (
        socketfilterfw "setblockall" cfg.blockAllIncoming
      )}
      ${lib.strings.optionalString (cfg.allowSigned != null) (
        socketfilterfw "setallowsigned" cfg.allowSigned
      )}
      ${lib.strings.optionalString (cfg.allowSignedApp != null) (
        socketfilterfw "setallowsignedapp" cfg.allowSignedApp
      )}
      ${lib.strings.optionalString (cfg.enableStealthMode != null) (
        socketfilterfw "setstealthmode" cfg.enableStealthMode
      )}

      ${applications "unblockapp" allowed}
      ${applications "blockapp" blocked}
    '';
  };
}
