{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib.darwin) settings;
  inherit (lib.darwin.shell) asUser;
  inherit (settings) catalog;
  cfg = config.system.settings;
  primaryUser = config.system.primary.user;
  build =
    scope:
    settings.module.build {
      tree = catalog;
      values = cfg;
      inherit scope;
      inherit (cfg) ignoreWarnings;
    };
  user = build "user";
  system = build "system";
  script =
    scope: generated:
    lib.meta.getExe (
      pkgs.writeShellApplication {
        name = "darwin-${scope}-settings";
        text = generated.script;
        # Shortcut strings such as @$t contain literal dollar signs
        excludeShellChecks = [ "SC2016" ];
      }
    );
  owned = lib.lists.filter (leaf: lib.attrsets.attrByPath leaf.path null cfg != null) (
    settings.module.settingsIn catalog
  );
  defaultsDomains = lib.darwin.defaults.domains config.system.defaults;
  normalize =
    domain:
    if
      lib.lists.elem domain [
        "NSGlobalDomain"
        ".GlobalPreferences"
        "-g"
        "-globalDomain"
      ]
    then
      "-g"
    else
      lib.strings.removeSuffix ".plist" (lib.strings.removePrefix "/Library/Preferences/" domain);
  explicitKeys = lib.lists.concatLists (
    lib.attrsets.mapAttrsToList (
      scope: domains:
      lib.lists.concatLists (
        lib.attrsets.mapAttrsToList (
          domain: values:
          lib.lists.map (name: {
            inherit name;
            scope = if scope == "userByHost" then "user" else scope;
            domain = normalize domain;
          }) (lib.attrsets.attrNames (lib.attrsets.filterAttrs (_: value: value != null) values))
        ) domains
      )
    ) defaultsDomains
  );
  conflictsWithDefaults =
    key:
    lib.lists.any (
      explicit:
      explicit.scope == key.scope
      && explicit.domain == normalize key.domain
      && (key.name == null || explicit.name == key.name)
    ) explicitKeys;
  conflicts = lib.lists.filter (
    leaf: lib.lists.any conflictsWithDefaults (lib.attrsets.attrValues leaf.entry.keys)
  ) owned;
  plannedConflicts = lib.lists.filter (step: step ? key && conflictsWithDefaults step.key) (
    user.plan ++ system.plan
  );
  conflictingSettings = lib.lists.unique (
    lib.lists.map (leaf: lib.strings.concatStringsSep "." leaf.path) conflicts
    ++ lib.lists.map (step: step.setting) plannedConflicts
  );
  firewall = cfg.applications.systemSettings.network.firewall;
  firewallOptions = firewall.options;
  existingFirewall = config.networking.applicationFirewall;
  firewallConflicts =
    lib.attrsets.filterAttrs (name: value: value != null && existingFirewall.${name} != null)
      {
        enable = firewall.firewall;
        blockAllIncoming = firewallOptions.blockAllIncomingConnections;
        allowSigned = firewallOptions.automaticallyAllowBuiltInSoftwareToReceiveIncomingConnections;
        allowSignedApp =
          firewallOptions.automaticallyAllowDownloadedSignedSoftwareToReceiveIncomingConnections;
        inherit (firewallOptions) enableStealthMode;
      };
  snapshots = lib.lists.unique (
    lib.lists.map (step: step.file) (
      lib.lists.filter (step: step.op == "restore") (user.plan ++ system.plan)
    )
  );
in
{
  options.system.settings =
    settings.module.optionTree {
      tree = catalog;
      scope = null;
    }
    // {
      ignoreWarnings = lib.options.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Setting paths or relations to exclude from dependency warnings.";
      };
    };

  config = {
    assertions =
      user.assertions
      ++ system.assertions
      ++ [
        {
          assertion = user.plan == [ ] || primaryUser != null;
          message = "Set system.primary.user to configure user settings";
        }
        {
          assertion = conflicts == [ ] && plannedConflicts == [ ];
          message = "Choose either system.settings or system.defaults for ${lib.strings.concatStringsSep ", " conflictingSettings}";
        }
        {
          assertion = firewallConflicts == { };
          message = "Use either system.settings or networking.applicationFirewall for each firewall setting";
        }
        {
          assertion =
            config.networking.wakeOnLan.enable == null
            || cfg.applications.systemSettings.battery.options.wakeForNetworkAccess == null;
          message = "Configure wake for network access through either networking.wakeOnLan or system.settings";
        }
      ];
    warnings = user.warnings ++ system.warnings;
    system.activation.steps = {
      settings = {
        deps = [ "defaults" ];
        checks = lib.darwin.shell.commandLines (
          lib.lists.map (file: [
            "/usr/bin/plutil"
            "-lint"
            "--"
            file
          ]) snapshots
        );
        text = lib.strings.optionalString (system.script != "") (
          lib.strings.escapeShellArgs [
            (script "system" system)
          ]
        );
      };
      userSettings = {
        deps = [
          "settings"
          "userDefaults"
        ];
        text = lib.strings.optionalString (primaryUser != null && user.script != "") (
          asUser primaryUser [
            (script "user" user)
          ]
        );
      };
      launchd.deps = [ "userSettings" ];
    };
  };
}
