{ config, lib }:
let
  cfg = config.launchd;
  command = lib.strings.escapeShellArgs;
  lines = lib.strings.concatStringsSep "\n";
  environments = {
    system = {
      owner = "";
      variables = cfg.system.environment.variables;
    };
    user = {
      owner = config.system.primary.user;
      variables = cfg.environment.variables;
    };
  };
in
{
  set = lib.attrsets.mapAttrs (
    scope: environment:
    lines (
      lib.attrsets.mapAttrsToList (
        name: value:
        let
          run =
            args:
            if environment.owner == "" then command args else lib.darwin.shell.asUser environment.owner args;
        in
        lib.strings.optionalString (scope == "user") ''
          # getenv succeeds without output for an unset variable. A sentinel
          # preserves its output newline, distinguishing an empty value and
          # retaining trailing newlines in configured values
          if ! launchd_current_value=$(${
            run [
              "/bin/launchctl"
              "getenv"
              name
            ]
          } && printf .) \
            || [[ $launchd_current_value != ${lib.strings.escapeShellArg (value + "\n.")} ]]; then
            launchd_user_environment_changed=true
          fi
        ''
        + run [
          "/bin/launchctl"
          "setenv"
          name
          value
        ]
      ) environment.variables
    )
  ) environments;
  unset = lib.attrsets.mapAttrsToList (scope: environment: ''
    while IFS= read -r -d "" owner && IFS= read -r -d "" key; do
      if [[ -n $owner ]] && ! id --user -- "$owner" >/dev/null 2>&1; then
        printf >&2 'warning: keeping environment for unavailable user %s\n' "$owner"
        continue
      fi
      ${lib.strings.optionalString (scope == "user" && environment.owner != null) ''
        if [[ $owner == ${lib.strings.escapeShellArg environment.owner} ]]; then
          if ! launchd_current_value=$(launchd_launch "$owner" getenv "$key" && printf .) \
            || [[ $launchd_current_value != . ]]; then
            launchd_user_environment_changed=true
          fi
        fi
      ''}
      launchd_launch "$owner" unsetenv "$key"
    done < <(jq --raw-output0 ${
      command [
        "--arg"
        "owner"
        (if environment.owner == null then "" else environment.owner)
        "--argjson"
        "keys"
        (lib.strings.toJSON (lib.attrsets.attrNames environment.variables))
        (
          let
            previousOwner = if scope == "system" then ''""'' else ''.owner // ""'';
          in
          ''
            [.[] | (${previousOwner}) as $previousOwner
            | .${scope} | keys[]
            | select($previousOwner != $owner or (. as $key | $keys | index($key) | not))
            | [$previousOwner, .]] | unique[] | .[]
          ''
        )
      ]
    } <<< "$launchd_previous_environments")
  '') environments;
}
