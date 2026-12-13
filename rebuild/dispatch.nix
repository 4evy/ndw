{
  lib,
  actions,
  options,
}:
let
  inherit (lib.darwin.shell) failIf;
  build = import ./build { inherit lib; };
  validateOptions =
    name:
    lib.strings.concatMapAttrsStringSep "\n" (
      optionName: option:
      failIf "[[ -n ${"$"}${option.variable} ]]" "--${optionName} requires ${lib.strings.concatStringsSep ", " option.actions}"
    ) (lib.attrsets.filterAttrs (_: option: !lib.lists.elem name option.actions) options);

  dispatch = lib.strings.concatMapAttrsStringSep "\n" (name: action: ''
    ${name})
      ${validateOptions name}
      ${lib.strings.optionalString (!lib.lists.elem name options.flake.actions) (
        failIf "[[ \${#flags[@]} -gt 0 ]]" "forwarded Nix flags require a flake action"
      )}
      ${lib.strings.optionalString (lib.lists.elem name options.profile.actions) "setup_profile"}
      ${lib.strings.optionalString (action.nix or true) "setup_nix"}
      ${lib.strings.optionalString action.build (build action.rooted)}
      ${action.text}
      ;;
  '') actions;
in
''
  case $action in
  ${dispatch}
  *)
    usage >&2
    exit 2
    ;;
  esac
''
