{ lib, finalAttrs }:
{
  /**
    Expose the built-in tree of setting declarations

    Paths match the options below `system.settings`, without that prefix.
    Leaves are `Setting` records. Use `module.settingsIn` to enumerate them

    # Type

    ```
    catalog :: Catalog
    ```

    # Examples
    :::{.example}
    ## `lib.darwin.settings.catalog` usage example

    ```nix
    s.catalog.applications.finder.settings.advanced.showAllFilenameExtensions
    ```

    :::
  */
  catalog = import ../../modules/system/settings/catalog {
    inherit lib;
    settingsLib = finalAttrs;
  };
  /**
    Describe every built-in setting for documentation and discovery

    Return `describe` metadata with an additional dotted `option` path
    relative to the catalog root. Descriptions include generated example
    commands

    # Type

    ```
    optionIndex :: [AttrSet]
    ```

    # Examples
    :::{.example}
    ## `lib.darwin.settings.optionIndex` usage example

    ```nix
    lib.lists.map (entry: entry.option) s.optionIndex
    ```

    :::
  */
  optionIndex = lib.lists.map (
    leaf:
    {
      option = lib.strings.concatStringsSep "." leaf.path;
    }
    // finalAttrs.describe leaf.entry
  ) (finalAttrs.module.settingsIn finalAttrs.catalog);
  /**
    Generate a macOS collection script using the built-in catalog

    Accept the arguments of `read.collect`, with `tree` defaulting to
    `catalog`. Return shell source without running it

    # Inputs

    `args`
    : Collection arguments, optionally overriding the catalog tree

    # Type

    ```
    collect :: AttrSet -> String
    ```

    # Examples
    :::{.example}
    ## `lib.darwin.settings.collect` usage example

    ```nix
    s.collect { only = "applications.finder."; }
    ```

    :::
  */
  collect = args: finalAttrs.read.collect ({ tree = finalAttrs.catalog; } // args);
  /**
    Interpret collected state using the built-in catalog and recorded
    defaults

    Accept the arguments of `read.current`, with `tree` defaulting to
    `catalog` and `recorded` to the bundled macOS default values. This
    evaluates supplied state and does not read the running machine

    # Inputs

    `args`
    : Current-state arguments, usually including `collected` and `build`

    # Type

    ```
    current :: AttrSet -> AttrSet
    ```

    # Examples
    :::{.example}
    ## `lib.darwin.settings.current` usage example

    ```nix
    s.current { collected = {}; }
    ```

    :::
  */
  current =
    args:
    finalAttrs.read.current (
      {
        tree = finalAttrs.catalog;
        recorded = ../../modules/system/settings/defaults;
      }
      // args
    );
}
