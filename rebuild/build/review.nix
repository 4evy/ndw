{ lib, nhMode }:
let
  inherit (lib.darwin.shell) fail failIf;
in
''
  review_system() {
    ${lib.strings.optionalString nhMode ''
      diff=''${diff:-auto}
      if [[ $action == switch || $action == rollback ]]; then
        case ''${NH_ASK:-0} in
          1|true|yes) ask=1 ;;
          0|false|no) ;;
          *) ${fail "error: expected a boolean for NH_ASK"} ;;
        esac
      fi
    ''}
    if [[ -n $preview || -n $ask ]]; then diff=''${diff:-auto}; fi
    if [[ $diff == always || ( $diff == auto && -d /run/current-system ) ]]; then
      if ! "''${nix_command[@]}" store diff-closures /run/current-system "$system" >&2; then
        if [[ $diff == always ]]; then exit 1; fi
        printf >&2 'warning: could not compare system closures\n'
      fi
    fi
    if [[ -n $preview ]]; then
      printf '%s\n' "$system"
      exit 0
    fi
    if [[ -n $ask ]]; then
      printf >&2 'Activate %s on profile %s? [y/N] ' "$system" "$profile"
      if ! read -r answer || [[ ! $answer =~ ^([yY]|[yY][eE][sS])$ ]]; then
        ${fail "error: activation cancelled"}
      fi
    fi
  }
  ${failIf "[[ -n $diff && $diff != auto && $diff != always && $diff != never ]]" "--diff expects auto, always or never"}
''
