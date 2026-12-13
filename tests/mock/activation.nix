{
  lib,
  pkgs,
  evaluate,
}:
let
  # Only the selected steps can run in a build. Keep the generated runner,
  # dependency order, manifest collection and file deployment intact
  fixture =
    files:
    let
      machine = evaluate {
        environment.files = files;
        networking = {
          hostName = "mock";
          knownNetworkServices = [
            "Wi-Fi"
            "Absent"
            "Wi-Fi"
          ];
          dns = [
            "192.0.2.1"
            "192.0.2.2"
          ];
        };
      };
      steps = machine.config.system.activation.steps;
      mock = machine.extendModules {
        modules = [
          {
            system.activation.steps = lib.mkForce {
              inherit (steps) files networking;
              run.on.boot = true;
              probe = {
                deps = [
                  "files"
                  "networking"
                ];
                prepare = ''
                  if [[ -e "$system/deny" ]]; then exit 13; fi
                  echo prepare >> "$activation_state/events"
                '';
                text = ''
                  echo apply >> "$activation_state/events"
                  if [[ -e "$system/fail" ]]; then exit 42; fi
                  if [[ -e "$system/early" ]]; then exit 0; fi
                  if [[ -e "$system/race" ]]; then
                    ln -sfn system-2-link "$profile"
                  fi
                '';
              };
            };
          }
        ];
      };
    in
    mock.system;
  first = fixture {
    "ndw/value" = {
      text = "first";
      known.hashes = [ (builtins.hashString "sha256" "original") ];
    };
    "layout".text = "flat";
  };
  second = fixture {
    "layout/nested".text = "second";
  };
  broken = fixture { "incomplete".text = "pending"; };
in
pkgs.runCommand "darwin-mock-activation" {
  inherit first second broken;
  nativeBuildInputs = [ pkgs.flock ];
} (builtins.readFile ./activation.sh)
