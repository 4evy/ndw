{
  _class = "darwin";

  imports = [
    ./aliases
    ./nixpkgs
    ./determinate
    ./system
    ./system/applications.nix
    ./system/fonts.nix
    ./system/activation.nix
    ./system/boot.nix
    ./environment
    ./files
    ./users
    ./networking
    ./system/defaults
    ./system/settings
    ./bash
    ./zsh
    ./launchd
    ./hjem
    ./homebrew
    ./nh
    ./security/pam.nix
  ];
}
