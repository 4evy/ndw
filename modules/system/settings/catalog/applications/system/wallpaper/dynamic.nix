{
  lib,
  options,
  assets,
}:
let
  inherit (options)
    choice
    onlyFor
    oneOf
    picker
    ;
  inherit (assets)
    catalog
    aerialVideo
    tahoeVideo
    systemPicture
    assetPicture
    pressDownload
    ;
  inherit (lib.darwin.options) mkDefaultOption;
  # the solar sets call Automatic "Dynamic"
  appearances = {
    Automatic = "automatic";
    Dynamic = "automatic";
    Light = "light";
    Dark = "dark";
  };
  macintoshColors = {
    Spectrum = "spectrum";
    Random = "random";
    Accent = "accent";
    Green = "green";
    Yellow = "yellow";
    Orange = "orange";
    Red = "red";
    Purple = "purple";
    Blue = "blue";
    Gray = "gray";
    "Dark Gray" = "darkGray";
  };
  goldenGate = "17647EAB-8357-48B0-BCD6-B892194267C5";
  dynamicWallpapers = [
    "Golden Gate"
    "Tahoe"
    "Sequoia"
    "Sonoma"
    "Macintosh"
  ]
  ++ lib.attrsets.attrNames catalog.dynamic;
in
{
  ui = "Dynamic Wallpapers";
  description = ''
    Dynamic wallpaper by name from System Settings, optionally
    with appearance and color.
  '';
  value = choice {
    name = lib.types.enum dynamicWallpapers;
    names = "name";
    examples = [
      "Tahoe"
      {
        name = "Macintosh";
        appearance = "Dark";
        color = "Blue";
      }
    ];
    options = {
      name = mkDefaultOption (lib.types.enum dynamicWallpapers) null "Dynamic wallpaper name.";
      appearance =
        mkDefaultOption (oneOf appearances) "Automatic"
          "Light or Dark appearance, or Automatic to follow the system or sun.";
    };
    only.color = onlyFor "Macintosh" (
      name: name == "Macintosh"
    ) (oneOf macintoshColors) "Spectrum" "Color scheme";
  };
  choice =
    wallpaper:
    let
      appearance = appearances.${wallpaper.appearance};
      dynamic = catalog.dynamic.${wallpaper.name};
    in
    if wallpaper.name == "Golden Gate" then
      let
        variant = catalog.goldenGate.${appearance} or null;
      in
      {
        provider = "com.apple.wallpaper.choice.aerials";
        configuration.assetID = if variant == null then goldenGate else variant.id;
        options.aerialVariant = picker (if variant == null then "automatic" else variant.id);
        downloads = lib.lists.map aerialVideo (
          if variant == null then lib.attrsets.attrValues catalog.goldenGate else [ variant ]
        );
      }
    else if wallpaper.name == "Tahoe" then
      {
        provider = "com.apple.NeptuneOneExtension";
        options.appearance = picker appearance;
        downloads = lib.lists.map tahoeVideo (
          lib.lists.filter (name: appearance == "automatic" || lib.strings.hasPrefix appearance name) (
            lib.attrsets.attrNames catalog.tahoe
          )
        );
      }
    else if catalog.dynamic ? ${wallpaper.name} then
      {
        provider = "com.apple.wallpaper.choice.dynamic";
        configuration = systemPicture "${dynamic.file}.madesktop";
        options.style = picker (
          if appearance == "automatic" && dynamic.solar then "dynamic" else appearance
        );
        downloads = [ (assetPicture dynamic) ];
        notes = [ (pressDownload wallpaper.name dynamic) ];
      }
    else
      {
        provider = "com.apple.wallpaper.choice.${lib.strings.toLower wallpaper.name}";
        options = {
          appearanceMode = picker appearance;
        }
        // lib.attrsets.optionalAttrs (wallpaper.name == "Macintosh") {
          colorScheme = picker macintoshColors.${wallpaper.color};
        };
      };
}
