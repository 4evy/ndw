{ lib }:
lib.fixedPoints.fix (finalAttrs: {
  /**
    Module option type for values accepted by `lib.darwin.shell.doubleQuote`

    Accept strings, paths, integers, floats, and booleans. Null values are not
    accepted by this type

    # Type

    ```
    shellValue :: OptionType
    ```

    # Examples
    :::{.example}
    ## `lib.darwin.types.shellValue` usage example

    ```nix
    shellValue.check true
    => true
    shellValue.check null
    => false
    ```

    :::
  */
  shellValue = lib.types.oneOf (
    lib.attrsets.attrVals [
      "str"
      "path"
      "int"
      "float"
      "bool"
    ] lib.types
  );

  # id accepts a bare UID, sudo accepts #UID and dscl interprets path
  # components. Require a short name with the same meaning to all three
  accountName = lib.types.addCheck lib.types.nonEmptyStr (
    name:
    lib.strings.match "[^#/:[:space:][:cntrl:]-][^/:[:space:][:cntrl:]]*" name != null
    && lib.strings.match "[+]?[0-9]+" name == null
    && name != "."
    && name != ".."
  );

  /**
    Module option type for shell variables with POSIX names and nullable
    `shellValue` values

    Keep values lazy so module definitions may refer to other variables. Null
    values are accepted for omission by `lib.darwin.shell.exportAll`. All
    attribute names must be valid, including those with null values

    # Type

    ```
    shellVariables :: OptionType
    ```

    # Examples
    :::{.example}
    ## `lib.darwin.types.shellVariables` usage example

    ```nix
    options.session.variables = lib.options.mkOption {
      type = shellVariables;
      default = {};
    };
    ```

    :::
  */
  shellVariables = lib.types.addCheck (lib.types.lazyAttrsOf (
    lib.types.nullOr finalAttrs.shellValue
  )) (values: lib.lists.all lib.strings.isValidPosixName (lib.attrsets.attrNames values));
})
