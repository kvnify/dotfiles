#!/bin/bash

dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
olddir=~/dotfiles-backup
files="vimrc zshrc gitconfig gitignore_global p10k.zsh"

# Create dotfiles_old in homedir
echo "Creating $olddir for backup of any existing dotfiles in ~"
mkdir -p $olddir
echo "...done"

# change to the dotfiles directory
echo "Changing to the $dir directory"
cd $dir
echo "...done"

for file in $files; do
  if [ -L ~/.$file ]; then
    rm ~/.$file
  else
    mv ~/.$file $olddir/ 2>/dev/null || true
  fi

  echo "Creating symlink to $file in home directory."
  ln -s $dir/$file ~/.$file
done

#===============================================================================
# Oh-My-Zsh
#===============================================================================
omz_dir="$HOME/.oh-my-zsh"
if [ ! -f "$omz_dir/oh-my-zsh.sh" ]; then
  echo ""
  echo "Installing Oh-My-Zsh..."

  # The installer refuses to run if ~/.oh-my-zsh exists (e.g. only custom/
  # from an earlier Powerlevel10k clone), so set any partial dir aside first
  omz_partial=""
  if [ -d "$omz_dir" ]; then
    omz_partial="$(mktemp -d)"
    mv "$omz_dir" "$omz_partial/"
  fi

  # KEEP_ZSHRC: don't replace our symlinked ~/.zshrc
  # RUNZSH=no: don't drop into a new zsh and halt this script
  # CHSH=no: leave the login shell alone (zsh is the macOS default)
  ZSH="$omz_dir" RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh -c \
    "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" \
    "" --unattended

  # Restore custom themes/plugins from the partial dir
  if [ -n "$omz_partial" ]; then
    if [ -d "$omz_partial/.oh-my-zsh/custom" ]; then
      cp -Rn "$omz_partial/.oh-my-zsh/custom/." "$omz_dir/custom/"
    fi
    rm -rf "$omz_partial"
  fi
  echo "...done"
else
  echo ""
  echo "Oh-My-Zsh already installed"
fi

#===============================================================================
# Powerlevel10k Theme
#===============================================================================
p10k_dir="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k"
if [ ! -d "$p10k_dir" ]; then
  echo ""
  echo "Installing Powerlevel10k theme..."
  git clone --depth=1 https://github.com/romkatv/powerlevel10k.git "$p10k_dir"
  echo "...done"
else
  echo ""
  echo "Powerlevel10k theme already installed"
fi

#===============================================================================
# Vim Plugins (after ~/.vimrc is symlinked)
#===============================================================================
plug_file="$HOME/.vim/autoload/plug.vim"
if [ ! -f "$plug_file" ]; then
  echo ""
  echo "Installing vim-plug..."
  curl -fLo "$plug_file" --create-dirs \
    https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim
  echo "...done"
else
  echo ""
  echo "vim-plug already installed"
fi

if command -v vim &> /dev/null; then
  echo "Installing vim plugins with vim-plug..."
  vim +PlugInstall +qall
  echo "...done"
fi

#===============================================================================
# Meslo Nerd Font (recommended for Powerlevel10k)
#===============================================================================
echo ""
echo "Checking for MesloLGS NF font..."

# Determine font directory based on OS
if [[ "$OSTYPE" == "darwin"* ]]; then
  font_dir="$HOME/Library/Fonts"
else
  font_dir="$HOME/.local/share/fonts"
fi
mkdir -p "$font_dir"

# Download fonts if not already installed
font_base_url="https://github.com/romkatv/powerlevel10k-media/raw/master"
fonts=(
  "MesloLGS NF Regular.ttf"
  "MesloLGS NF Bold.ttf"
  "MesloLGS NF Italic.ttf"
  "MesloLGS NF Bold Italic.ttf"
)

fonts_installed=true
for font in "${fonts[@]}"; do
  if [ ! -f "$font_dir/$font" ]; then
    fonts_installed=false
    break
  fi
done

if [ "$fonts_installed" = false ]; then
  echo "Installing MesloLGS NF fonts..."
  for font in "${fonts[@]}"; do
    encoded_font=$(echo "$font" | sed 's/ /%20/g')
    curl -fLo "$font_dir/$font" "$font_base_url/$encoded_font"
  done
  echo "...done"
  echo "NOTE: Set your terminal font to 'MesloLGS NF' for proper icon rendering"
else
  echo "MesloLGS NF fonts already installed"
fi

# On macOS, files copied into ~/Library/Fonts aren't always picked up by the
# font service, so apps like VS Code silently fall back to another font.
# Register them explicitly (same as installing via Font Book); safe to repeat.
if [[ "$OSTYPE" == "darwin"* ]]; then
  for font in "${fonts[@]}"; do
    osascript -l JavaScript -e '
      ObjC.import("CoreText");
      function run(argv) {
        $.CTFontManagerRegisterFontsForURL($.NSURL.fileURLWithPath($(argv[0])), 2, null);
      }' "$font_dir/$font" &> /dev/null || true
  done
  echo "Registered MesloLGS NF fonts with macOS"
