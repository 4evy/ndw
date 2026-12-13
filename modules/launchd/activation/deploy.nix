{
  config,
  lib,
  context,
}:
let
  command = lib.strings.escapeShellArgs;
  managedAgent = item: item.kind == "agents" && lib.lists.elem item.user config.users.knownUsers;
  check = item: ''
    (
      ${context item}
      /usr/bin/plutil -lint -- "$source" >/dev/null
      ${lib.strings.optionalString (item.restore != null) ''
        /usr/bin/plutil -lint -- ${command [ item.restore ]} >/dev/null
        restore_label=$(/usr/bin/plutil -extract Label raw -o - -- ${command [ item.restore ]})
        if [[ $restore_label != "$label" ]]; then
          printf >&2 'error: replacement plist must retain label %s\n' "$label"
          exit 2
        fi
      ''}
      ${lib.strings.optionalString (item.kind == "daemons") ''
        if ! /bin/launchctl print "$domain" >/dev/null; then
          printf >&2 'error: launchd domain %s is unavailable for job %s\n' "$domain" "$label"
          exit 2
        fi
      ''}
      if [[ -e $target || -L $target ]] && ! launchd_equal "$source" "$target"; then
        if [[ -z $previous ]] || ! launchd_equal "$previous" "$target"; then
          printf >&2 'error: refusing to overwrite unmanaged job %s\n' "$target"
          exit 2
        fi
      fi
      if [[ -z $previous && ! -e $target ]] && "''${launch[@]}" print "$domain/$label" >/dev/null 2>&1; then
        printf >&2 'error: refusing to replace loaded unmanaged job %s\n' "$domain/$label"
        exit 2
      fi
    )
  '';
in
{
  # A managed account may only exist after the users step. Repeat its
  # ownership checks before installing anything into the new home
  preflight =
    item:
    if managedAgent item then
      ''
        if id --user -- ${command [ item.user ]} >/dev/null 2>&1; then
          ${check item}
        fi
      ''
    else
      check item;
  # TODO: Verify deferred agents across a real logout and login
  apply = item: ''
    (
      ${lib.strings.optionalString (managedAgent item) (check item)}
      ${context item}
      /bin/launchctl ${if item.disabled then "disable" else "enable"} "$enableDomain/$label"
      ${lib.strings.optionalString (item.kind == "agents") ''
        if ! /bin/launchctl print "$domain" >/dev/null 2>&1; then
          if ! launchd_installed "$source" "$target" "$owner"; then
            "''${prepare[@]}" "$directory"
            "''${install[@]}" "$source" "$target"
          fi
          ${lib.strings.optionalString (!item.disabled) ''
            printf 'Deferring launchd job %s until its domain is available\n' "$domain/$label"
          ''}
          exit 0
        fi
      ''}
      ${
        if !item.load then
          ''
            # Unload both disabled jobs and jobs deferred to boot or login
            if "''${launch[@]}" print "$domain/$label" >/dev/null 2>&1; then
              launchd_bootout ${lib.strings.escapeShellArg item.user} "$domain/$label"
            fi
            if ! launchd_installed "$source" "$target" "$owner"; then
              "''${prepare[@]}" "$directory"
              "''${install[@]}" "$source" "$target"
            fi
          ''
        else
          ''
            if ! launchd_equal "$source" "$target" || ! "''${launch[@]}" print "$domain/$label" >/dev/null 2>&1; then
              if "''${launch[@]}" print "$domain/$label" >/dev/null 2>&1; then
                launchd_bootout ${lib.strings.escapeShellArg item.user} "$domain/$label"
              fi
              "''${prepare[@]}" "$directory"
              "''${install[@]}" "$source" "$target"
              # Bootstrap success means submission, not service readiness or
              # sustained health. Those properties need job-specific checks
              if ! "''${launch[@]}" bootstrap "$domain" "$target"; then
                ${lib.strings.optionalString (item.kind == "agents") ''
                  if ! /bin/launchctl print "$domain" >/dev/null 2>&1; then
                    printf 'Deferring launchd job %s until its domain returns\n' "$domain/$label"
                    exit 0
                  fi
                ''}
                printf >&2 'error: failed to bootstrap launchd job %s\n' "$domain/$label"
                if "''${launch[@]}" print "$domain/$label" >/dev/null 2>&1; then
                  if ! launchd_bootout ${lib.strings.escapeShellArg item.user} "$domain/$label"; then
                    printf >&2 'error: failed to remove partially bootstrapped job %s\n' "$domain/$label"
                    exit 1
                  fi
                fi
                if [[ -n $previous ]]; then
                  previous_domain=$(jq --raw-output '.domain' <<< "$entry")
                  ${lib.strings.optionalString (
                    item.kind == "agents"
                  ) ''previous_domain="$previous_domain/$uid"''}
                  "''${install[@]}" "$previous" "$target"
                  if ! launchd_restore ${lib.strings.escapeShellArg item.user} "$previous_domain" "$enableDomain" "$label" "$previous" "$target"; then
                    printf >&2 'error: failed to restore launchd job %s\n' "$previous_domain/$label"
                  fi
                elif launchd_equal "$source" "$target"; then
                  launchd_remove ${lib.strings.escapeShellArg item.user} "$target"
                fi
                exit 1
              fi
            elif ! launchd_installed "$source" "$target" "$owner"; then
              "''${prepare[@]}" "$directory"
              "''${install[@]}" "$source" "$target"
            fi
          ''
      }
    )
  '';
}
