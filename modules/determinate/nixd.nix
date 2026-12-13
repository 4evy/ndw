{ config, lib, ... }:
let
  inherit (lib.darwin.options) mkNullableOption mkDefaultOption;
  inherit (import ./paths.nix { inherit lib; }) runtimePath checkFile;
  t = lib.types;
  cfg = config.determinateNix;
  sources = cfg.determinateNixd.authentication.additionalNetrcSources or [ ];
  # Nixd can fall back to defaults for the entire file on a parse error
  # Leave unset fields to the selected release, including builder resources
  settings = t.submodule {
    options = {
      authentication.additionalNetrcSources = mkNullableOption (t.listOf runtimePath) ''
        Existing netrc files outside the Nix store. Entries must be unique
        across files. Every local user can read the combined netrc file.
      '';
      builder = {
        state =
          mkNullableOption
            (t.enum [
              "enabled"
              "disabled"
            ])
            ''
              Whether to run Determinate’s Native Linux Builder on this Mac.
            '';
        cpuCount = mkNullableOption t.ints.positive ''
          Virtual CPUs for the native builder. Determinate recommends one.
        '';
        memoryBytes = mkNullableOption t.ints.positive ''
          Memory in bytes for the native builder. Nixd defaults to 8 GiB.
        '';
      };
      garbageCollector.strategy =
        mkNullableOption
          (t.enum [
            "automatic"
            "disabled"
          ])
          ''
            Run Nixd’s automatic garbage collection or disable it.
          '';
      edgeCacheSubstituters = mkNullableOption (t.listOf (t.strMatching "[^[:space:]]+")) ''
        Substituter URLs that Nixd should treat as edge caches.
      '';
      # An absent Sentry section keeps the default. A null endpoint opts out
      telemetry.sentry = mkNullableOption (t.submodule {
        options.endpoint = lib.options.mkOption {
          type = t.nullOr (t.strMatching "https?://[^[:space:]]+");
          description = "Public Sentry endpoint, or `null` to disable crash reporting.";
        };
      }) "Crash reporting settings. Omit to keep the Nixd default.";
    };
  };
  compact =
    attrs:
    lib.attrsets.filterAttrs (name: value: value != { } && (value != null || name == "endpoint")) (
      lib.attrsets.mapAttrs (_: value: if lib.attrsets.isAttrs value then compact value else value) attrs
    );
in
{
  options.determinateNix.determinateNixd =
    mkDefaultOption settings { } ''
      Public Nixd settings for `/etc/determinate/config.json`.
      Omitted settings keep the selected daemon’s defaults.
    ''
    // {
      apply = compact;
      example = lib.options.literalExpression ''
        {
          builder.state = "disabled";
          garbageCollector.strategy = "disabled";
          telemetry.sentry.endpoint = null;
          authentication.additionalNetrcSources = [ "/etc/determinate/netrc" ];
        }
      '';
    };

  config = lib.modules.mkIf cfg.enable {
    warnings = lib.lists.optional (sources != [ ]) ''
      Determinate Nixd makes the combined netrc file readable by all local
      users. Only include credentials you intend to share with them.
    '';
    assertions = [
      {
        assertion = lib.lists.allUnique sources;
        message = "List each Nixd authentication source only once";
      }
    ];
    system.activation.steps.determinate.checks =
      lib.strings.concatMapStringsSep "\n" (checkFile "Nixd authentication source")
        sources;
  };
}
