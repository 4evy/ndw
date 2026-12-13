{ lib }:
let
  q = lib.strings.escapeShellArg;
  catalog = lib.trivial.importJSON ./wallpapers.json;
  fileURL =
    path:
    "file://"
    + lib.strings.concatMapStringsSep "/" lib.strings.escapeURL (lib.strings.splitString "/" path);
in
{
  inherit catalog fileURL;

  # Give local wallpapers a store-safe name and keep the file extension
  inStore =
    path:
    if lib.filesystem.isPath path then
      let
        extension = lib.lists.last (lib.strings.splitString "." (lib.filesystem.baseNameOf path));
      in
      "${lib.sources.cleanSourceWith {
        src = path;
        name =
          "wallpaper" + lib.strings.optionalString (lib.filesystem.pathIsRegularFile path) ".${extension}";
      }}"
    else
      path;

  aerialVideo = video: {
    inherit (video) url;
    to = "Library/Application Support/com.apple.wallpaper/aerials/videos/${video.id}.mov";
  };
  assetPicture = picture: {
    inherit (picture) url;
    to = "Library/Application Support/com.apple.mobileAssetDesktop/${picture.asset}.heic";
    member = "AssetData/${picture.asset}.heic";
  };
  tahoeVideo =
    name:
    let
      words = lib.strings.match "([a-z]+)([A-Z][a-z]+)" name;
    in
    {
      url = catalog.tahoe.${name};
      to = "Library/Containers/com.apple.NeptuneOneExtension/Data/Library/Application Support/Videos/Tahoe ${lib.strings.toSentenceCase (lib.lists.head words)} ${lib.lists.last words}.mov";
    };
  # only apps Apple entitles can have macOS install an asset, which is what
  # System Settings checks
  pressDownload = name: dynamic: ''
    [ -d /System/Library/AssetsV2/com_apple_MobileAsset_DesktopPicture/${q (lib.strings.removeSuffix ".zip" (lib.filesystem.baseNameOf dynamic.url))}.asset ] \
      || echo ${q "darwin.settings: select Download for ${name} in Wallpaper to mark the active wallpaper as downloaded"} >&2
  '';
  systemPicture = file: {
    type = "systemDesktopPicture";
    url.relative = fileURL "/System/Library/Desktop Pictures/${file}";
  };
}
