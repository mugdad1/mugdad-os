# Zsh + Powerlevel10k ported from zaneyos as an alternative shell to the
# fleet's default fish. `users.users.<user>.shell` is still fish (core/user.nix).
{
  pkgs,
  lib,
  ...
}: {
  programs.zsh = {
    enable = true;

    autosuggestion.enable = true;
    syntaxHighlighting = {
      enable = true;
      highlighters = ["main" "brackets" "pattern" "regexp" "root" "line"];
    };
    historySubstringSearch.enable = true;

    history = {
      ignoreDups = true;
      save = 10000;
      size = 10000;
    };

    plugins = [
      {
        name = "powerlevel10k";
        src = pkgs.zsh-powerlevel10k;
        file = "share/zsh-powerlevel10k/powerlevel10k.zsh-theme";
      }
      {
        name = "powerlevel10k-config";
        src = lib.cleanSource ./p10k-config;
        file = "p10k.zsh";
      }
    ];

    initContent = ''
      bindkey "\eh" backward-word
      bindkey "\ej" down-line-or-history
      bindkey "\ek" up-line-or-history
      bindkey "\el" forward-word
    '';

    shellAliases = {
      v = "nvim";
      sv = "sudo nvim";
      c = "clear";
      cat = "bat";
      man = "batman";
      nix-fmt-all = "nix fmt ./";
      nr = "nh os switch";
      nup = "nh os switch --update";
    };
  };
}
