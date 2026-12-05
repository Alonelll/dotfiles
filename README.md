# dotfiles

Meine Konfiguration für [Omarchy](https://omarchy.org/) (Arch Linux + Hyprland), verwaltet mit [GNU Stow](https://www.gnu.org/software/stow/).

Jeder Ordner hier ist ein *Paket*: Sein Inhalt spiegelt den Pfad ab `$HOME`. Stow legt dort Symlinks an, z. B.

```
~/.config/hypr  ->  ~/dotfiles/hypr/.config/hypr
~/.bashrc       ->  ~/dotfiles/shell/.bashrc
```

Wer eine Config ändert, ändert sie also direkt im Repo.

## Installation

```bash
sudo pacman -S --needed git stow
git clone --recursive https://github.com/<user>/dotfiles ~/dotfiles
cd ~/dotfiles
./install.sh            # alles
./install.sh hypr nvim  # oder nur einzelne Pakete
```

`install.sh` sichert vorhandene Dateien nach `~/.dotfiles-backup/<datum>/`, bevor es verlinkt. Außerdem holt es den tmux-Plugin-Manager und setzt die Solaar-Tastenumleitung.

## Pakete

| Gruppe | Paket | Inhalt |
|---|---|---|
| Desktop | `hypr` | Hyprland: Tastenkürzel, Monitore, Look & Feel, Idle, Lock |
| | `omarchy` | Omarchy-Shell (`shell.json`), eigene Plugins (`raheem.*`), Hooks, Themes, Menü-Erweiterungen |
| | `uwsm` | Umgebungsvariablen der Session |
| | `autostart` | XDG-Autostart (z. B. Solaar) |
| | `solaar` | Logitech-Regeln: MX-Master-Daumentaste → Fensterübersicht |
| | `fontconfig`, `gtk` | Schriften, GTK 3/4 |
| | `mimeapps` | Standard-Apps pro Dateityp |
| Terminal & Shell | `ghostty`, `foot`, `kitty`, `alacritty` | Terminals |
| | `tmux` | tmux + Plugin-Liste (Plugins via TPM) |
| | `starship` | Prompt |
| | `shell` | `.bashrc`, `.bash_profile`, `.profile`, `.zshrc`, `.XCompose` |
| | `fastfetch`, `btop` | System-Infos |
| Editor & Dev | `nvim` | LazyVim-Config (**Git-Submodul**, eigenes Repo) |
| | `zed`, `git`, `mise` | Editor, Git-Einstellungen, Tool-Versionen |
| Weitere | `opencode`, `imv`, `qalculate`, `xournalpp`, `spicetify` | |

## Nicht im Repo

Siehe `.gitignore`. Kurz:

- Hintergrundbilder (`omarchy/.config/omarchy/backgrounds/`), zu groß.
- tmux-Plugins und TPM. `install.sh` klont TPM, danach in tmux `prefix + I`.
- `opencode/node_modules` und `opencode/service.json` (Zugangsdaten).
- Solaars `config.yaml` (Gerätezustand).
- Spicetify-Marketplace und alle `*.bak`-Backups.

Das Shell-Plugin `burninc0de.dock` ist ein fremdes Plugin und als Submodul eingebunden.

## Neue App aufnehmen

```bash
mkdir -p ~/dotfiles/<app>/.config
mv ~/.config/<app> ~/dotfiles/<app>/.config/
cd ~/dotfiles && stow <app>
```

## Hinweis

Manche Programme speichern ihre Config, indem sie die Datei ersetzen. Das betrifft z. B. `mimeapps.list` beim Ändern der Standard-App. Dann wird aus dem Symlink wieder eine normale Datei. `git status` zeigt das nicht an. Prüfen lässt es sich mit `stow -n -v *`, reparieren mit:

```bash
mv ~/.config/mimeapps.list ~/dotfiles/mimeapps/.config/mimeapps.list && stow mimeapps
```
