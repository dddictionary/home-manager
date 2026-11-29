# home-manager

Personal home-manager configuration for Abrar Habib.

## Repo layout

```
home-manager/
├── flake.nix               # Flake inputs and homeConfigurations (darwin, hyprland, plasma)
├── home.nix                # Main module — imported by all configs
├── programs/
│   ├── git.nix
│   ├── zsh.nix             # zsh (fallback shell)
│   ├── fish.nix            # fish (default shell) — port of zsh.nix
│   ├── terminal.nix
│   ├── tmux.nix
│   ├── kitty.nix
│   ├── linux/              # Linux-only config
│   │   ├── packages.nix    # Linux desktop packages
│   │   └── rebuilder.nix   # Desktop switching shell functions
│   ├── spicetify.nix       # Spotify theming (cross-platform)
│   └── claude/             # Claude Code config
└── files/
    ├── gitignore.nix
    ├── graphite.nix
    └── keybindings.nix
```

## Shell

fish is the default shell; zsh is still fully configured as a fallback.
`programs/fish.nix` is a port of `programs/zsh.nix` (plus the zsh bits in
`programs/actual/` and `programs/linux/rebuilder.nix`), so both shells have
the same aliases, functions, env vars and prompt. If you change one, change
the other.

| zsh | fish |
|-----|------|
| p10k (pure style, Kanagawa Dragon) | `pure` plugin with the same colors |
| `alias cd=z` | `zoxide init fish --cmd cd` (aliasing `cd` trips zoxide's loop guard); also gives `cdi` |
| oh-my-zsh tmux aliases (`tl`, `ta`, ...) | abbreviations (expand as you type) |
| `switch` (Linux) | `switch-all` (`switch` is a reserved word in fish) |
| `~/.zshrc.local` | `~/.config/fish/local.fish` |
| `TIMEFMT` (fish-style `time` output) | fish's built-in `time` |
| shared history | `history merge` on every prompt |

### Making fish the login shell

home-manager installs fish but can't change the login shell, so this is a
one-time step per machine.

**macOS** (needs your password):

```bash
echo ~/.nix-profile/bin/fish | sudo tee -a /etc/shells
chsh -s ~/.nix-profile/bin/fish
```

Use the `~/.nix-profile` path, not a `/nix/store/...` one: it survives
rebuilds and garbage collection. `fish.nix` sources `nix-daemon.fish`, since
fish (unlike zsh) gets no Nix setup from `/etc`.

**NixOS**: set in the [nixos](https://github.com/dddictionary/nixos) repo
(`hosts/nixos/configuration.nix`):

```nix
environment.shells = with pkgs; [fish zsh];
users.users.abrar.shell = pkgs.fish;
programs.fish.enable = true;
```

Rebuild with `switch-home` then `switch-nix`, and log out and back in.

After changing the login shell, restart kitty, and run `tmux kill-server` so
tmux stops using the old shell. Check with `echo $SHELL`.

### Switching back to zsh

- **macOS:** `chsh -s /bin/zsh`
- **NixOS:** set `users.users.abrar.shell = pkgs.zsh;` and rebuild.

## Three-repo setup

| Repo | Purpose |
|------|---------|
| **[nixos](https://github.com/dddictionary/nixos)** | NixOS system configuration for the desktop |
| **home-manager** (this repo) | Personal home-manager config (shell, tools, packages) |
| **dotnix** (private) | Work-specific config layered on top of this repo |

## Usage

### Linux (NixOS desktop)

One config per desktop: `hyprland` or `plasma`.

```bash
home-manager switch --flake ~/home-manager#hyprland
```

Or use the `switch-home [hyprland|plasma]` shell function (`programs/linux/rebuilder.nix`).

### macOS

```bash
home-manager switch --flake ~/home-manager#darwin
```

### First-time setup (no home-manager binary yet)

```bash
nix run github:nix-community/home-manager -- switch --flake ~/home-manager#hyprland
```

### As a flake input (from dotnix)

```nix
inputs.personal-home-manager.url = "github:dddictionary/home-manager";
```

Then import `"${personal-home-manager}/home.nix"` as a module.
