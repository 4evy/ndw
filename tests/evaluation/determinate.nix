{
  evaluate,
  throws,
  rejects,
}:
let
  custom =
    (evaluate {
      determinateNix = {
        enable = true;
        customSettings = {
          experimental-features = [
            "flakes"
            "nix-command"
          ];
          extra-experimental-features = "ca-derivations";
          keep-outputs = false;
          ignored = null;
        };
      };
    }).config.environment.files."nix/nix.custom.conf".text;
in
{
  nixOwnership = rejects { nix.enable = true; } "determinateNix.enable";
  builderColumns =
    (evaluate {
      determinateNix = {
        enable = true;
        distributedBuilds = true;
        buildMachines = [
          {
            hostName = "linux";
            system = "aarch64-linux";
            maxJobs = 3;
            supportedFeatures = [ "kvm" ];
            mandatoryFeatures = [
              "kvm"
              "nixos-test"
            ];
          }
        ];
      };
    }).config.environment.files."nix/machines".text
    == "ssh://linux aarch64-linux - 3 1 kvm,nixos-test kvm,nixos-test -\n";
  builderPlatform = rejects {
    determinateNix = {
      enable = true;
      distributedBuilds = true;
      buildMachines = [ { hostName = "linux"; } ];
    };
  } "Set system or systems";
  nixdDefaults =
    (evaluate {
      determinateNix.determinateNixd.telemetry.sentry.endpoint = null;
    }).config.determinateNix.determinateNixd == {
      telemetry.sentry.endpoint = null;
    };
  reservedNixSetting = rejects {
    determinateNix.enable = true;
    determinateNix.customSettings.extra-nix-path = "unused";
  } "omit settings Nixd manages";
  multilineNixSetting =
    throws
      (evaluate {
        determinateNix.enable = true;
        determinateNix.customSettings.extra-substituters = "first\nsecond";
      }).config.determinateNix.customSettings.extra-substituters;
  nixSettings =
    custom == ''
      experimental-features = flakes nix-command
      keep-outputs = false
      extra-experimental-features = ca-derivations
    '';
}
