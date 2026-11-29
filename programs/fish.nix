{ config, pkgs, lib, ... }:
# Port of programs/zsh.nix (plus the zsh bits in actual/ and linux/rebuilder.nix).
# fish is the default shell; zsh is kept in sync as a fallback. See README "Shell".
let
  # Same palette as the p10k prompt, minus the leading "#" fish doesn't want.
  colors = lib.mapAttrs (_: lib.removePrefix "#") (import ./p10k/themes/kanagawa-dragon.nix);
in
{
  # zsh aliases `cd` to `z`; in fish that trips zoxide's loop guard, so let
  # zoxide define `cd` itself (`init --cmd cd`, below) instead.
  programs.zoxide.enableFishIntegration = false;

  # eza, fzf and yazi pick up their fish integrations automatically
  # (home.shell.enableFishIntegration defaults to true).

  programs.fish = {
    enable = true;

    # zsh's autosuggestions, syntax highlighting, completion and the `time`
    # builtin's rich output are all built into fish.

    shellAliases = {
      cat = "bat";
      ff = "fastfetch";
      k = "kubectl";
      # oh-my-zsh's default grep flags
      grep = "grep --color=auto --exclude-dir=.bzr --exclude-dir=CVS --exclude-dir=.git --exclude-dir=.hg --exclude-dir=.svn --exclude-dir=.idea --exclude-dir=.tox --exclude-dir=.venv --exclude-dir=venv";
    } // lib.optionalAttrs pkgs.stdenv.isDarwin {
      tailscale = "/Applications/Tailscale.app/Contents/MacOS/Tailscale";
    };

    # oh-my-zsh tmux plugin aliases
    shellAbbrs = {
      ta = "tmux attach -t";
      ts = "tmux new-session -s";
      tl = "tmux list-sessions";
      tksv = "tmux kill-server";
      tkss = "tmux kill-session -t";
    };

    # Pure prompt: same layout as the p10k "pure" config (user@host over SSH,
    # dir, git, duration >= 5s, virtualenv, ❯ on the next line).
    plugins = [
      {
        name = "pure";
        src = pkgs.fishPlugins.pure.src;
      }
    ];

    # Runs for every fish, like .zshenv / programs.zsh.sessionVariables.
    # home.sessionVariables and home.sessionPath are translated by home-manager.
    shellInit = ''
      # Nix on macOS: zsh gets this from /etc/zshrc, fish has no system hook.
      if test -e /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.fish
        source /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.fish
      end
    '' + lib.optionalString pkgs.stdenv.isDarwin ''
      # from programs/actual
      set -gx ACTUAL_PASSWORD_FILE $HOME/.config/actual-password
    '';

    interactiveShellInit = ''
      set -g fish_greeting

      # === Pure prompt, Kanagawa Dragon colors (matches p10k) ===
      set -g pure_color_primary ${colors.blue}
      set -g pure_color_info ${colors.cyan}
      set -g pure_color_mute ${colors.grey}
      set -g pure_color_success ${colors.magenta}
      set -g pure_color_danger ${colors.red}
      set -g pure_color_light ${colors.white}
      set -g pure_color_warning ${colors.yellow}
      set -g pure_threshold_command_duration 5
      set -g pure_show_system_time true
      set -g pure_system_time_format '+%I:%M:%S %p'

      # === Homebrew (macOS only) ===
      test -x /opt/homebrew/bin/brew; and /opt/homebrew/bin/brew shellenv fish | source

      # === Atuin shell history (if installed) ===
      if test -f $HOME/.atuin/bin/env.fish
        source $HOME/.atuin/bin/env.fish
        atuin init fish --disable-up-arrow | source
      end

      # === Local bin env ===
      test -f $HOME/.local/bin/env.fish; and source $HOME/.local/bin/env.fish

      # === Xcode / SDKROOT sanity ===
      # Some Nix shells can leave SDKROOT pointing at a garbage-collected apple-sdk.
      # If it is stale, unset it so xcrun/Xcode can select the current SDK normally.
      if set -q SDKROOT; and not test -d "$SDKROOT"
        set -e SDKROOT
      end

      # === Source local overrides for per-machine customization ===
      test -f $HOME/.config/fish/local.fish; and source $HOME/.config/fish/local.fish

      # === zoxide as `cd` (zsh: alias cd=z) ===
      zoxide init fish --cmd cd | source
    '';

    functions = lib.mkMerge [
      {
        # zsh's share_history: pull in commands from other open sessions.
        __merge_history = {
          onEvent = "fish_prompt";
          body = "history merge";
        };

        # Terminal title: current directory, plus the running command.
        fish_title = ''
          set -l dir (string replace -r "^$HOME" "~" -- $PWD)
          if set -q argv[1]
            echo "$dir | $argv[1]"
          else
            echo $dir
          end
        '';

        # tw — attach to worktree-specific tmux session
        __tw_create_session = ''
          set -l session_name $argv[1]
          set -l working_dir $argv[2]
          command tmux new-session -d -s "$session_name" -c "$working_dir"
          command tmux new-window -d -t "$session_name" -c "$working_dir"
          command tmux new-window -d -t "$session_name" -c "$working_dir"
          command tmux select-window -t "$session_name:1"
        '';

        tw = ''
          if not string match -q -- "$HOME/world/*" "$PWD"
            echo "Not in ~/world directory"
            return 1
          end

          if not git rev-parse --show-toplevel &>/dev/null
            echo "Not in a git repository"
            return 1
          end

          set -l worktree_name (git rev-parse --show-toplevel 2>/dev/null | sed 's|.*/trees/\([^/]*\)/.*|\1|')

          if test -z "$worktree_name"
            echo "Could not extract worktree name from path"
            return 1
          end

          if set -q TMUX
            set -l current_session (command tmux display-message -p '#S')
            if test "$current_session" != "$worktree_name"
              if not command tmux has-session -t "$worktree_name" 2>/dev/null
                __tw_create_session "$worktree_name" "$PWD"
              end
              command tmux switch-client -t "$worktree_name"
            else
              echo "Already in worktree session: $worktree_name"
            end
          else
            if not command tmux has-session -t "$worktree_name" 2>/dev/null
              __tw_create_session "$worktree_name" "$PWD"
            end
            command tmux attach-session -t "$worktree_name"
          end
        '';
      }

      # from programs/linux/rebuilder.nix
      (lib.mkIf pkgs.stdenv.isLinux {
        # Map desktop name -> home-manager flake target
        # NixOS always uses the single "nixos" target — swap desktop by editing imports in configuration.nix
        __switch_resolve = ''
          set -l desktop $argv[1]
          test -n "$desktop"; or set desktop hyprland
          switch $desktop
            case plasma
              set -g _SWITCH_HM plasma
            case hyprland
              set -g _SWITCH_HM hyprland
            case '*'
              echo "Unknown desktop: $desktop"
              echo "Available: plasma, hyprland"
              return 1
          end
        '';

        switch-nix = ''
          echo "Rebuilding NixOS..."
          sudo nixos-rebuild switch --flake ~/nixos/#nixos
        '';

        switch-home = ''
          set -l desktop $argv[1]
          test -n "$desktop"; or set desktop hyprland
          __switch_resolve $desktop; or return 1
          echo "Rebuilding home-manager [$_SWITCH_HM]..."
          home-manager switch --flake ~/home-manager#"$_SWITCH_HM"
        '';

        # zsh's `switch` — renamed because `switch` is a reserved word in fish.
        switch-all = ''
          set -l desktop $argv[1]
          test -n "$desktop"; or set desktop hyprland
          __switch_resolve $desktop; or return 1
          echo "Switching to $desktop (home-manager=$_SWITCH_HM)..."
          switch-home $desktop; and switch-nix
        '';
      })
    ];
  };
}
