{ lib }:
let
  overlapAgrees =
    left: right:
    lib.lists.all (
      name:
      let
        a = left.${name};
        b = right.${name};
      in
      if lib.attrsets.isAttrs a && lib.attrsets.isAttrs b then overlapAgrees a b else a == b
    ) (lib.attrsets.attrNames (lib.attrsets.intersectAttrs left right));
  compatible =
    a: b:
    if a.op == "delete" || b.op == "delete" then
      a.op == b.op
    else if a.op == "restore" || b.op == "restore" then
      a.op == b.op && a.file == b.file
    else if a.op == "write" && b.op == "write" then
      a.value == b.value
    else if a.op == "mergeDict" && b.op == "mergeDict" then
      overlapAgrees a.entries b.entries
    else if a.op == "setMembers" && b.op == "setMembers" then
      overlapAgrees a.members b.members
    else if a.op == "writeFlags" && b.op == "writeFlags" then
      lib.trivial.bitAnd (lib.trivial.bitXor a.bits b.bits) (lib.trivial.bitAnd a.mask b.mask) == 0
    else if a.op != "write" && b.op == "write" then
      compatible b a
    else if a.op == "write" && b.op == "writeFlags" then
      lib.trivial.isInt a.value && lib.trivial.bitAnd a.value b.mask == b.bits
    else if a.op == "write" && b.op == "mergeDict" then
      lib.attrsets.isAttrs a.value && lib.attrsets.recursiveUpdate a.value b.entries == a.value
    else if a.op == "write" && b.op == "setMembers" then
      lib.lists.isList a.value
      && lib.lists.all (item: lib.lists.elem item a.value == b.members.${item}) (
        lib.attrsets.attrNames b.members
      )
    else
      false;
  identity =
    key:
    lib.strings.toJSON {
      inherit (key) scope byHost name;
      domain =
        if
          lib.lists.elem key.domain [
            "NSGlobalDomain"
            ".GlobalPreferences"
            "-g"
            "-globalDomain"
          ]
        then
          "-g"
        else
          key.domain;
    };
in
plan:
lib.lists.concatLists (
  lib.attrsets.mapAttrsToList
    (
      _: steps:
      let
        pairs = lib.lists.concatMap (
          a:
          lib.lists.map (b: { inherit a b; }) (
            lib.lists.filter (b: a.setting < b.setting && !(compatible a b)) steps
          )
        ) steps;
      in
      lib.lists.map (pair: {
        assertion = false;
        message = "darwin.settings: ${pair.a.setting} and ${pair.b.setting} configure the same preference differently (${pair.a.key.domain}.${lib.toString pair.a.key.name})";
      }) pairs
    )
    (
      lib.lists.groupBy (step: identity step.key) (
        lib.lists.filter (
          step:
          step ? key
          && lib.lists.elem step.op [
            "write"
            "delete"
            "mergeDict"
            "setMembers"
            "writeFlags"
            "restore"
          ]
        ) plan
      )
    )
)
