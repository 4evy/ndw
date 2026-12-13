{ lib, settingsScripts }:
let
  # JXA is reserved for framework calls that have no command-line interface
  script =
    name: args:
    "/usr/bin/osascript -l JavaScript ${settingsScripts}/live/${name}.js ${lib.strings.escapeShellArgs args}";
  quietly = name: args: "${script name args} >/dev/null";
in
import ./display.nix { inherit lib script quietly; }
// import ./system.nix { inherit lib; }
// { wallpaper = import ./wallpaper.nix { inherit lib settingsScripts; }; }
// {
  inherit (import ./preferences.nix { inherit lib; }) setMembers mergeDict;

  /**
    Generate a command setting the recent-items count through the native helper

    Evaluation returns shell source. Execution requires macOS and the intended
    user or root context

    # Inputs

    `amount`
    : Nonnegative item count, validated by the runtime helper

    # Type

    ```
    recentItems :: Int -> String
    ```

    # Examples
    :::{.example}
    ## `lib.darwin.settings.live.recentItems` usage example

    ```nix
    s.live.recentItems 10
    ```

    :::
  */
  recentItems = amount: quietly "recent" [ (lib.toString amount) ];

  /**
    Generate a command replacing enabled input sources

    Pass input source identifiers as literal arguments to the native helper.
    Require at least one installed keyboard input source at execution time

    Evaluation returns shell source. Execution requires macOS and the intended
    user or root context

    # Inputs

    `ids`
    : Nonempty list of installed input source identifiers

    # Type

    ```
    inputSources :: [String] -> String
    ```

    # Examples
    :::{.example}
    ## `lib.darwin.settings.live.inputSources` usage example

    ```nix
    s.live.inputSources [ "com.apple.keylayout.US" ]
    ```

    :::
  */
  inputSources = ids: quietly "input" ([ "set" ] ++ ids);
  /**
    Generate a command listing enabled input source identifiers

    The runtime helper prints a JSON array

    Evaluation returns shell source. Execution requires macOS and the intended
    user or root context

    # Type

    ```
    enabledInputSources :: String
    ```

    # Examples
    :::{.example}
    ## `lib.darwin.settings.live.enabledInputSources` usage example

    ```nix
    s.live.enabledInputSources
    ```

    :::
  */
  enabledInputSources = script "input" [ "list" ];
}
