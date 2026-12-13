{ lib }:
let
  q = lib.strings.escapeShellArg;
in
{
  # systemsetup can report an error with status zero. Check the matching
  # getter, ignoring unrelated diagnostics written by the setter
  systemsetup =
    setting: value:
    let
      argument = if lib.trivial.isBool value then (if value then "on" else "off") else value;
      expected = if lib.trivial.isBool value then lib.strings.toSentenceCase argument else argument;
    in
    assert lib.asserts.assertMsg (lib.lists.elem setting [
      "networktimeserver"
      "remoteappleevents"
      "timezone"
      "usingnetworktime"
      "wakeonnetworkaccess"
    ]) "Unknown systemsetup setting";
    assert lib.asserts.assertMsg (
      lib.strings.match "[^-[:cntrl:]][^[:cntrl:]]*" argument != null
    ) "Expected a nonempty systemsetup value without a leading dash or control characters";
    ''
      if ! /usr/sbin/systemsetup -set${setting} ${q argument} >/dev/null \
        || ! actual=$(/usr/sbin/systemsetup -get${setting}) \
        || [[ $actual != *": "${q expected} ]]; then
        printf >&2 'error: systemsetup could not set %s to %s\n' ${setting} ${q argument}
        exit 1
      fi
    '';

  /**
    Generate a command reading one value from `pmset -g custom`

    Match the power source and key literally, including spaces

    Evaluation returns shell source. Execution requires macOS and the intended
    user or root context

    # Inputs

    `source`
    : Power-source section name without the trailing colon

    `key`
    : Power-management key

    # Type

    ```
    pmsetValue :: String -> String -> String
    ```

    # Examples
    :::{.example}
    ## `lib.darwin.settings.live.pmsetValue` usage example

    ```nix
    s.live.pmsetValue "Battery Power" "displaysleep"
    ```

    :::
  */
  pmsetValue =
    source: key:
    lib.strings.removeSuffix "\n" ''
      /usr/bin/pmset -g custom | source=${q "${source}:"} key=${q key} /usr/bin/awk '
        /^[^[:space:]]/ { found = ($0 == ENVIRON["source"]); next }
        found && $1 == ENVIRON["key"] { print $2 }
      '
    '';
}
