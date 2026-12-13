{ lib, ... }:
let
  inherit (lib) types;
  inherit (lib.darwin.options) mkNullableOption;
in

{
  options.system.defaults.loginwindow = {
    SHOWFULLNAME = mkNullableOption types.bool "Require a name and password in place of the account list.";

    HideUserAvatarAndName = mkNullableOption types.bool "Show only the password prompt on the login screen.";

    autoLoginUser = mkNullableOption types.str "Account name for automatic login at startup, without setting credentials.";

    GuestEnabled = mkNullableOption types.bool "Allow guests to log in.";

    LoginwindowText = mkNullableOption types.str "Message to display in the login window.";

    ShutDownDisabled = mkNullableOption types.bool "Hide Shut Down on the login screen.";

    SleepDisabled = mkNullableOption types.bool "Hide Sleep on the login screen.";

    RestartDisabled = mkNullableOption types.bool "Hide Restart on the login screen.";

    ShutDownDisabledWhileLoggedIn = mkNullableOption types.bool "Disable Shut Down while a user is logged in.";

    PowerOffDisabledWhileLoggedIn = mkNullableOption types.bool "Disable Power Off while a user is logged in.";

    RestartDisabledWhileLoggedIn = mkNullableOption types.bool "Disable Restart while a user is logged in.";

    DisableConsoleAccess = mkNullableOption types.bool "Disable console login through the `>console` username.";
  };
}
