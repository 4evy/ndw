{
  lib,
  script,
  quietly,
}:
let
  q = lib.strings.escapeShellArg;
in
{
  /**
    Generate a command selecting automatic, light, or dark appearance

    Use the native appearance helper. If it reports a deferred change, write the
    corresponding global preferences as a fallback

    Evaluation returns shell source. Execution requires macOS and the intended
    user or root context

    # Inputs

    `automatic`
    : Whether to follow automatic appearance

    `dark`
    : Manual dark-mode choice, defaulting to false

    # Type

    ```
    appearance :: { automatic :: Bool; dark? :: Bool; } -> String
    ```

    # Examples
    :::{.example}
    ## `lib.darwin.settings.live.appearance` usage example

    ```nix
    s.live.appearance { automatic = false; dark = true; }
    ```

    :::
  */
  appearance =
    {
      automatic,
      dark ? false,
    }:
    "/bin/bash -euc "
    + q ''
      result=$(${
        script "appearance" (
          lib.lists.map lib.trivial.boolToString [
            automatic
            dark
          ]
        )
      })
      if [ "$result" = deferred ]; then
        ${
          if automatic then
            ''
              /usr/bin/defaults write -g AppleInterfaceStyleSwitchesAutomatically -bool true
            ''
          else
            ''
              /usr/bin/defaults delete -g AppleInterfaceStyleSwitchesAutomatically 2>/dev/null || true
              ${
                if dark then
                  ''
                    /usr/bin/defaults write -g AppleInterfaceStyle Dark
                  ''
                else
                  ''
                    /usr/bin/defaults delete -g AppleInterfaceStyle 2>/dev/null || true
                  ''
              }
            ''
        }
      fi
    '';

  /**
    Generate a command invoking a CoreBrightness client method

    Discard standard output. The runtime helper accepts
    `CBTrueToneClient.setEnabled`, `CBBlueLightClient.setMode`, and
    `CBBlueLightClient.setStrengthCommit`, with one boolean, one number, and a
    number plus boolean respectively

    Evaluation returns shell source. Execution requires macOS and the intended
    user or root context

    # Inputs

    `client`
    : Native client class name

    `method`
    : Method selector used by the helper

    `arguments`
    : Boolean, numeric, or string arguments

    # Type

    ```
    coreBrightness :: String -> String -> [Any] -> String
    ```

    # Examples
    :::{.example}
    ## `lib.darwin.settings.live.coreBrightness` usage example

    ```nix
    s.live.coreBrightness "CBTrueToneClient" "setEnabled" [ true ]
    ```

    :::
  */
  coreBrightness =
    client: method: arguments:
    quietly "brightness" (
      [
        client
        method
      ]
      ++ lib.lists.map (
        value:
        if lib.trivial.isBool value then
          lib.trivial.boolToString value
        else if lib.trivial.isFloat value then
          lib.strings.toJSON value
        else
          lib.toString value
      ) arguments
    );
}
