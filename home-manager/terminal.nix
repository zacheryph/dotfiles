{
  config,
  lib,
  pkgs,
  ...
}:
let
  tmux-powerkit = pkgs.tmuxPlugins.mkTmuxPlugin {
    pluginName = "tmux-powerkit";
    version = "v5.23.0";
    rtpFilePath = "tmux-powerkit.tmux";
    src = pkgs.fetchFromGitHub {
      owner = "fabioluciano";
      repo = "tmux-powerkit";
      rev = "v5.23.0";
      sha256 = "sha256-u4CygpWtwZXOCJI4uhN9qvj2jSsjWsxQBG+0ty8M4iY=";
    };
  };
in
{
  programs.atuin = {
    enable = true;
    enableZshIntegration = true;
  };

  # Alacritty uses the Kitty keyboard protocol, not xterm modifyOtherKeys.
  # tmux's terminal-features 'alacritty:extkeys' sends \x1b[>4;1m which Alacritty
  # ignores, so Shift+Enter arrives at tmux as bare \r (indistinguishable from Enter).
  # Explicitly binding Shift+Enter to the CSI-u sequence bypasses protocol
  # negotiation entirely: Alacritty always sends ESC+[13;2u, tmux's extended-keys
  # recognises it and forwards it to pi correctly.
  #
  # The home-manager TOML generator always emits single-quoted TOML literals for
  # plain strings, where \u001b would be literal text (not an ESC). We need a
  # double-quoted TOML basic string so the parser converts \u001b -> ESC before
  # Alacritty reads it, so ship a raw TOML fragment via xdg.configFile instead.
  # (files/alacritty-keyboard.toml keeps \u001b as the six literal characters.)
  xdg.configFile."alacritty/keyboard.toml".source = ./files/alacritty-keyboard.toml;

  programs.alacritty = {
    enable = true;
    theme = "catppuccin_macchiato";

    settings = {
      general.import = [
        "${config.xdg.configHome}/alacritty/keyboard.toml"
      ];

      cursor.style = "Beam";

      terminal = {
        shell = {
          program = "/bin/zsh";
          args = [
            "-l"
            "-c"
            "tmux -2 attach -t console"
          ];
        };
      };

      window = {
        padding.x = 2;
        padding.y = 2;
        opacity = 0.90;
        decorations = "buttonless";

        dimensions.columns = 125;
        dimensions.lines = 42;
      };

      font = {
        size = 22;
        normal = {
          family = "Cascadia Code NF";
          style = "Light";
        };
        bold = {
          family = "Cascadia Code NF";
          style = "Light";
        };
        italic = {
          family = "Cascadia Code NF";
          style = "Light";
        };

        # size = 20;
        # normal.family = "VictorMono Nerd Font Mono";
        # bold = { family = "VictorMono Nerd Font Mono"; style = "Regular"; };
        # italic.family = "VictorMono Nerd Font Mono";

        # size = 22;
        # normal.family = "DankMono Nerd Font Mono";
        # bold = { family = "DankMono Nerd Font Mono"; style = "Regular"; };
        # italic.family = "DankMono Nerd Font Mono";
      };

      selection = {
        save_to_clipboard = true;
      };
    };
  };

  targets.darwin.defaults."com.googlecode.iterm2" = {
    TabStyleWithAutomaticOption = 5; # Minimal
    CopySelection = true;
    OpenTmuxWindowsIn = 2;
    AutoHideTmuxClientSession = true;

    # Remember "New tmux Tab/Window" instead of launching a second control client.
    NoSyncNewTabFromTmuxOpensTmux = true;
    NoSyncNewTabFromTmuxOpensTmux_selection = 0;
    NoSyncNewWindowFromTmuxOpensTmux = true;
    NoSyncNewWindowFromTmuxOpensTmux_selection = 0;

    HideTab = false;
    HideTabCloseButton = true;
    AddNewTabAtEndOfTabs = true;
  };

  # Merge appearance and startup settings into the existing Default profile.
  home.activation.iterm2Profile =
    let
      inherit (config.programs.alacritty) settings theme;
      palette =
        lib.findFirst (lib.hasSuffix "/${theme}.toml") (throw "Missing Alacritty theme")
          settings.general.import;
      alacritty = config.xdg.configFile."alacritty/alacritty.toml".source;
    in
    lib.hm.dag.entryAfter [ "setDarwinDefaults" ] ''
      run ${pkgs.python3}/bin/python3 ${./files/iterm2-profile.py} \
        ${alacritty} ${palette} ${toString config.programs.tmux.historyLimit}
    '';

  programs.tmux = {
    enable = true;

    baseIndex = 1;
    clock24 = true;
    escapeTime = 0;
    historyLimit = 10000;
    mouse = true;
    shortcut = "a";
    terminal = "tmux-256color";

    plugins = with pkgs; [
      tmuxPlugins.sensible
      tmuxPlugins.pain-control
      {
        plugin = tmux-powerkit;
        extraConfig = ''
          set -g @powerkit_theme "tokyo-night"
          set -g @powerkit_theme_variant "storm"
          set -g @powerkit_plugins "cloud,kubernetes"
          set -g @powerkit_plugin_kubernetes_show_namespace "false"
          set -g @powerkit_plugin_kubernetes_keybinding_context "C-c"
          set -g @powerkit_plugin_kubernetes_keybinding_namespace "C-n"
        '';
      }
      {
        plugin = tmuxPlugins.resurrect;
        extraConfig = ''
          set -g @resurrect-strategy-vim 'session'
          set -g @resurrect-strategy-nvim 'session'
        '';
      }
    ];

    extraConfig = ''
      # tmux-sensible can enable this when Alacritty starts the server first.
      # iTerm2 control mode requires it off, regardless of the first client.
      setw -g aggressive-resize off

      # 24 bit true-color
      set -sa terminal-overrides ",alacritty:Tc,xterm-256color:Tc,tmux-256color:Tc"

      # window titles
      set -gw automatic-rename on
      set -g set-titles on

      # Copy on release without leaving scrollback. At the prompt, keep typing immediately.
      set -s copy-command 'pbcopy'
      bind -T copy-mode MouseDragEnd1Pane if-shell -F '#{scroll_position}' {
        send-keys -X copy-pipe
      } {
        send-keys -X copy-pipe-and-cancel
      }

      set -g default-command 'reattach-to-user-namespace $SHELL --login'

      # extended key support for agent harnesses
      set -g focus-events on
      set -g extended-keys on
      set -g extended-keys-format csi-u

      bind -n C-k send-keys "C-l"\; run "tmux clear-history"

      set -g status-position top

      new-session -d -s console
      new-window -d -t console:2
      new-window -d -t console:3
      new-window -d -t console:4
      new-window -d -t console:5
    '';
  };

  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autocd = true;
    autosuggestion.enable = true;
    autosuggestion.highlight = "fg-10";

    syntaxHighlighting.enable = true;

    shellAliases = {
      # misc
      batl = "bat -l yaml";
      batn = "bat -l json";
      pwgen = "echo $(date +%s)$(gpg --gen-random 30) | sha256sum | base64 | head -c 32 ; echo";
      dequarantine = "sudo xattr -r -d com.apple.quarantine";
      flush-dns = "sudo dscacheutil -flushcache && sudo killall -HUP mDNSResponder";

      # docker helpers
      up = "docker-compose up -d";

      # work
      be = "bundle exec";
      beg = "bundle exec guard";
      ber = "bundle exec rspec";

      # kubernetes
      fres = "flux reconcile source";
      frek = "flux reconcile kustomization";
      frer = "flux reconcile hr";
      k = "kubectl";
      kap = "k apply -f";
      kctx = "k config use-context";
      kd = "k describe";
      ke = "k explain";
      ker = "k explain --recursive";
      kg = "k get";
      kga = "kg --all-namespaces";
      kns = "k config set-context --current --namespace";
      kr = "k run";
      ktc = "k create --dry-run=client --output=yaml";
      ktr = "k run --dry-run --output=yaml";
      kts = "k expose --dry-run --output=yaml";
      kseal = "kubeseal --format=yaml";
    };

    siteFunctions = {
      drun = ''docker run --rm -it --user $(id -u):$(id -g) -v $PWD:/data --workdir /data "$@" '';
    };

    initContent = ''
      # force system paths to the back of the bus
      SYSTEM_PATH=$(eval $(env PATH= /usr/libexec/path_helper -s); echo $PATH)
      PATH=''${PATH//''${SYSTEM_PATH}:/}:''${SYSTEM_PATH}

      [[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh

      # environment variables mounted from 1password
      [[ ! -f ~/.secrets.env ]] || source ~/.secrets.env

      source <(/opt/homebrew/bin/brew shellenv)
      source <(atuin init zsh)
      source <(flux completion zsh)
      source <(kubectl completion zsh)
      source <(mise activate zsh)

      bindkey "^[[1;2C" forward-word
      bindkey "^[[1;2D" backward-word

      # allow fn+up to do quick previous history
      bindkey '^[[5~' up-line-or-history
      bindkey '^[[6~' down-line-or-history
    '';

    plugins = [
      {
        name = "zsh-powerlevel10k";
        src = pkgs.zsh-powerlevel10k;
        file = "share/zsh-powerlevel10k/powerlevel10k.zsh-theme";
      }
      {
        name = "fast-syntax-highlighting";
        src = pkgs.zsh-fast-syntax-highlighting;
        file = "fast-syntax-highlighting.plugin.zsh";
      }
    ];
  };

  programs.bat = {
    enable = true;
    config.theme = "Catppuccin Macchiato";
    extraPackages = with pkgs.bat-extras; [
      batdiff
      batman
    ];
  };

  programs.eza = {
    enable = true;
    enableZshIntegration = true;
    colors = "auto";
    git = true;
    icons = "auto";
    theme = "catppuccin";

    extraOptions = [
      "--group-directories-first"
      "--header"
    ];
  };
}
