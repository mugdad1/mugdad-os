{
  pkgs,
  username,
  ...
}: let
  # The Android SDK Flutter and Studio both build against. It lives in the
  # store, so it is read-only: every platform and build-tool they need has to
  # be listed here (Studio's "install missing component" cannot write to it).
  # Same shape as the Noor-era setup (ab5037d/cb063d6), minus the old
  # Android 34.
  androidSdk = (pkgs.androidenv.composeAndroidPackages {
    platformVersions = ["35" "36"];
    buildToolsVersions = ["36.1.0"];
    includeNDK = false;
    includeEmulator = false;
    includeSystemImages = false;
  }).androidsdk;
in {
  # Victus-only dev stack. The shared home modules already carry nodejs, deno,
  # typescript and the LSPs; this adds the pieces that need the bigger machine.

  nixpkgs.config.android_sdk.accept_license = true;

  # adb access is automatic since systemd 258 (uaccess rules); android-tools
  # is already in modules/core. The SDK's emulator would need /dev/kvm.
  users.users.${username}.extraGroups = ["kvm"];

  environment.systemPackages = with pkgs; [
    ## Android / Flutter
    android-studio
    androidSdk
    flutter
    scrcpy # mirror/control the phone over adb
    gradle # CLI builds without opening Studio
    kotlin # kotlinc for quick checks
    # Flutter's Linux desktop target needs these; Android builds do not.
    clang
    cmake
    ninja
    pkg-config
    gtk3
    libepoxy

    ## Web — full stack
    bun
    pnpm
    yarn
    # Servers and clients: postgres/psql, mariadb/mysql, redis-cli.
    postgresql
    mariadb
    redis
    httpie # API requests without curl flags
  ];

  # Both Studio and Flutter read these; JAVA_HOME comes from programs.java.
  environment.variables = {
    ANDROID_HOME = "${androidSdk}/libexec/android-sdk";
    ANDROID_SDK_ROOT = "${androidSdk}/libexec/android-sdk";
  };
}
