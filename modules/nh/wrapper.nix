{
  lib,
  pkgs,
  package,
  profile,
  nixPath,
}:
let
  upstream = lib.meta.getExe package;
  darwin = pkgs.callPackage ../../rebuild {
    inherit lib profile nixPath;
    nhMode = true;
  };
  wrapper = pkgs.writeShellApplication {
    name = "nh";
    text = ''
      # Preserve upstream arguments and completions outside the Darwin command
      original=("$@")
      global=()
      while (( $# )); do
        case $1 in
          -v*|--verbose) global+=("$1") ;;
          -q*|--quiet) global+=(--quiet) ;;
          -e|--elevation-strategy)
            if (( $# < 2 )); then break; fi
            global+=("$1" "$2")
            shift
            ;;
          --elevation-strategy=*) global+=("$1") ;;
          -e?*) global+=(-e "''${1#-e}") ;;
          help)
            if [[ ''${2:-} == darwin ]]; then exec ${lib.meta.getExe darwin} --help; fi
            break
            ;;
          darwin)
            shift
            exec ${lib.meta.getExe darwin} "''${global[@]}" "$@"
            ;;
          *) break ;;
        esac
        shift
      done
      exec ${upstream} "''${original[@]}"
    '';
  };
in
pkgs.symlinkJoin {
  name = "nh-darwin";
  paths = [ package ];
  postBuild = ''
    ln -sfn ${lib.meta.getExe wrapper} "$out/bin/nh"
  '';
  meta.mainProgram = "nh";
}
