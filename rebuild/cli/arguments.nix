{
  lib,
  actions,
  options,
  nhMode,
}:
let
  inherit (lib.darwin.shell) fail failIf;
  actionNames = lib.strings.concatStringsSep "|" (lib.attrsets.attrNames actions);
  parse = lib.strings.concatMapAttrsStringSep "\n" (name: option: ''
    --${name}${lib.strings.optionalString (option ? short) "|${option.short}"})
      ${
        if option ? argument then
          ''
            ${failIf "[[ -n ${"$"}${option.variable} ]]" "specify --${name} only once"}
            if [[ $# -lt 2 || -z $2 || $2 == -* ]]; then
              printf >&2 'error: %s needs a value\n' "$1"
              exit 2
            fi
            ${option.variable}=$2
            shift 2
          ''
        else
          ''
            ${option.variable}=1
            shift
          ''
      }
      ;;
  '') options;
  usage = "${lib.strings.optionalString nhMode "darwin "}{${actionNames}}${lib.strings.optionalString nhMode " [URI[#NAME]]"} [options] [-- nix build flags]";
  help = [
    "  --list-generations                  alias for generations"
    "  [switch] --rollback                 alias for rollback"
    "  [switch] --switch-generation N      alias for rollback --generation N (short: -G N)"
    "  build --no-link                     omit the result link (alias: --no-out-link)"
    "  --debugger                          open the Nix debugger on evaluation errors"
    "  use -- to pass additional Nix build flags"
    "  builds run as the caller, activation uses sudo when needed"
    "  repair restores core files and links from the last successful system without building"
  ]
  ++ lib.lists.optionals (!nhMode) [
    "  option PATH                         inspect a flake option or list its children"
    "  version                             show revisions of the active system"
  ]
  ++ lib.attrsets.mapAttrsToList (
    name: option:
    "  --${name}${lib.strings.optionalString (option ? short) ", ${option.short}"}${
        lib.strings.optionalString (option ? argument) " ${option.argument}"
      }   ${option.description}"
  ) options;
in
''
  usage() {
    printf '%s %s\n' "''${0##*/}" ${lib.strings.escapeShellArg usage}
    ${lib.strings.escapeShellArgs (
      [
        "printf"
        "%s\n"
      ]
      ++ help
    )}
  }
  if [[ $# == 0 || ''${1:-} == --help ]]; then
    usage
    exit 0
  fi
  system_profiles=/nix/var/nix/profiles/system-profiles
  ${lib.strings.optionalString (!nhMode) "option_path="}
  while [[ $# -gt 0 ]]; do
    case $1 in
    ${import ./nix-flags.nix { inherit lib; }}
    --profile|--profile=*)
      ${failIf "[[ $passthrough == true ]]" "Nix --profile bypasses activation, use darwin switch --profile PATH"}
      ;;
    --stdin|--expr|--expr=*|--file|--file=*|-f|-f?*|--)
      ${failIf "[[ $passthrough == true ]]" "extra installables and alternate expressions cannot replace the selected configuration"}
      ;;
    esac
    if [[ $passthrough == true && $1 != --dry-run ]]; then
      flags+=("$1")
      shift
      continue
    fi
    case $1 in
    ${parse}
    ${lib.strings.concatMapAttrsStringSep "\n" (name: _: ''
      --${name}=*)
        set -- --${name} "''${1#*=}" "''${@:2}"
        ;;
    '') (lib.attrsets.filterAttrs (_: option: option ? argument) options)}
    ${actionNames})
      ${failIf "[[ -n $action ]]" "specify only one action"}
      action=$1
      shift
      ;;
    --list-generations|--rollback|--switch-generation|-G)
      ${failIf "[[ -n $legacy_action ]]" "specify only one generation action"}
      case $1 in
      --list-generations) legacy_action=generations ;;
      --rollback) legacy_action=rollback ;;
      *)
        ${failIf "[[ $# -lt 2 || ! $2 =~ ^[0-9]+$ ]]" "select a generation number with --switch-generation N"}
        ${failIf "[[ -n $generation ]]" "specify a generation only once"}
        legacy_action=rollback
        generation=$2
        shift
        ;;
      esac
      shift
      ;;
    --no-flake)
      ${fail "error: --no-flake is not supported, select a configuration with --flake URI#NAME"}
      ;;
    edit|changelog)
      printf >&2 'error: action %s is not supported\n' "$1"
      exit 2
      ;;
    -q) flags+=(--quiet); shift ;;
    --no-out-link) set -- --no-link "''${@:2}" ;;
    -t) eval_flags+=(--show-trace); flags+=(--show-trace); shift ;;
    -k|-K)
      if [[ $1 == -k ]]; then flags+=(--keep-going); else flags+=(--keep-failed); fi
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    --)
      shift
      passthrough=true
      ;;
    ${lib.strings.optionalString nhMode ''
      [!-]*)
        ${failIf "[[ -n $flake ]]" "specify a single configuration flake"}
        flake=$1
        shift
        ;;
    ''}
    ${lib.strings.optionalString (!nhMode) ''
      [!-]*)
        if [[ $action != option || -n $option_path ]]; then
          printf >&2 'error: unexpected argument %s\n' "$1"
          exit 2
        fi
        option_path=$1
        shift
        ;;
    ''}
    *)
      printf >&2 'error: unknown option %s\n' "$1"
      exit 2
      ;;
    esac
  done
  if [[ -n $legacy_action ]]; then
    case "$action:$legacy_action" in
    :*|generations:generations|rollback:rollback|switch:rollback) action=$legacy_action ;;
    *) ${fail "error: generation action conflicts with the requested action"} ;;
    esac
  fi
''
