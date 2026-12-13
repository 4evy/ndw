# Native keys and value types from macOS 27's launchd.plist(5)
# Types check the plist shape, not whether launchd honors a key in a particular
# bootstrap domain. New keys in extra.config need live launchd validation
{ lib, plistType }:
let
  t = lib.types;
  optional = lib.darwin.options.mkNullableOption;
  fields = type: lib.attrsets.mapAttrs (_: optional type);
  dictionary = options: t.submodule { inherit options; };
  strings = t.listOf t.str;
  stringOrStrings = t.either t.str strings;
  calendar = dictionary (
    lib.attrsets.mapAttrs
      (
        name: range:
        optional (t.ints.between (lib.lists.elemAt range 0) (lib.lists.elemAt range 1)) (
          if name == "Weekday" then
            "Day of the week, with both `0` and `7` for Sunday."
          else
            "${name} to match, or `null` for any value."
        )
      )
      {
        Minute = [
          0
          59
        ];
        Hour = [
          0
          23
        ];
        Day = [
          1
          31
        ];
        Weekday = [
          0
          7
        ];
        Month = [
          1
          12
        ];
      }
  );
  limits = dictionary (
    fields t.int {
      CPU = "CPU time per process in seconds.";
      Core = "Maximum core dump size in bytes.";
      Data = "Maximum data segment size in bytes.";
      FileSize = "Maximum size of a file the process can create, in bytes.";
      MemoryLock = "Maximum memory the process can lock, in bytes.";
      NumberOfFiles = "Open file limit per process, which also affects system limits for daemons.";
      NumberOfProcesses = "Process limit per user ID, which also affects system limits for daemons.";
      ResidentSetSize = "Resident memory limit in bytes.";
      Stack = "Stack size limit in bytes.";
    }
  );
  socket = dictionary (
    fields t.str {
      SockNodeName = "Host name or address to bind or connect to.";
      SockPathName = "File path for a Unix domain socket.";
      SecureSocketWithKey = "Environment variable for the generated socket path.";
      MulticastGroup = "Multicast group to join.";
    }
    // fields t.bool {
      SockPassive = "Listen for connections instead of initiating one.";
    }
    // fields t.ints.unsigned {
      SockPathOwner = "User ID of the socket file’s owner.";
      SockPathGroup = "Group ID for the socket file.";
      SockPathMode = "Socket file permissions as a decimal integer.";
    }
    // {
      SockType = optional (t.enum [
        "stream"
        "dgram"
        "seqpacket"
      ]) "Socket type.";
      SockFamily = optional (t.enum [
        "IPv4"
        "IPv6"
        "IPv4v6"
        "Unix"
      ]) "Socket address family.";
      SockProtocol = optional (t.enum [
        "TCP"
        "UDP"
      ]) "Socket protocol.";
      SockServiceName = optional (t.either t.str t.port) "Service name or port number.";
      Bonjour = optional (t.either t.bool stringOrStrings) "Bonjour service registration.";
    }
  );
