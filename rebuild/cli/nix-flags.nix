{ lib }:
let
  inherit (lib.darwin.shell) failIf;
  # Classify Nix options before looking at their literal arguments, including
  # values that look like rebuild flags. Only evaluation options reach lookup
  groups = [
    {
      patterns = [
        "--arg"
        "--argstr"
        "--arg-from-file"
        "--option"
        "--override-input"
        "--override-flake"
      ];
      arguments = 2;
      evaluate = true;
    }
    {
      patterns = [ "--arg-from-stdin" ];
      arguments = 1;
      evaluate = false;
    }
    {
      patterns = [
        "--eval-store"
        "--store"
        "--include"
        "-I"
        "--inputs-from"
        "--update-input"
        "--reference-lock-file"
        "--output-lock-file"
      ];
      arguments = 1;
      evaluate = true;
    }
    {
      patterns = [
        "--impure"
        "--offline"
        "--refresh"
        "--no-registries"
        "--no-use-registries"
        "--no-update-lock-file"
        "--no-write-lock-file"
        "--recreate-lock-file"
        "--commit-lock-file"
        "--accept-flake-config"
        "--no-accept-flake-config"
        "--show-trace"
        "--debugger"
        "--eval-store=*"
        "--store=*"
        "-I?*"
      ];
      arguments = 0;
      evaluate = true;
    }
    {
      patterns = [
        "--builders"
        "--cores"
        "--max-jobs"
        "-j"
        "--log-format"
        "--substituters"
      ];
      arguments = 1;
      evaluate = false;
    }
    {
      patterns = [
        "--repair"
        "--quiet"
        "--verbose"
        "-v"
        "-vv"
        "-vvv"
        "-vvvv"
        "-vvvvv"
        "--print-build-logs"
        "-L"
        "-vL"
        "-j[0-9]*"
        "--keep-going"
        "--keep-failed"
        "--fallback"
      ];
      arguments = 0;
      evaluate = false;
    }
    {
      patterns = [
        "--out-link"
        "-o"
      ];
      arguments = 1;
      link = true;
    }
    {
      patterns = [
        "--no-link"
        "--out-link=*"
        "-o?*"
      ];
      arguments = 0;
      link = true;
    }
  ];
  render =
    group:
    let
      count = lib.toString (group.arguments + 1);
      args = ''"''${@:1:${count}}"'';
    in
    ''
      ${lib.strings.concatStringsSep "|" group.patterns})
        ${lib.strings.optionalString (group.arguments > 0) (
          failIf "[[ $# -lt ${count} ]]" "forwarded Nix option is missing required arguments"
        )}
        ${lib.strings.optionalString (group.link or false) "out_link_flag=$1"}
        ${lib.strings.optionalString (group.evaluate or false) "eval_flags+=(${args})"}
        flags+=(${args})
        shift ${count}
        continue
        ;;
    '';
in
lib.strings.concatMapStringsSep "\n" render groups