fi

#===============================================================================
# Nix Packages
#===============================================================================
echo ""
echo "Setting up Nix packages..."

# Load Nix into this (bash) shell if it's installed but not on PATH yet
if ! command -v nix &> /dev/null && [ -e /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh ]; then
  . /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
fi

if command -v nix &> /dev/null; then
  nix_flags=(--extra-experimental-features "nix-command flakes")
  if nix "${nix_flags[@]}" profile list --json 2>/dev/null | grep -q 'dotfiles-packages'; then
    echo "Upgrading Nix profile from $dir/nix..."
    nix "${nix_flags[@]}" profile upgrade --all
  else
    echo "Installing Nix profile from $dir/nix..."
    nix "${nix_flags[@]}" profile install "$dir/nix"
  fi
  echo "...done"
else
  echo "Nix is not installed. Install it (multi-user) with:"
  echo "  curl -L https://nixos.org/nix/install | sh -s -- --daemon"
  echo "then open a new shell and re-run ./bootstrap.sh"
fi

# nix-direnv integration for direnv
mkdir -p "$HOME/.config/direnv"
if [ -L "$HOME/.config/direnv/direnvrc" ]; then
  rm "$HOME/.config/direnv/direnvrc"
else
  mv "$HOME/.config/direnv/direnvrc" "$olddir/direnvrc" 2>/dev/null || true
fi
ln -s "$dir/direnvrc" "$HOME/.config/direnv/direnvrc"
echo "Linked direnvrc"

#===============================================================================
# Homebrew (macOS apps)
#===============================================================================
if [[ "$OSTYPE" == "darwin"* ]]; then
  echo ""
  echo "Installing macOS apps from Brewfile..."
  if [[ -x /opt/homebrew/bin/brew ]]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [[ -x /usr/local/bin/brew ]]; then
    eval "$(/usr/local/bin/brew shellenv)"
  fi

  if command -v brew &> /dev/null; then
    brew bundle --file "$dir/Brewfile"
    echo "...done"
  else
    echo "Homebrew is not installed; skipping Brewfile. Install it from https://brew.sh"
  fi
fi

#===============================================================================
# Claude Code Configuration
#===============================================================================
echo ""
echo "Setting up Claude Code configuration..."

# Create Claude Code config directory
claude_config_dir="$HOME/.claude"
mkdir -p "$claude_config_dir"

# Symlink Claude settings
if [ -f "$dir/claude/settings.json" ]; then
  if [ -L "$claude_config_dir/settings.json" ]; then
    rm "$claude_config_dir/settings.json"
  else
    mv "$claude_config_dir/settings.json" "$olddir/" 2>/dev/null || true
  fi
  ln -s "$dir/claude/settings.json" "$claude_config_dir/settings.json"
  echo "Linked Claude Code settings.json"
fi

# Copy CLAUDE.md to home directory for global project context
if [ -f "$dir/claude/CLAUDE.md" ]; then
  cp "$dir/claude/CLAUDE.md" "$HOME/CLAUDE.md"
  echo "Copied CLAUDE.md to home directory"
fi

echo "...Claude Code configuration done"

#===============================================================================
# Rex Agent Integration
#===============================================================================
# Installs Rex's skill and SessionStart hook into Claude Code (and any other
# agents Rex finds). Runs after settings.json is symlinked so the hook lands in
# the tracked file; setup is idempotent and leaves the rest of the file alone.
echo ""
echo "Setting up Rex agent integration..."

rex_bin="$(command -v rex 2>/dev/null || true)"
rex_app_bin="$HOME/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex"
if [ -z "$rex_bin" ] && [ -x "$rex_app_bin" ]; then
  rex_bin="$rex_app_bin"
fi

if [ -n "$rex_bin" ]; then
  "$rex_bin" skill setup --session-naming
  echo "...done"
else
  echo "Rex is not installed; skipping. Re-run ./bootstrap.sh after installing Rex."
fi

#===============================================================================
# Summary
#===============================================================================
echo ""
echo "=========================================="
echo "Dotfiles installation complete!"
echo "=========================================="
echo ""
echo "Installed configurations:"
echo "  - Zsh with Powerlevel10k theme"
echo "  - MesloLGS NF font for terminal icons"
echo "  - Vim with vim-plug and CoC.nvim"
echo "  - Git config with extended aliases"
echo "  - Nix packages from nix/flake.nix (if Nix is installed)"
echo "  - macOS apps from Brewfile (macOS only)"
echo "  - Claude Code settings"
echo "  - Rex skill and session hook for agents (if Rex is installed)"
echo ""
echo "Next steps:"
echo "  1. Set your terminal font to 'MesloLGS NF'"
echo "  2. Restart your shell or run: source ~/.zshrc"
echo ""
