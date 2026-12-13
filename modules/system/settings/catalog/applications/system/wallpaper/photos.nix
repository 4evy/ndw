{
  lib,
  options,
  assets,
}:
let
  inherit (options)
    choice
    oneOf
    picker
    toggle
    shuffleFrequencies
    ;
  inherit (assets) fileURL inStore;
  inherit (lib.darwin.options) mkDefaultOption;
  pathOrString = lib.types.either lib.types.path lib.types.str;
  placements = {
    "Fill Screen" = "Crop";
    "Fit to Screen" = "SizeToFit";
    "Stretch to Fill Screen" = "FillScreen";
    Center = "Centered";
    Tile = "Tile";
  };
in
{
  photo = {
    ui = [
      "Your Photos"
      "Choose File…"
    ];
    description = "Wallpaper image path with optional placement.";
    value = choice {
      name = pathOrString;
      names = "path";
      examples = [ "/Users/me/Pictures/wallpaper.jpg" ];
      options = {
        path = mkDefaultOption (lib.types.nullOr pathOrString) null "Path to the wallpaper image.";
        placement = mkDefaultOption (oneOf placements) "Fill Screen" "How to position the image on screen.";
      };
    };
    choice = wallpaper: {
      provider = "com.apple.wallpaper.choice.image";
      configuration = {
        type = "imageFile";
        url.relative = fileURL (inStore wallpaper.path);
      };
      options.placement = picker placements.${wallpaper.placement};
    };
  };

  photos = {
    ui = "Your Photos";
    description = ''
      Rotate through photos from a folder or a Photos album.

      Album lookup requires Full Disk Access.
    '';
    value = choice {
      name = pathOrString;
      names = "path";
      required = false;
      examples = [
        "/Users/me/Pictures/Wallpapers"
        {
          album = "Vacation";
          shuffle = "Every Hour";
        }
      ];
      options = {
        path = mkDefaultOption (lib.types.nullOr pathOrString) null "Folder of images to rotate through.";
        album = mkDefaultOption (lib.types.nullOr lib.types.str) null "Album name in Photos.";
        placement =
          mkDefaultOption (oneOf placements) "Fill Screen"
            "How to position each image on screen.";
        shuffle = mkDefaultOption (oneOf shuffleFrequencies) "Every Day" "Time between photo changes.";
        randomly = mkDefaultOption lib.types.bool false "Shuffle the photos.";
      };
    };
    problems =
      wallpaper:
      lib.lists.optional (
        (wallpaper ? path) == (wallpaper ? album)
      ) "choose one photo source, `path` or `album`";
    choice =
      wallpaper:
      let
        options = {
          placement = picker placements.${wallpaper.placement};
          shuffleFrequency = picker shuffleFrequencies.${wallpaper.shuffle};
          shuffleRandomly = toggle wallpaper.randomly;
        };
      in
      if wallpaper ? album then
        {
          provider = "com.apple.wallpaper.extension.photos";
          configuration.type = "collection";
          inherit (wallpaper) album;
          inherit options;
        }
      else
        {
          provider = "com.apple.wallpaper.choice.image";
          configuration = {
            type = "imageFolder";
            url.relative = fileURL "${inStore wallpaper.path}/";
          };
          inherit options;
        };
  };
}
