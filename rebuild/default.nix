{
  lib,
  pkgs,
  nhMode ? false,
  profile ? "/nix/var/nix/profiles/system",
  nixPath ? lib.strings.makeBinPath [
    "$HOME/.nix-profile"
    "\${XDG_STATE_HOME:-$HOME/.local/state}/nix/profile"
    "/run/current-system/sw"
    "/nix/var/nix/profiles/default"
  ],
}:
let
  actions = import ./actions.nix { inherit lib pkgs nhMode; };
  options = import ./cli/options.nix { inherit lib actions nhMode; };
  optionDefaults = lib.attrsets.mapAttrs' (
    _: option: lib.attrsets.nameValuePair option.variable ""
  ) options;
  variables = optionDefaults // {
    inherit profile;
    flags = [ ];
    as_root = [ ];
    eval_flags = [ ];
    out_link_flag = "";
    passthrough = false;
    action = "";
    legacy_action = "";
  };
in
pkgs.writeShellApplication {
  name = if nhMode then "nh" else "darwin";
  derivationArgs.postCheck = lib.strings.optionalString (!nhMode) ''
    ln -s darwin "$out/bin/darwin-rebuild"
  '';
  runtimeInputs = lib.attrsets.attrValues { inherit (pkgs) coreutils; };
  text = lib.strings.concatStrings [
    ''
      ${lib.strings.toShellVars variables}
    ''
    (import ./cli/arguments.nix {
      inherit
        lib
        actions
        options
        nhMode
        ;
    })
    ''
      ${lib.trivial.readFile ../modules/system/activation/profile.sh}
      setup_profile() {
        ${import ./profile { inherit lib; }}
      }
      # Build with the caller's credentials, then elevate only activation
      if [[ $(id --user) == 0 ]]; then
        export HOME=~root
      else
        as_root=(/usr/bin/sudo --set-home --user=root --)
      fi
      ${lib.strings.optionalString nhMode ''
        case ''${elevation:-''${NH_ELEVATION_STRATEGY:-auto}} in
          auto|sudo|/usr/bin/sudo) ;;
          none) as_root=() ;;
          *) ${lib.darwin.shell.fail "error: nh darwin supports auto, sudo, or none for elevation"} ;;
        esac
      ''}
      setup_nix() {
        ${lib.darwin.shell.nixEnvironment nixPath}
      }
    ''
    (import ./build/configuration.nix { inherit lib pkgs nhMode; })
    (import ./build/review.nix { inherit lib nhMode; })
    (import ./dispatch.nix { inherit lib actions options; })
  ];
  excludeShellChecks = [ "SC2016" ];
}
