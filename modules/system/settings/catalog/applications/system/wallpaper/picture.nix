{
  lib,
  enum,
  assets,
}:
let
  inherit (assets) catalog systemPicture assetPicture;
in
{
  ui = "Pictures";
  description = "Picture name from System Settings, downloaded as needed.";
  value = enum (lib.attrsets.mapAttrs (name: _: name) catalog.pictures) // {
    encode = _: _: [ ];
  };
  choice =
    name:
    let
      picture = catalog.pictures.${name};
    in
    {
      provider = "com.apple.wallpaper.choice.image";
      configuration = systemPicture (
        if picture ? asset then "${picture.file}.madesktop" else "${picture.file}.heic"
      );
      downloads = lib.lists.optional (picture ? asset) (assetPicture picture);
    };
}
