{
  lib,
  pkgs,
  evaluate,
}:
let
  generation =
    version:
    (evaluate {
      # The build directory already has a runtime directory
      system.activation.steps.run = lib.mkForce { on.boot = true; };
      environment.files."ndw test".text = version;
      fonts.packages = lib.lists.optional (version != "empty") (
        pkgs.runCommand "fixture-fonts" { } ''
          mkdir -p "$out/share/fonts"
          printf %s ${version} > "$out/share/fonts/Fixture Font.TTF"
          ln -s 'Fixture Font.TTF' "$out/share/fonts/duplicate.ttf"
          printf constant > "$out/another.otf"
          touch "$out/unrelated.txt"
        ''
      );
      environment.system.packages = lib.optional (version != "empty") (
        pkgs.writeTextFile {
          name = "test-application";
          destination = "/Applications/Local Test.app/Contents/marker";
          text = version;
        }
      );
      launchd.daemons.local-test = lib.mkIf (version != "empty") {
        config = {
          RunAtLoad = true;
          ProgramArguments = [
            "two words"
            ""
            "$HOME"
          ];
        };
        script = ''
          printf '%s<%s><%s><%s>\n' ${version} "$1" "$2" "$3"
        '';
      };
    }).system;
in
pkgs.runCommand "darwin-local-integration" {
  first = generation "first";
  second = generation "second";
  empty = generation "empty";
  nativeBuildInputs = [
    pkgs.nix.out
    pkgs.jq
  ];
  nixBin = "${pkgs.nix}/bin";
} (builtins.readFile ./integration.sh)
