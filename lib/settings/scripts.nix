{
  lib,
  coreutils,
  linkFarm,
  writeTextFile,
}:
let
  javascript = [ ./preferences.js ] ++ lib.filesystem.listFilesRecursive ./live;
  checkedJavaScript =
    lib.attrsets.genAttrs' (lib.lists.filter (lib.strings.hasSuffix ".js") javascript)
      (
        source:
        lib.attrsets.nameValuePair (lib.strings.removePrefix "${lib.toString ./.}/" (lib.toString source))
          (writeTextFile {
            name = lib.filesystem.baseNameOf source;
            text = lib.trivial.readFile source;
            checkPhase = ''
              /usr/bin/osacompile -l JavaScript -o "$TMPDIR/compiled.scpt" "$target"
            '';
          })
      );
in
linkFarm "darwin-settings-scripts" (
  checkedJavaScript
  // {
    # Exact file replacement must reject directory destinations atomically
    "bin/mv" = lib.meta.getExe' coreutils "mv";
  }
)
