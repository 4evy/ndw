{ config, lib, ... }:
let
  inherit (lib.darwin.options) mkDefaultOption mkNullableOption;
  inherit (import ./paths.nix { inherit lib; }) runtimePath checkFile;
  inherit (lib.strings) concatStringsSep optionalString;
  t = lib.types;
  cfg = config.determinateNix;
  active = cfg.enable && cfg.distributedBuilds && cfg.buildMachines != [ ];

  # Nix splits machines on newlines and semicolons, strips comments and
  # tokenizes columns on whitespace. No quoting is available within a field
  name = t.strMatching "[a-zA-Z0-9_][a-zA-Z0-9._+-]*";
  features = t.listOf name;
  machine = t.submodule {
    options = {
      hostName = lib.options.mkOption {
        type = t.strMatching "([a-zA-Z0-9_][a-zA-Z0-9._-]*|[[][0-9a-fA-F:.]+[]])(:[0-9]+)?";
        description = "SSH host or alias, optionally followed by a port.";
        example = "builder.example.org";
      };
      protocol = mkDefaultOption (t.enum [
        "ssh"
        "ssh-ng"
        null
      ]) "ssh" "Remote store protocol. Use `null` to omit the scheme.";
      sshUser = mkNullableOption name "Remote login name.";
      sshKey = mkNullableOption (t.addCheck runtimePath (
        path: lib.strings.match "[^[:space:];#]+" path != null
      )) "Absolute path to an existing SSH identity outside the Nix store.";
      publicHostKey = mkNullableOption (t.strMatching "([A-Za-z0-9+/]{4})*([A-Za-z0-9+/]{4}|[A-Za-z0-9+/]{3}=|[A-Za-z0-9+/]{2}==)") "Base64-encoded public host key. Omit to use SSH’s known hosts.";
      system = mkNullableOption name "Single target system, taking precedence over `systems`.";
      systems = mkDefaultOption (t.listOf name) [ ] "Target systems the builder supports.";
      maxJobs = mkDefaultOption t.ints.positive 1 "Concurrent jobs to schedule on this machine.";
      speedFactor = mkDefaultOption t.ints.positive 1 "Relative speed for scheduling jobs.";
      supportedFeatures = mkDefaultOption features [ ] "Additional system features the builder supports.";
      mandatoryFeatures =
        mkDefaultOption features [ ]
          "Features a build must require to use this machine.";
    };
  };
  column = values: if values == [ ] then "-" else concatStringsSep "," values;
  render =
    m:
    concatStringsSep " " [
      (
        optionalString (m.protocol != null) "${m.protocol}://"
        + optionalString (m.sshUser != null) "${m.sshUser}@"
        + m.hostName
      )
      (if m.system != null then m.system else column m.systems)
      (if m.sshKey == null then "-" else m.sshKey)
      (lib.toString m.maxJobs)
      (lib.toString m.speedFactor)
      (column (lib.lists.unique (m.supportedFeatures ++ m.mandatoryFeatures)))
      (column m.mandatoryFeatures)
      (if m.publicHostKey == null then "-" else m.publicHostKey)
    ]
    + "\n";
in
{
  options.determinateNix = {
    distributedBuilds = lib.options.mkEnableOption "distributed builds using the configured build machines";
    buildMachines = mkDefaultOption (t.listOf machine) [ ] ''
      SSH builders for `/etc/nix/machines`. Set `distributedBuilds` to use them.
      Specify a `system` or a list of `systems` for each builder.
    '';
  };

  config = lib.modules.mkMerge [
    {
      warnings = lib.lists.optional (
        cfg.enable && !cfg.distributedBuilds && cfg.buildMachines != [ ]
      ) "Enable determinateNix.distributedBuilds to use determinateNix.buildMachines";
    }
    (lib.modules.mkIf active {
      assertions = lib.lists.map (m: {
        assertion = m.system != null || m.systems != [ ];
        message = "Set system or systems for the Determinate builder ${m.hostName}";
      }) cfg.buildMachines;
      determinateNix.customSettings.builders = "@/etc/nix/machines";
      environment.files."nix/machines".text = lib.strings.concatMapStrings render cfg.buildMachines;
      launchd.daemons.determinate-daemon.restart.triggers = [
        config.environment.files."nix/machines".source
      ];
      system.activation.steps.determinate.checks =
        lib.strings.concatMapStringsSep "\n" (checkFile "Builder SSH identity")
          (
            lib.lists.unique (
              lib.lists.filter (key: key != null) (lib.lists.map (m: m.sshKey) cfg.buildMachines)
            )
          );
    })
  ];
}
