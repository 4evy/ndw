{ lib, settingsLib, ... }:
let
  page = (settingsLib.systemPage "General" "com.apple.settings.general").navigate "Sharing" open;
  inherit (page) setting select toggle;

  inherit (settingsLib)
    integerBool
    user
    system
    file
    byHost
    enum
    restarts
    ;

  open = [ "com.apple.systempreferences.general.sharing" ];
  bluetooth = name: byHost (user "com.apple.Bluetooth" name);

  launchdOverrides = file "/var/db/com.apple.xpc.launchd/disabled.plist";

  launchDaemon = label: {
    apply =
      enabled:
      if enabled then
        ''
          /bin/launchctl enable system/${label}
          if ! /bin/launchctl print system/${label} >/dev/null 2>&1; then
            /bin/launchctl bootstrap system /System/Library/LaunchDaemons/${label}.plist
          fi
        ''
      else
        ''
          /bin/launchctl disable system/${label}
          if /bin/launchctl print system/${label} >/dev/null 2>&1; then
            /bin/launchctl bootout system/${label}
          fi
        '';
    reads = ''
      overrides=$(/bin/launchctl print-disabled system) || exit 1
      if /usr/bin/grep -qF '"${label}" => enabled' <<< "$overrides"; then echo true; else echo false; fi
    '';
  };

  service =
    {
      ui,
      storage ? launchdOverrides,
      apply,
      reads,
    }:
    toggle {
      inherit storage;
      ui = [
        ui
      ];
      inherit apply;
      reads.command = reads;
      control = "AXCheckBox:${ui}Toggle";
    };

  kickstart = "/System/Library/CoreServices/RemoteManagement/ARDAgent.app/Contents/Resources/kickstart";

  # "Only these users" is the access group existing, and "All users" is it
  # being gone
  accessGroup =
    {
      group,
      id,
      name,
    }:
    let
      listGroups = "groups=$(/usr/bin/dscl . -list /Groups) || exit 1";
      exists = ''/usr/bin/grep -Fxq ${group} <<< "$groups"'';
    in
    select {
      ui = [
        "${name} (i)"
        "Allow access for"
      ];
      storage = file "/var/db/dslocal/nodes/Default/groups/${group}.plist";
      value = enum {
        "All users" = "all";
        "Only these users" = "only";
      };
      reads = {
        command = ''
          ${listGroups}
          if ${exists}; then echo only; else echo all; fi
        '';
        values = {
          "All users" = "all";
          "Only these users" = "only";
        };
      };
      apply =
        choice:
        ''
          ${listGroups}
        ''
        + (
          if choice == "All users" then
            ''
              if ${exists}; then
                /usr/sbin/dseditgroup -n . -o delete ${group}
              fi
            ''
          else
            ''
              if ! ${exists}; then
                /usr/sbin/dseditgroup -n . -o create -i ${lib.toString id} -r ${lib.strings.escapeShellArg name} ${group}
                /usr/sbin/dseditgroup -n . -o edit -a admin -t group ${group}
              fi
            ''
        );
      choices = [
        "All users"
        "Only these users"
      ];
      verify.open = open ++ [ "${name}Toggle.infoButton" ];
    };

  assetCache = system "com.apple.AssetCache";
  reloadsAssetCache =
    _: plan:
    plan
    ++ [
      (settingsLib.ops.afterwards "/usr/bin/AssetCacheManagerUtil reloadSettings >/dev/null 2>&1 || true")
    ];
