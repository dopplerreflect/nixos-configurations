{
  pkgs,
  config,
  ...
}:
{
  home = {
    packages = with pkgs; [
      bat
      eza
      fastfetch
      zoxide
    ];
  };
  programs = {
    oh-my-posh = {
      enable = true;
      configFile = config.lib.file.mkOutOfStoreSymlink
        "${config.home.homeDirectory}/.config/nixos-configurations/home/oh-my-posh/config.json";
      # useTheme = "sonicboom_dark";
      # configFile = ../home/oh-my-posh/sonicboom_dark.omp.json;
    };
    zsh = {
      enable = true;
      enableCompletion = true;
      autosuggestion = {
        enable = true;
        strategy = [
          "completion"
          "history"
          "match_prev_cmd"
        ];
      };
      initContent = ''
        setopt NO_CASE_GLOB
        function project_tmux_autostart() {
          [[ -n "$TMUX" ]] && return
          [[ -z "$PROJECT_TMUX_SESSION" ]] && return
          [[ -z "$DIRENV_DIR" ]] && return
          tmux new-session -A -s "$PROJECT_TMUX_SESSION"
        }
        autoload -Uz add-zsh-hook
        add-zsh-hook precmd project_tmux_autostart
      '';
      shellAliases =
        {
          cat = "bat";
          la = "ls -lAh --git";
          ll = "ls -lh --git";
          ls = "eza";
          nms = "nmcli device wifi list --rescan yes";
          nmc = "nmcli device wifi connect";
        };
    };
    zoxide = {
      enable = true;
      options = [ "--cmd cd" ];
    };
  };

  xdg.configFile = {
    oh-my-posh = {
      source = config.dotfiles.make ../home/oh-my-posh;
      recursive = true;
    };
  };
}
