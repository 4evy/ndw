{ lib }:
let
  # The JSON keys are record names. The advertised SMB names can differ
  shares = ''
    records=$(/usr/sbin/sharing -l -f json) || exit 1
    shares=$(/usr/bin/jq -ces '
      if length != 1 or (.[0] | type) != "object" then
        error("expected one share point listing")
      else .[0] end
      | to_entries
      | if any(.[];
          (.key == "" or (.key | startswith("-"))) or
          (.value.path | startswith("/") | not) or
          (.value.smb_name | type != "string") or
          (.value.smb_shared != 0 and .value.smb_shared != 1))
        then error("invalid share point record") else . end
      | if length != (unique_by(.value.path) | length)
        then error("multiple share points for the same path") else . end
      | map({key: .value.path, value: (.value + {record: .key})})
      | from_entries
    ' <<< "$records") || exit 1
  '';
  validName = name: name != "" && !lib.strings.hasPrefix "-" name && !lib.strings.hasInfix "/" name;
  validPath =
    path:
    lib.strings.hasPrefix "/" path
    && lib.darwin.paths.isRelativeFile (lib.strings.removePrefix "/" path);
in
{
  reads.command = shares + ''
    /usr/bin/jq -c 'map_values(select(.smb_shared == 1) | .smb_name)' <<< "$shares"
  '';
  apply =
    folders:
    assert lib.asserts.assertMsg (lib.lists.all validPath (
      lib.attrsets.attrNames folders
    )) "Shared folders must be absolute, normalized paths below /";
    assert lib.asserts.assertMsg (lib.lists.all validName (
      lib.attrsets.attrValues folders
    )) "Share names must be nonempty, contain no slash and not start with a dash";
    assert lib.asserts.assertMsg (lib.lists.allUnique (
      lib.attrsets.attrValues folders
    )) "Share names must be unique";
    ''
      (
        set -eo pipefail
        ${lib.strings.concatMapStrings (path: ''
          if [[ ! -d ${lib.strings.escapeShellArg path} ]]; then
            printf >&2 'Missing shared directory: %s\n' ${lib.strings.escapeShellArg path}
            exit 1
          fi
        '') (lib.attrsets.attrNames folders)}
        ${shares}
        # Finish additions and edits before removing any unlisted records
        /usr/bin/jq --raw-output0 --argjson wanted ${lib.strings.escapeShellArg (lib.strings.toJSON folders)} '
          . as $current
          | ($wanted | to_entries[] | . as {key: $path, value: $name}
              | $current[$path] as $old
              | if $old == null then "add", $path, $name
                elif $old.smb_shared == 0 then "enable", $old.record, $name
                elif $old.smb_name != $name then "rename", $old.record, $name
                else empty end),
            (to_entries[] | select(.value.smb_shared == 1 and $wanted[.key] == null) | "remove", .value.record, "")
        ' <<< "$shares" |
        while IFS= read -r -d "" action && IFS= read -r -d "" target && IFS= read -r -d "" name; do
          case "$action" in
            add) /usr/sbin/sharing -a "$target" -n "$name" -S "$name" -g 000 ;;
            enable) /usr/sbin/sharing -e "$target" -S "$name" -s 001 -g 000 ;;
            rename) /usr/sbin/sharing -e "$target" -S "$name" ;;
            remove) /usr/sbin/sharing -r "$target" ;;
          esac
        done
      )
    '';
}
