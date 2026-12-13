{ name, lib, ... }:
let
  inherit (lib.darwin.options) mkDefaultOption;
in

{
  options =
    let
      inherit (lib) types;
      inherit (lib.options) mkOption;
    in
    {
      name = mkDefaultOption types.str name "Group name, defaulting to the attribute name.";

      gid = mkOption {
        type = types.ints.unsigned;
        description = "Numeric group ID.";
      };

      members =
        mkDefaultOption (types.listOf lib.darwin.types.accountName) [ ]
          "Account names to include in this group.";

      description = mkDefaultOption types.str "" "Display description for the group.";
    };
}
