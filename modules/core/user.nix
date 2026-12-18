{
  pkgs,
  inputs,
  username,
  host,
  variables,
  ...
}: let
  # The fish setup (prompt, history, aliases and the CLI tools they call) is
  # required on every host, servers included — only the GUI part is opt-in.
  fishSetup = [
    ../home/terminal/fish.nix
    ../home/terminal/shell.nix
    ../home/terminal/cli.nix
  ];
in {
  imports = [inputs.home-manager.nixosModules.home-manager];
  home-manager = {
    useUserPackages = true;
    useGlobalPkgs = true;
    extraSpecialArgs = {inherit inputs username host variables;};
    users.${username} = {
      # A host can name the exact home modules it wants (`variables.homeModules`)
      # when the full tree is too much. Otherwise the full desktop stack needs
      # variables.browser/terminal/launcher, and headless hosts get git + fish.
      imports =
        variables.homeModules
        or (
          if variables ? browser
          then [../home]
          else [../home/apps/git.nix] ++ fishSetup
        );
      home.username = username;
      home.homeDirectory = "/home/${username}";
      home.stateVersion = "26.05";
      programs.home-manager.enable = true;
    };
    backupFileExtension = "hm-backup";
  };

  users.users.${username} = {
    isNormalUser = true;
    description = username;
    extraGroups = [
      "networkmanager"
      "wheel"
      "input"
      "video"
      "render"
    ];
    shell = pkgs.fish;
  };
  nix.settings.allowed-users = [username];

  # Remote deploys (`nixos-rebuild --target-host`) copy unsigned store paths as
  # this user; without trust the target daemon rejects them with "cannot add
  # path ... because it lacks a signature by a trusted key". The user already
  # has passwordless sudo on the servers, so this grants nothing new.
  nix.settings.trusted-users = ["root" "@wheel"];
}
