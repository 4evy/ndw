# nix-env takes a write lock even for --list-generations. Inspect the links
# as the caller and leave profile changes to the locked activator
lib:
let
  profile = builtins.getEnv "DARWIN_PROFILE";
  current = builtins.getEnv "DARWIN_CURRENT";
  action = builtins.getEnv "DARWIN_ACTION";
  entries = lib.filesystem.readDir (lib.filesystem.dirOf profile);
  name = lib.filesystem.baseNameOf profile;
  parse =
    file:
    let
      parts = lib.strings.match "(.*)-([1-9][0-9]*)-link" file;
    in
    if parts != null && lib.lists.head parts == name && (entries.${file} or null) == "symlink" then
      [ (lib.strings.toInt (lib.lists.last parts)) ]
    else
      [ ];
  generations = lib.lists.sort lib.trivial.lessThan (
    lib.lists.concatMap parse (lib.attrsets.attrNames entries)
  );
  selected = parse current;
  previous = lib.lists.filter (number: number < lib.lists.head selected) generations;
in
if action == "generations" then
  lib.strings.concatMapStringsSep "\n" lib.toString generations
else if selected == [ ] then
  throw "cannot identify the current generation, select one with --generation N"
else if previous == [ ] then
  throw "no previous generation, select one with --generation N"
else
  lib.toString (lib.lists.last previous)
