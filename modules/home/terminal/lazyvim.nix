{
  config,
  pkgs,
  ...
}: {
  home.sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
  };

  # Runtime deps LazyVim expects on PATH.
  home.packages = with pkgs; [
    neovim
    git
    lazygit
    ripgrep
    fzf
    fd
    gcc
    gnumake
    tree-sitter
    unzip
    curl
    wget
  ];

  # ~/.config/nvim points straight at the repo checkout, so edits and lazy.nvim
  # changes (including lazy-lock.json) hot-reload without a rebuild. The repo
  # lives at ~/mugdad-os on every host (mcli and README assume the same path).
  xdg.configFile."nvim".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/mugdad-os/modules/home/terminal/lazyvim-config";
}
