{
  lib,
  kinds,
  normalize,
  problemsOf,
  setWallpaper,
}:
let
  inherit (lib.darwin.options) mkDefaultOption;
  chosen = space: lib.attrsets.filterAttrs (_: value: value != null) space;
in
{
  ui = "Show on all Spaces";
  description = "Wallpaper overrides by desktop number in Mission Control.";
  value = {
    kind = "wallpaper";
    type = lib.types.attrsOf (
      lib.types.submodule {
        options = lib.attrsets.mapAttrs (
          _: kind: mkDefaultOption (lib.types.nullOr kind.value.type) null kind.description
        ) kinds;
      }
    );
    choices = [ ];
    examples = [
      {
        "1".photo = "/Users/me/Pictures/wallpaper.jpg";
        "2".color = "Plum";
      }
    ];
    encode = _: _: [ ];
    fromName = lib.strings.fromJSON;
  };
  apply =
    value:
    setWallpaper {
      spaces = lib.attrsets.mapAttrs (
        _: space:
        let
          kind = lib.lists.head (lib.attrsets.attrNames (chosen space));
        in
        kinds.${kind}.choice (normalize kinds.${kind} space.${kind})
      ) value;
    };
  problems =
    value:
    lib.lists.concatLists (
      lib.attrsets.mapAttrsToList (
        number: space:
        let
          set = lib.attrsets.attrNames (chosen space);
        in
        lib.lists.optional (
          lib.strings.match "[1-9][0-9]*" number == null
        ) "\"${number}\" isn't the number of a Desktop"
        ++ lib.lists.optional (
          lib.lists.length set != 1
        ) "Desktop ${number} needs one wallpaper, not ${lib.toString (lib.lists.length set)}"
        ++ lib.lists.map (problem: "Desktop ${number}'s ${problem}") (
          lib.lists.concatMap (
            kind: lib.lists.map (problem: "${kind}: ${problem}") (problemsOf kind space.${kind})
          ) set
        )
      ) value
    );
}
