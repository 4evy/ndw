{
  config,
  lib,
  pkgs,
  determinate,
  ...
}:
let
  inherit (lib.darwin.options) mkDefaultOption;
  inherit (import ./paths.nix { inherit lib; }) runtimePath checkFile;
  cfg = config.determinateNix;
  # Reuse the pinned Darwin registry interface, including flake input metadata
  # Only import declarations so that ndw retains ownership of the services
  upstream = (determinate.darwinModules.default { inherit config lib pkgs; }).options.determinateNix;
  t = lib.types;
  singleLine = t.addCheck t.str (value: lib.strings.match "[^\r\n]*" value != null);
  atom = t.oneOf (
    lib.attrsets.attrVals [
      "bool"
      "int"
      "float"
      "singleLine"
      "path"
      "package"
    ] (t // { inherit singleLine; })
  );
  valueString =
    value:
    if lib.trivial.isBool value then
      lib.trivial.boolToString value
    else if lib.trivial.isFloat value then
      lib.strings.floatToString value
    else if lib.filesystem.isPath value then
      "${value}"
    else if lib.lists.isList value then
      lib.strings.concatMapStringsSep " " valueString value
    else
      lib.toString value;
  settings = lib.attrsets.mapAttrs (
    name: value:
    let
      base = lib.strings.removePrefix "extra-" name;
    in
    assert lib.asserts.assertMsg (
      base != "access-tokens" || value == [ ] || value == ""
    ) "Use a private runtime include for access-tokens";
    assert lib.asserts.assertMsg (
      base != "secret-key-files"
      || lib.lists.all (key: runtimePath.check key && lib.strings.match "[^[:space:]]+" key != null) (
        lib.lists.toList value
      )
    ) "Use absolute runtime paths outside the Nix store for secret-key-files";
    value
  ) (lib.attrsets.filterAttrs (_: value: value != null) cfg.customSettings);
  # Nix requires extra-* settings after their base setting
  render =
    extra:
    lib.generators.toKeyValue { mkKeyValue = name: value: "${name} = ${value}"; } (
      lib.attrsets.mapAttrs (_: valueString) (
        lib.attrsets.filterAttrs (name: _: lib.strings.hasPrefix "extra-" name == extra) settings
      )
    );
  reserved = [
    "bash-prompt-prefix"
    "external-builders"
    "nix-path"
    "netrc-file"
    "ssl-cert-file"
    "upgrade-nix-store-path-url"
  ];
  # Check the final text too, including fragments appended by other modules
  text = config.environment.files."nix/nix.custom.conf".text;
  lines = lib.strings.splitString "\n" text;
  containsTokens = lib.lists.any (
    line:
    lib.strings.match "[[:space:]]*(extra-)?access-tokens[[:space:]]*=[[:space:]]*[^[:space:]#].*" line
    != null
  ) lines;
  signingKeys = lib.lists.concatMap (name: lib.lists.toList (settings.${name} or [ ])) [
    "secret-key-files"
    "extra-secret-key-files"
  ];
  customConfig = pkgs.writeTextFile {
    name = "nix.custom.conf";
    text =
      assert lib.asserts.assertMsg (
        !containsTokens
      ) "Keep access-tokens out of the public nix.custom.conf and use a private runtime include";
      text;
    checkPhase = ''
      ln -s "$out" nix.conf
      if ! diagnostics=$(NIX_CONF_DIR=$PWD NIX_USER_CONF_FILES=/dev/null NIX_CONFIG="" \
        ${cfg.package}/bin/nix --extra-experimental-features nix-command \
        config show --json 2>&1 >/dev/null); then
        printf >&2 '%s\n' "$diagnostics"
        exit 1
      fi
      if [[ -n $diagnostics ]]; then
        printf >&2 '%s\n' "$diagnostics"
        exit 1
      fi
    '';
  };
in
{
  options.determinateNix = {
    inherit (upstream) registry;
    envVars =
      mkDefaultOption lib.darwin.types.shellVariables { }
        "Public shell environment variables for Nix clients.";
    customSettings =
      mkDefaultOption (t.attrsOf (t.nullOr (t.either atom (t.listOf atom)))) { } ''
        Public Nix settings for `/etc/nix/nix.custom.conf`.

        Reference credentials by runtime path.
      ''
      // {
        example = lib.options.literalExpression ''
          {
            builders-use-substitutes = true;
            extra-experimental-features = [ "parallel-eval" ];
            extra-substituters = [ "https://cache.example.org" ];
          }
        '';
      };
  };

  config = lib.modules.mkIf cfg.enable {
    assertions = [
      {
        assertion = lib.lists.all (
          name:
          lib.strings.match "[a-zA-Z][a-zA-Z0-9-]*" name != null
          && name != "include"
          && !lib.lists.elem (lib.strings.removePrefix "extra-" name) reserved
          && lib.strings.match "[^\r\n#]*" (valueString settings.${name}) != null
        ) (lib.attrsets.attrNames settings);
        message = "Use single-line names and values in determinateNix.customSettings and omit settings Nixd manages";
      }
    ];
    environment.variables = cfg.envVars;
    # Nix reads the system registry before the global flake-registry
    environment.files."nix/registry.json" = lib.modules.mkIf (cfg.registry != { }) {
      text = lib.strings.toJSON {
        version = 2;
        flakes = lib.attrsets.mapAttrsToList (_: entry: {
          inherit (entry) from to exact;
        }) cfg.registry;
      };
    };
    environment.files."nix/nix.custom.conf" = {
      text = render false + render true;
      source = customConfig;
    };
    system.activation.steps.determinate.checks =
      lib.strings.concatMapStringsSep "\n" (checkFile "Nix signing key")
        signingKeys;
  };
}
