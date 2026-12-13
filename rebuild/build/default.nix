{ lib }:
rooted:
let
  inherit (lib.darwin.shell) fail failIf;
  fromFlake = ''
    prepare_build
    ${lib.strings.optionalString rooted ''
      if [[ -n $out_link_flag && -z $dry ]]; then
        printf >&2 'error: %s would override the temporary build root\n' "$out_link_flag"
        exit 2
      fi
    ''}
    select_configuration
    if [[ -n $dry ]]; then
      exec "''${build[@]}" --dry-run "''${flags[@]}" -- "$installable"
    fi
    # Internal rooting must win even over clustered Nix short options
    system=$("''${build[@]}" --print-out-paths "''${flags[@]}" ${lib.strings.optionalString rooted ''--out-link "$build_root/system"''} -- "$installable")
    ${failIf ''[[ -z $system || $system == *$'\n'* || ! -x $system/activate ]]'' "expected one built Darwin system, check the forwarded Nix build flags"}
  '';
  rootedSystem = ''
    # Keep the candidate rooted until preflight or activation finishes
    if [[ -z $dry ]]; then
      build_root=$(mktemp --directory --tmpdir darwin-build.XXXXXXXXXX)
      trap 'rm --recursive --force -- "$build_root"' EXIT
    fi
    if [[ -n $store_path ]]; then
      ${failIf "[[ -n $flake || -n $hostname || -n $dry || \${#flags[@]} -gt 0 ]]" "--store-path cannot be combined with --flake, --hostname, --dry-run, or Nix build flags"}
      # Resolve result links once. Never realise a derivation or fetch a
      # missing output when the caller selected an existing local system
      if ! system=$(readlink --canonicalize-existing -- "$store_path") \
        || [[ ''${system%/*} != /nix/store || $system == *.drv \
          || ! -f $system/activate || ! -x $system/activate \
          || ! -f $system/files.json || ! -d $system/launchd ]]; then
        ${fail "error: --store-path must resolve to a built ndw system in the local Nix store"}
      fi
      nix-store --store daemon --option substitute false --realise --add-root "$build_root/system" "$system" >/dev/null
    else
      ${fromFlake}
    fi
    ${failIf ''[[ ! -L $build_root/system || $(readlink --canonicalize-existing -- "$build_root/system") != "$system" ]]'' "Nix did not create the required local build root, use the local store for activation"}
  '';
in
if rooted then rootedSystem else fromFlake