in
{
  options =
    fields t.bool {
      EnableGlobbing = "Expand wildcard patterns in `ProgramArguments`.";
      EnableTransactions = "Track XPC transactions when deciding whether to stop the job.";
      EnablePressuredExit = "Allow macOS to reclaim idle processes under memory pressure.";
      OnDemand = "Legacy flag whose `false` value acts like `KeepAlive = true`.";
      ServiceIPC = "Obsolete IPC flag retained for older plists.";
      RunAtLoad = "Start the job when launchd loads it.";
      InitGroups = "Initialize supplementary groups for the job’s user.";
      StartOnMount = "Start the job whenever a file system mounts.";
      Debug = "Enable debug logging while launchd handles this job.";
      WaitForDebugger = "Suspend the process at launch so a debugger can attach.";
      AbandonProcessGroup = "Leave other processes in the group running when the job exits.";
      LowPriorityIO = "Give file system operations low priority.";
      LowPriorityBackgroundIO = "Lower file system priority while the job runs in the background.";
      MaterializeDatalessFiles = "Fetch the contents of placeholder files on access.";
      LaunchOnlyOnce = "Prevent launchd from restarting the job before the next boot.";
      SessionCreate = "Start a separate security audit session for the job.";
      LegacyTimers = "Disable timer coalescing for this job.";
    }
    // fields t.str {
      UserName = "Account to run the daemon as.";
      GroupName = "Group to run the daemon as.";
      Program = "Absolute path to the executable.";
      BundleProgram = "Executable path relative to the app bundle for jobs registered with `SMAppService`.";
      RootDirectory = "Root directory for `chroot` before launch.";
      WorkingDirectory = "Working directory at launch.";
      StandardInPath = "File to read as standard input.";
      StandardOutPath = "File for standard output.";
      StandardErrorPath = "File for standard error.";
      HopefullyExitsLast = "Legacy request to exit last, now ignored by launchd.";
      HopefullyExitsFirst = "Legacy request to exit first, now ignored by launchd.";
    }
    // fields strings {
      ProgramArguments = "Argument vector, starting with the executable when `Program` is absent.";
      LimitLoadToHosts = "Legacy host allowlist, now ignored by launchd.";
      LimitLoadFromHosts = "Legacy host exclusion list, now ignored by launchd.";
      WatchPaths = "Start the job when any listed path changes.";
      QueueDirectories = "Keep the job running while any listed directory contains files.";
    }
    // fields stringOrStrings {
      LimitLoadToSessionType = "Session types in which the agent can load.";
      AssociatedBundleIdentifiers = "App bundle IDs associated with this job.";
    }
    // fields t.ints.unsigned {
      TimeOut = "Legacy idle timeout in seconds, now ignored by launchd.";
      ExitTimeOut = "Seconds before SIGKILL after SIGTERM (`0` can stall shutdown indefinitely).";
      ThrottleInterval = "Minimum interval between launches in seconds.";
      StartInterval = "Seconds between starts, skipping intervals during sleep.";
    }
    // fields (t.attrsOf strings) {
      LimitLoadToHardware = "Hardware values that allow the job to load, by `hw` key.";
      LimitLoadFromHardware = "Hardware values that prevent the job from loading, by `hw` key.";
    }
    // fields limits {
      SoftResourceLimits = "Initial resource limits for each process.";
      HardResourceLimits = "Upper bounds on the process’s soft resource limits.";
    }
    // {
      Disabled = optional t.bool "Unload the job and keep it disabled across logins and restarts.";
      Label = lib.options.mkOption {
        type = t.str;
        description = "Unique job identifier for launchd.";
      };
      inetdCompatibility = optional (dictionary (
        fields t.bool {
          Wait = "Pass the listening socket to the service instead of an accepted connection.";
        }
      )) "Socket handling for services that expect `inetd`.";
      KeepAlive = optional (t.either t.bool (
        dictionary (
          fields t.bool {
            SuccessfulExit = "Restart after exit status zero (`true`) or nonzero (`false`).";
            NetworkState = "Legacy network condition, now ignored by launchd.";
            Crashed = "Restart after a crash (`true`) or a normal exit (`false`).";
            AfterInitialDemand = "Evaluate keep-alive conditions only after the first launch.";
          }
          // fields (t.attrsOf t.bool) {
            PathState = "Paths that must exist (`true`) or be absent (`false`) to keep the job running.";
            OtherJobEnabled = "Keep the job running based on whether other jobs are loaded.";
          }
        )
      )) "Conditions under which launchd keeps the job running.";
      EnvironmentVariables = optional (t.attrsOf t.str) "Environment variables to pass to the process.";
      Umask = optional (t.either (t.ints.between 0 511) (t.strMatching "[0-7]{1,4}")) "File creation mask as a decimal integer or octal string.";
      Nice = optional (t.ints.between (-20) 20) "Lower values give the job higher priority.";
      StartCalendarInterval = optional (t.either calendar (t.nonEmptyListOf calendar)) "Calendar times to start the job, with omitted fields matching any value.";
      ProcessType = optional (t.enum [
        "Background"
        "Standard"
        "Adaptive"
        "Interactive"
      ]) "How launchd allocates resources to the process.";
      MachServices = optional (t.attrsOf (
        t.either t.bool (
          dictionary (
            fields t.bool {
              ResetAtClose = "Recreate the Mach port when the job releases its receive right.";
              HideUntilCheckIn = "Reserve the service name but hide it until the job checks in.";
            }
          )
        )
      )) "Mach services the job advertises.";
      Sockets = optional (t.attrsOf (t.either socket (t.nonEmptyListOf socket))) "Sockets launchd opens for the job.";
      LaunchEvents = optional (t.attrsOf (t.attrsOf (t.attrsOf plistType))) "Events that trigger the job, grouped by subsystem.";
    };
}
