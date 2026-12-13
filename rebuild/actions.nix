{
  lib,
  pkgs,
  nhMode,
}:
let
  inherit (lib.darwin.shell) failIf;
  jq = lib.meta.getExe pkgs.jq;
  activationPaths = import ../modules/system/activation/paths.nix;
  activate = rollback: ''
    review_system
    # Legacy scripts cannot participate in the lock and success journal
    ${failIf ''! /usr/bin/grep -Fqx '# darwin: profile-aware activation' "$system/activate"'' "this system cannot commit an ndw activation, rebuild its configuration with the current core"}
    ${lib.strings.optionalString (!rollback) ''
      if [[ -n $profile_name && $profile_name != system && ! -d $system_profiles ]]; then
        "''${as_root[@]}" ${lib.meta.getExe' pkgs.coreutils "mkdir"} --parents --mode=755 -- "$system_profiles"
      fi
    ''}
    "''${as_root[@]}" "$system/activate" --profile "$profile" ${lib.strings.optionalString rollback ''--generation "$generation"''}
  '';
  readGenerations = ''
    generations=$(DARWIN_PROFILE=$profile DARWIN_CURRENT=$current DARWIN_ACTION=$action \
      "''${nix_command[@]}" eval --impure --raw --file ${./profile/generations.nix} \
      --apply 'f: f (import ${pkgs.path + "/lib"})')
  '';
in
lib.attrsets.optionalAttrs (!nhMode) {
  version = {
    build = false;
    nix = false;
    text = ''
      metadata=/run/current-system/metadata.json
      ${failIf "[[ ! -r $metadata ]]" "no metadata available for the active ndw system"}
      if [[ -n $json ]]; then exec cat "$metadata"; fi
      exec ${jq} -r '
        "System         \(.label)",
        "ndw            \(.revision // "unknown")",
        "Nixpkgs        \(.nixpkgs // "unknown")",
        "Configuration  \(.configuration // "unknown")",
        "State version  \(.stateVersion)"
      ' "$metadata"
    '';
  };
  option = {
    build = false;
    text = ''
      ${failIf "[[ -z $option_path ]]" "option requires a path, for example programs.zsh.enable"}
      ${failIf "(( \${#flags[@]} != \${#eval_flags[@]} ))" "option only accepts Nix evaluation flags"}
      prepare_build
      select_configuration
      # Let Nix parse the attribute path, keeping it out of the expression
      inspect_option() {
        "''${nix_command[@]}" eval "''${eval_flags[@]}" --json \
          --apply ${lib.strings.escapeShellArg (lib.trivial.readFile ./option.nix)} \
          -- "$configuration.options.$option_path"
      }
      if [[ -n $json ]]; then
        inspect_option
      else
        inspect_option | ${jq} -r --arg name "$option_path" '
          if has("children") then .children[] | "\($name).\(.)"
          else
            "\($name) (\(.type))",
            .description,
            (if has("value") then "Value       \(.value | tojson)" else "No value defined" end),
            (if has("defaultText") then "Default     \(.defaultText)"
             elif has("default") then "Default     \(.default | tojson)" else empty end),
            (.declarations[] | "Declared in \(.)"),
            (.files[] | "Defined in  \(.)")
          end'
      fi
    '';
  };
  activate = {
    build = false;
    nix = false;
    text = ''
      ${failIf "[[ $0 != */sw/bin/darwin && $0 != */sw/bin/darwin-rebuild ]]" "run activate through a built system at sw/bin/darwin or sw/bin/darwin-rebuild"}
      system=$(readlink --canonicalize -- "''${0%/sw/bin/*}")
      ${failIf "[[ ! -x $system/activate ]]" "run activate through a built system at sw/bin/darwin or sw/bin/darwin-rebuild"}
      exec "''${as_root[@]}" "$system/activate"
    '';
  };
}
// {
  build = {
    build = true;
    rooted = false;
    text = ''
      review_system
      printf '%s\n' "$system"
    '';
  };
  switch = {
    build = true;
    rooted = true;
    text = activate false;
  };
  check = {
    build = true;
    rooted = true;
    text = ''
      review_system
      ${failIf ''! /usr/bin/grep -Fqx '# darwin: check-aware activation' "$system/activate"'' "this system does not advertise read-only activation checks, rebuild it with the current core"}
      "''${as_root[@]}" "$system/activate" --check
    '';
  };
  repl = {
    build = false;
    text = ''
      prepare_build
      select_configuration
      exec "''${nix_command[@]}" repl "''${flags[@]}" -- "$configuration"
    '';
  };
  repair = {
    build = false;
    nix = false;
    text = ''
      activation_state=${lib.strings.escapeShellArg activationPaths.state}
      ${lib.trivial.readFile ../modules/system/activation/recovery.sh}
      system=$(activation_recovery_system "$profile")
      ${failIf ''[[ ! -x $system/activate ]] || ! /usr/bin/grep -Fqx '# darwin: boot-aware activation' "$system/activate"'' "repair requires a successful generation built with boot-aware activation"}
      exec "''${as_root[@]}" "$system/activate" --boot
    '';
  };
  generations = {
    build = false;
    text = ''
      if [[ -n $profile_name && $profile_name != system && ! -e $system_profiles ]]; then exit 0; fi
      ${readGenerations}
      if [[ -z $generations ]]; then exit 0; fi
      while read -r number; do
        marker=
        if [[ $current == "''${profile##*/}-$number-link" ]]; then marker='(current)'; fi
        created=$(stat --format=%Y -- "$profile-$number-link")
        printf '%4d   %(%F %T)T   %s\n' "$number" "$created" "$marker"
      done <<< "$generations"
    '';
  };
  rollback = {
    build = false;
    text = ''
      if [[ -z $generation ]]; then
        ${readGenerations}
        generation=$generations
      fi
      ${failIf "[[ ! $generation =~ ^[1-9][0-9]*$ ]]" "select a positive generation number with --generation N"}
      if [[ ! -L $profile-$generation-link ]] \
        || ! system=$(readlink --canonicalize-existing -- "$profile-$generation-link"); then
        printf >&2 'error: cannot resolve generation %s of %s\n' "$generation" "$profile"
        exit 2
      fi
      if [[ ! -x $system/activate ]]; then
        printf >&2 'error: generation %s is not a built Darwin system\n' "$generation"
        exit 2
      fi
      ${activate true}
    '';
  };
}
