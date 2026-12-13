{ lib }:
let
  inherit (lib.darwin) paths types;
in
{
  relativeFiles =
    paths.isRelativeFile "sub/a b"
    && lib.all (s: !paths.isRelativeFile s) [
      ""
      "."
      ".."
      "/abs"
      "a/"
      "a//b"
      "./a"
      "a/../b"
      "a/./b"
    ];
  accountNames =
    types.accountName.check "_service"
    && lib.all (s: !types.accountName.check s) [
      ""
      "0"
      "+501"
      "#501"
      "-n"
      "."
      ".."
      "a b"
      "a/b"
      "a:b"
    ];
  variableNames = !types.shellVariables.check { "bad-name" = null; };
}
