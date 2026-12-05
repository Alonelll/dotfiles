#!/bin/bash
# Verlinkt alle Pakete aus diesem Repo nach $HOME (GNU Stow) und richtet ein,
# was nicht im Repo liegt. Mehrfach ausführbar.
#   ./install.sh            alle Pakete
#   ./install.sh hypr nvim  nur diese
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

command -v stow >/dev/null || { echo "Bitte zuerst installieren: sudo pacman -S stow"; exit 1; }

git submodule update --init --recursive

if (($#)); then packages=("$@"); else
  mapfile -t packages < <(find . -mindepth 1 -maxdepth 1 -type d ! -name '.*' -printf '%f\n' | sort)
fi

# Vorhandene echte Dateien würden stow blockieren: einmalig sichern.
backup="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
for pkg in "${packages[@]}"; do
  while IFS= read -r -d '' path; do
    rel=${path#./$pkg/}
    target="$HOME/$rel"
    if [[ -e $target && ! -L $target ]]; then
      mkdir -p "$backup/$(dirname "$rel")"
      mv "$target" "$backup/$rel"
      echo "gesichert: ~/$rel -> $backup/$rel"
    fi
  done < <(find "./$pkg" -mindepth 1 -maxdepth 2 \( -path "./$pkg/.config/*" -o \( -type f -path "./$pkg/.*" \) \) -print0)
done

stow -t "$HOME" "${packages[@]}"
echo "verlinkt: ${packages[*]}"

# tmux Plugin-Manager
if [[ " ${packages[*]} " == *" tmux "* && ! -d ~/.config/tmux/tpm ]]; then
  git clone --depth 1 https://github.com/tmux-plugins/tpm ~/.config/tmux/tpm
  echo "tmux: Plugins mit prefix + I installieren"
fi

# MX Master 3S: Daumentaste für die Fensterübersicht umleiten
if [[ " ${packages[*]} " == *" solaar "* ]] && command -v solaar >/dev/null; then
  solaar config "MX Master 3S" divert-keys "Mouse Gesture Button" Diverted 2>/dev/null \
    || echo "solaar: Maus nicht gefunden, Umleitung später setzen (siehe README)"
fi
