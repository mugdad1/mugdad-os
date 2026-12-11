# AIC8800DC USB Wi-Fi (Tenda W311MI v6.0, TP-Link Archer TX1U Nano, …).
# Out-of-tree: the in-tree kernel has no aic8800 support, so this builds
# against the running kernel and also ships the blobs the driver loads from
# /lib/firmware/aic8800DC.
#
# The nixpkgs kernel signs modules with kmodigest (not sign-file), and the
# merged module tree expects a matching `.ko.cer` next to every external `.ko`,
# so the kernel's own make flags (which override `cmd_sign`) must be used and
# the certificates installed too.
{
  lib,
  stdenv,
  fetchFromGitHub,
  kernel,
}:
stdenv.mkDerivation {
  pname = "aic8800dc";
  version = "6.4.3.0-patched.22";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "Kiborgik";
    repo = "aic8800dc-linux-patched";
    rev = "ca66fbd2843b9c3f306a98ddc94ef17bd581cd27";
    hash = "sha256-DJgSPTIbteFSBPU8p3e1fOtFQjVJrsAzbH9Q6rrzca8=";
  };

  nativeBuildInputs = kernel.moduleBuildDependencies;

  # kernel.commonMakeFlags carries the toolchain overrides and cmd_sign;
  # command-line variables are inherited by the recursive kernel make.
  makeFlags =
    kernel.commonMakeFlags
    ++ [
      "KERNELRELEASE=${kernel.modDirVersion}"
      "KDIR=${kernel.dev}/lib/modules/${kernel.modDirVersion}/build"
    ];

  buildPhase = ''
    runHook preBuild
    make -C drivers/aic8800 "''${makeFlags[@]}" modules
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    # modules_install runs the kernel's cmd_sign (kmodigest) and drops the
    # matching .ko.cer next to each .ko, which the merged tree requires.
    make -C ${kernel.dev}/lib/modules/${kernel.modDirVersion}/build \
      M=$(pwd)/drivers/aic8800 \
      "''${makeFlags[@]}" \
      INSTALL_MOD_PATH=$out \
      DEPMOD=true \
      modules_install
    install -d $out/lib/firmware
    cp -r fw/aic8800DC $out/lib/firmware/
    runHook postInstall
  '';

  meta = {
    description = "AIC8800DC USB Wi-Fi driver and firmware";
    homepage = "https://github.com/Kiborgik/aic8800dc-linux-patched";
    license = lib.licenses.gpl2Only;
    platforms = lib.platforms.linux;
  };
}
