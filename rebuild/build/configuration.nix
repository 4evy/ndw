{
  lib,
  pkgs,
  nhMode,
}:
let
  inherit (lib.darwin.shell) failIf;
in
''
  prepare_build() {
    build=("''${nix_command[@]}" build)
    # Host lookup evaluates the flake before the build and can also update it
    if [[ $action == check || $action == option || -n $preview || -n $dry ]]; then
      flags+=(--no-write-lock-file)
      eval_flags+=(--no-write-lock-file)
    fi
    ${lib.strings.optionalString nhMode ''
      if [[ -z $flake ]]; then
        ${failIf "[[ -z \${NH_DARWIN_FLAKE:-} && -n \${NH_FILE:-} ]]" "nh darwin requires a flake, set NH_DARWIN_FLAKE or pass URI#NAME"}
        flake=''${NH_DARWIN_FLAKE:-''${NH_FLAKE:-}}
      fi
    ''}
    if [[ -z $flake ]]; then
      if [[ -e /etc/nix-darwin/flake.nix ]]; then
        flake_file=$(readlink --canonicalize-existing -- /etc/nix-darwin/flake.nix)
        flake=$(dirname -- "$flake_file")
      else
        flake=.
      fi
    fi
    if [[ $flake == *'#'* ]]; then
      name=''${flake##*#}
      flake=''${flake%#*}
      ${failIf ''[[ -n $hostname && $hostname != "$name" ]]'' "conflicting host names in --hostname and the flake reference"}
    elif [[ -n $hostname ]]; then
      name=$hostname
    else
      if ! name=$(/usr/sbin/scutil --get LocalHostName); then
        printf >&2 'error: cannot read LocalHostName, select a configuration with --flake URI#NAME\n'
        exit 2
      fi
    fi
    ${failIf "[[ -z $name ]]" "configuration name is empty"}
    # Nix's attribute selection syntax has no escape for an embedded quote
    ${failIf ''[[ $name == *\"* ]]'' "configuration names must not contain double quotes"}
  }
  select_configuration() {
    # Inspect names without forcing unrelated systems. Prefer ndw for a
    # matching host, but allow a flake to migrate one host at a time
    configurations=$("''${nix_command[@]}" eval "''${eval_flags[@]}" --json --apply '
      flake:
        builtins.mapAttrs (_: _: "darwinConfigurations") (flake.darwinConfigurations or {})
        // builtins.mapAttrs (_: _: "darwin.configurations") (flake.darwin.configurations or {})
    ' -- "$flake#.")
    # A flake need not pass inputs to its Darwin configuration. Inspect
    # direct inputs by source without evaluating unrelated flakes
    local upstream
    if upstream=$("''${nix_command[@]}" flake metadata "''${eval_flags[@]}" --no-write-lock-file --json -- "$flake" 2>/dev/null |
      ${lib.meta.getExe pkgs.jq} -er '
        .locks as $lock | $lock.nodes as $nodes |
        ($nodes[$lock.root].inputs // {}) | to_entries |
        map(select(.value | type == "string") |
          select($nodes[.value].locked |
            (.repo == "nix-darwin" and (.owner == "nix-darwin" or .owner == "LnL7")) or
            (.url // "" | test("^https://github[.]com/(nix-darwin|LnL7)/nix-darwin([.]git)?/?$"; "i"))) |
          .key | @json) |
        select(length > 0) | join(", ")
      '); then
      printf >&2 'warning: Remove upstream nix-darwin from your flake inputs (%s).\n' "$upstream"
      printf >&2 'ndw already provides the Darwin modules. You can keep the input name and use github:4evy/ndw.\n'
    fi
    namespace=$(${lib.meta.getExe pkgs.jq} -r --arg name "$name" '.[$name] // empty' <<< "$configurations")
    if [[ -z $namespace ]]; then
      available=$(${lib.meta.getExe pkgs.jq} -c keys <<< "$configurations")
      printf >&2 'error: unknown Darwin configuration %s, available: %s\n' "$name" "$available"
      exit 2
    fi
    configuration="$flake#.$namespace.\"$name\""
    installable="$configuration.system"
  }
''
