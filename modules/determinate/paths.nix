{ lib }:
let
  # These names are serialized to public files, so never coerce a Nix path
  # or a string carrying a store dependency
  runtimePath =
    lib.types.addCheck lib.types.str (
      path:
      !lib.hasContext path
      && lib.strings.hasPrefix "/" path
      && lib.darwin.paths.isRelativeFile (lib.strings.removePrefix "/" path)
      && lib.strings.match ".*[[:cntrl:]].*" path == null
      && lib.strings.match "/nix/store(/.*)?" (lib.strings.toLower path) == null
    )
    // {
      description = "absolute runtime path outside the Nix store";
    };
  parents = path: if path == "/" then [ ] else parents (lib.filesystem.dirOf path) ++ [ path ];
in
{
  inherit runtimePath;
  checkDirectory =
    directory:
    lib.strings.concatMapStringsSep "\n" (
      path:
      let
        arg = lib.strings.escapeShellArg path;
        inherit (lib.darwin.shell) failIf;
      in
      ''
        if [[ -e ${arg} || -L ${arg} ]]; then
          ${failIf "[[ -L ${arg} || ! -d ${arg} ]]" "Expected a real directory: ${path}"}
          determinate_owner=$(stat --format=%u -- ${arg})
          determinate_mode=$(stat --format=%a -- ${arg})
          ${failIf "[[ $determinate_owner != 0 ]] || (( 8#$determinate_mode & 0022 ))" "Expected a root-owned directory writable only by root: ${path}"}
        fi
      ''
    ) (parents directory);
  checkFile =
    kind: path:
    let
      arg = lib.strings.escapeShellArg path;
      inherit (lib.darwin.shell) failIf;
    in
    ''
      ${failIf "[[ ! -f ${arg} ]]" "${kind} must be a regular file: ${path}"}
      determinate_file=$(readlink --canonicalize-existing -- ${arg})
      ${failIf "[[ \${determinate_file,,} == /nix/store/* ]]" "${kind} must resolve outside the Nix store: ${path}"}
    '';
}
