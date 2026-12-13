{ lib, finalAttrs }:
{
  /**
    Validate built-in catalog values and generate user and system scripts

    Throw on failed assertions and emit dependency warnings through
    `lib.trivial.warn`. Return Bash source in `{ user, system }`.
    Values are relative to the catalog root, without the `system.settings`
    module prefix

    # Inputs

    `values`
    : Nested catalog values

    # Type

    ```
    standalone :: AttrSet -> { user :: String; system :: String; }
    ```

    # Examples
    :::{.example}
    ## `lib.darwin.settings.standalone` usage example

    ```nix
    s.standalone { applications.finder.settings.advanced.showAllFilenameExtensions = true; }
    ```

    :::
  */
  standalone =
    values:
    let
      built = finalAttrs.module.standalone {
        tree = finalAttrs.catalog;
        inherit values;
      };
      failed = lib.lists.map (assertion: assertion.message) (
        built.user.assertions ++ built.system.assertions
      );
    in
    if failed != [ ] then
      throw (lib.strings.concatStringsSep "\n" failed)
    else
      lib.lists.foldr lib.trivial.warn {
        user = built.user.script;
        system = built.system.script;
      } (built.user.warnings ++ built.system.warnings);
  /**
    Generate Bash source for one built-in catalog setting

    Validate through `standalone`, then concatenate nonempty user and system
    scripts. This does not add sudo or execute the command

    # Inputs

    `optionPath`
    : Dotted path relative to the catalog root

    `value`
    : Value to configure

    # Type

    ```
    commandFor :: String -> Any -> String
    ```

    # Examples
    :::{.example}
    ## `lib.darwin.settings.commandFor` usage example

    ```nix
    s.commandFor "applications.finder.settings.advanced.showAllFilenameExtensions" true
    ```

    :::
  */
  commandFor =
    optionPath: value:
    let
      scripts = finalAttrs.standalone (
        lib.attrsets.setAttrByPath (lib.strings.splitString "." optionPath) value
      );
    in
    lib.strings.concatStringsSep "\n" (
      lib.lists.filter (script: script != "") [
        scripts.user
        scripts.system
      ]
    );
  /**
    Generate a Bash script applying built-in catalog values

    Validate through `standalone`. Place user commands first, then wrap any
    system commands in `/usr/bin/sudo /bin/bash -euc`. Run the generated
    script as the intended user in their macOS session, using Bash with
    failure handling

    # Inputs

    `values`
    : Nested catalog values

    # Type

    ```
    applyScript :: AttrSet -> String
    ```

    # Examples
    :::{.example}
    ## `lib.darwin.settings.applyScript` usage example

    ```nix
    s.applyScript { applications.finder.settings.advanced.showAllFilenameExtensions = true; }
    ```

    :::
  */
  applyScript =
    values:
    let
      scripts = finalAttrs.standalone values;
    in
    lib.strings.concatStringsSep "\n" (
      lib.lists.filter (script: script != "") [
        scripts.user
        (lib.strings.optionalString (
          scripts.system != ""
        ) "/usr/bin/sudo /bin/bash -euc ${lib.strings.escapeShellArg scripts.system}")
      ]
    );
}
