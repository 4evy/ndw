{ name, lib, ... }:
let
  inherit (lib.darwin.options) mkDefaultOption mkNullableOption;
in

{
  options =
    let
      inherit (lib) types;
      inherit (lib.options) literalExpression;
    in
    {
      name =
        mkDefaultOption lib.darwin.types.accountName name
          "Short account name, defaulting to the attribute name.";

      description =
        mkNullableOption types.nonEmptyStr ''
          Nonempty display name, usually the person’s full name, or
          `null` to let macOS choose.
        ''
        // {
          example = "Alice Q. User";
        };

      uid = mkNullableOption types.ints.unsigned ''
        Numeric user ID, required for accounts in `users.knownUsers`.
        Omit it for an existing account to look up its ID at activation.
      '';

      gid = mkDefaultOption types.ints.unsigned 20 "Numeric ID of the account’s primary group.";

      isHidden = mkDefaultOption types.bool true "Hide the account from the login screen.";

      home = mkNullableOption types.path "Home directory, with `null` using `/var/empty` for new accounts.";

      createHome = mkDefaultOption types.bool false "Create a home directory with the account.";

      shell =
        mkNullableOption (types.either types.shellPackage types.path) ''
          Login shell, with `null` preserving an existing shell or
          using `/usr/bin/false` for a new account.
        ''
        // {
          example = literalExpression "pkgs.bashInteractive";
        };

      ignoreShellProgramCheck =
        mkDefaultOption types.bool false
          "Skip the check that ndw enables the account’s custom shell.";

      packages =
        mkDefaultOption (types.listOf types.package) [ ]
          "Packages for this account, with app bundles in `~/Applications/Nix Apps`."
        // {
          example = literalExpression "lib.attrsets.attrValues { inherit (pkgs) firefox thunderbird; }";
        };
    };
}