in
{
  # System Settings shows this switch from the running media sharing service,
  # which doesn't pick up the key, so it can't be verified
  mediaSharing.shareMediaWithGuests = setting {
    ui = [
      "Media Sharing (i)"
      "Share media with guests"
    ];
    storage = user "com.apple.amp.mediasharingd" "public-sharing-enabled";
    value = integerBool;
    behaviors = [ (restarts "mediasharingd") ];
  };

  bluetoothSharing = {
    enable = toggle {
      ui = "Bluetooth Sharing";
      storage = bluetooth "PrefKeyServicesEnabled";
      behaviors = [ (restarts "sharingd") ];
      control = "AXCheckBox:Bluetooth SharingToggle";
    };

    whenReceivingItems = select {
      ui = [
        "Bluetooth Sharing (i)"
        "When receiving items"
      ];
      storage = {
        handling = bluetooth "OBEXFileHandling";
        other = bluetooth "OBEXOtherDataDisposition";
      };
      value = enum {
        "Accept and Save" = {
          handling = 0;
          other = 0;
        };
        "Accept and Open" = {
          handling = 0;
          other = 1;
        };
        "Ask What to Do" = {
          handling = 1;
          other = 2;
        };
        "Never Allow" = {
          handling = 2;
        };
      };
      behaviors = [ (restarts "sharingd") ];
      choices = [
        "Accept and Save"
        "Ask What to Do"
      ];
      verify.open = open ++ [ "Bluetooth SharingToggle.infoButton" ];
    };

    whenOtherDevicesBrowse = select {
      ui = [
        "Bluetooth Sharing (i)"
        "When other devices browse"
      ];
      storage = bluetooth "OBEXBrowseConnectionHandling";
      value = enum {
        "Accept and Save" = 0;
        "Ask What to Do" = 1;
        "Never Allow" = 2;
      };
      behaviors = [ (restarts "sharingd") ];
      choices = [
        "Accept and Save"
        "Never Allow"
      ];
      verify.open = open ++ [ "Bluetooth SharingToggle.infoButton" ];
    };
  };

  fileSharing = service ({ ui = "File Sharing"; } // launchDaemon "com.apple.smbd");

  screenSharing = service ({ ui = "Screen Sharing"; } // launchDaemon "com.apple.screensharing");

  remoteApplicationScripting = service {
    ui = "Remote Application Scripting";
    apply = settingsLib.live.systemsetup "remoteappleevents";
    # Unprivileged systemsetup prints an error with a successful exit status
    reads = ''
      case "$(/usr/sbin/systemsetup -getremoteappleevents)" in
        *": On") echo true ;;
        *": Off") echo false ;;
      esac
    '';
  };

  printerSharing = service {
    ui = "Printer Sharing";
    storage = file "/etc/cups/cupsd.conf";
    apply =
      enabled: "/usr/sbin/cupsctl ${if enabled then "--share-printers" else "--no-share-printers"}";
    reads = ''
      /usr/sbin/cupsctl | /usr/bin/awk -F= '$1 == "_share_printers" && $2 ~ /^[01]$/ { print ($2 ? "true" : "false") }'
    '';
  };

  contentCaching = service {
    ui = "Content Caching";
    storage = system "com.apple.AssetCache" "Activated";
    apply =
      enabled:
      "/usr/bin/AssetCacheManagerUtil ${if enabled then "activate" else "deactivate"} >/dev/null";
    # isActivated exits with status 1 when the cache is off
    reads = ''
      /usr/bin/AssetCacheManagerUtil -j isActivated | /usr/bin/jq -c '.result | booleans'
    '';
  };

  # Preserve configured users and privileges across service changes
  remoteManagement = service {
    ui = "Remote Management";
    storage = system "com.apple.RemoteManagement" "allowInsecureDH";
    apply =
      enabled:
      if enabled then
        "${kickstart} -activate -restart -agent >/dev/null"
      else
        "${kickstart} -deactivate -stop >/dev/null";
    reads = ''
      if /usr/bin/pgrep -x ARDAgent >/dev/null; then echo true; elif [[ $? == 1 ]]; then echo false; fi
    '';
  };

  screenSharingOptions.allowAccessFor = accessGroup {
    group = "com.apple.access_screensharing";
    id = 398;
    name = "Screen Sharing";
  };

  remoteApplicationScriptingOptions.allowAccessFor = accessGroup {
    group = "com.apple.access_remote_ae";
    id = 400;
    name = "Remote Application Scripting";
  };

  remoteManagementOptions.allowAccessFor = select {
    ui = [
      "Remote Management (i)"
      "Allow access for"
    ];
    storage = system "com.apple.RemoteManagement" "ARD_AllLocalUsers";
    value = enum {
      "All users" = true;
      "Only these users" = false;
    };
    choices = [
      "All users"
      "Only these users"
    ];
    verify.open = open ++ [ "Remote ManagementToggle.infoButton" ];
  };

  contentCachingOptions = {
    cacheContent = setting {
      ui = [
        "Content Caching (i)"
        "Cache"
      ];
      storage = {
        personal = assetCache "AllowPersonalCaching";
        shared = assetCache "AllowSharedCaching";
      };
      value = enum {
        "All Content" = {
          personal = true;
          shared = true;
        };
        "Only Shared Content" = {
          personal = false;
          shared = true;
        };
        "Only iCloud Content" = {
          personal = true;
          shared = false;
        };
      };
      behaviors = [ reloadsAssetCache ];
    };

    shareInternetConnection = toggle {
      ui = [
        "Content Caching (i)"
        "Internet Connection"
      ];
      storage = assetCache "AllowTetheredCaching";
      behaviors = [ reloadsAssetCache ];
      verify.open = open ++ [ "Content CachingToggle.infoButton" ];
    };
  };

  fileSharingOptions.sharedFolders = setting {
    ui = [
      "File Sharing (i)"
      "Shared Folders"
    ];
    description = ''
      Share names by folder path.

      ndw removes unlisted active shares and disables guest access on new
      or reactivated shares.
    '';
    storage = file "/var/db/dslocal/nodes/Default/sharepoints";
    value = {
      kind = "sharedFolders";
      type = lib.types.attrsOf lib.types.str;
      choices = [ ];
      examples = [ { "/Users/me/Public" = "Public"; } ];
      encode = _: _folders: [ ];
      fromName = lib.strings.fromJSON;
    };
    inherit (import ./folders.nix { inherit lib; }) reads apply;
  };
}
