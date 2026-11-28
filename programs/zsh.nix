{ config, pkgs, lib, ... }:
{
  programs.eza = {
    enable = true;
    enableZshIntegration = true;
    icons = "auto";
    git = true;
    extraOptions = [ "--group-directories-first" ];
  };

  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;

    shellAliases = {
      cd = "z";
      cat = "bat";
      ff = "fastfetch";
      k = "kubectl";
    } // lib.optionalAttrs pkgs.stdenv.isDarwin {
      tailscale = "/Applications/Tailscale.app/Contents/MacOS/Tailscale";
    };

    sessionVariables = {
      EDITOR = "nvim";
      PAGER = "less";
      COMPLETION_WAITING_DOTS = "true";
      ZSH_CUSTOM = "$HOME/.oh-my-zsh/custom";
      DISABLE_AUTO_TITLE = "true";
      ZSH_DISABLE_COMPFIX = "true";
    };

    history = {
      size = 100000;
      save = 100000;
      ignoreDups = true;
      ignoreSpace = true;
      share = true;
    };

    oh-my-zsh = {
      enable = true;
      theme = "";
      plugins = [
        "git"
        "fzf"
        "tmux"
      ] ++ lib.optionals pkgs.stdenv.isDarwin [
        "eza"
        "macos"
      ];
    };

    # p10k via nix plugin (works on NixOS without homebrew)
    plugins = [
      {
        name = "powerlevel10k";
        src = pkgs.zsh-powerlevel10k;
        file = "share/zsh-powerlevel10k/powerlevel10k.zsh-theme";
      }
    ];

    initContent = ''
      # === Extra completions from nixpkgs ===
      fpath+=(${pkgs.zsh-completions}/share/zsh/site-functions)

      # === Powerlevel10k instant prompt (must be near top) ===
      if [[ -r "''${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-''${(%):-%n}.zsh" ]]; then
        source "''${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-''${(%):-%n}.zsh"
      fi

      # === Powerlevel10k config ===
      [[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh

      # === Homebrew (macOS only) ===
      [[ -x /opt/homebrew/bin/brew ]] && eval "$(/opt/homebrew/bin/brew shellenv)"

      # === Atuin shell history (if installed) ===
      [ -f "$HOME/.atuin/bin/env" ] && . "$HOME/.atuin/bin/env" && eval "$(atuin init zsh --disable-up-arrow)"

      # === Local bin env ===
      [ -f "$HOME/.local/bin/env" ] && . "$HOME/.local/bin/env"

      # === tw() — Attach to worktree-specific tmux session ===
      tw() {
        if [[ "$PWD" != ''${HOME}/world/* ]]; then
          echo "Not in ~/world directory"
          return 1
        fi

        if ! git rev-parse --show-toplevel &>/dev/null; then
          echo "Not in a git repository"
          return 1
        fi

        local worktree_name=$(git rev-parse --show-toplevel 2>/dev/null | sed 's|.*/trees/\([^/]*\)/.*|\1|')

        if [[ -z "$worktree_name" ]]; then
          echo "Could not extract worktree name from path"
          return 1
        fi

        create_session_with_windows() {
          local session_name=$1
          local working_dir=$2
          command tmux new-session -d -s "$session_name" -c "$working_dir"
          command tmux new-window -d -t "$session_name" -c "$working_dir"
          command tmux new-window -d -t "$session_name" -c "$working_dir"
          command tmux select-window -t "$session_name:1"
        }

        if [[ -n "$TMUX" ]]; then
          local current_session=$(command tmux display-message -p '#S')
          if [[ "$current_session" != "$worktree_name" ]]; then
            if ! command tmux has-session -t "$worktree_name" 2>/dev/null; then
              create_session_with_windows "$worktree_name" "$PWD"
            fi
            command tmux switch-client -t "$worktree_name"
          else
            echo "Already in worktree session: $worktree_name"
          fi
        else
          if ! command tmux has-session -t "$worktree_name" 2>/dev/null; then
            create_session_with_windows "$worktree_name" "$PWD"
            command tmux attach-session -t "$worktree_name"
          else
            command tmux attach-session -t "$worktree_name"
          fi
        fi
      }

      # === Terminal title: show current directory and running command ===
      function precmd () {
        echo -ne "\033]0;$(print -rD $PWD)\007"
      }
      precmd

      function preexec () {
        print -Pn "\e]0;$(print -rD $PWD) | $1\a"
      }

      # === fish-style output for the `time` builtin ===
      TIMEFMT=$'\n________________________________________________________\nExecuted in  %mE\n   usr time  %mU\n   sys time  %mS\n   cpu       %P\n   max mem   %M KB\n   faults    %F major / %R minor\n   ctx sw    %w vol / %c invol'

      # === Source local overrides for per-machine customization ===
      [ -f ~/.zshrc.local ] && source ~/.zshrc.local

      # === Xcode / SDKROOT sanity ===
      # Some Nix shells can leave SDKROOT pointing at a garbage-collected apple-sdk.
      # If it is stale, unset it so xcrun/Xcode can select the current SDK normally.
      if [[ -n "''${SDKROOT:-}" && ! -d "$SDKROOT" ]]; then
        unset SDKROOT
      fi

      # === Initialize zoxide (must be at the very end) ===
      export _ZO_DOCTOR=0
      eval "$(zoxide init zsh)"
    '';
  };
}
