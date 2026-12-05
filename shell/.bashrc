# If not running interactively, don't do anything (leave this at the top of this file)
[[ $- != *i* ]] && return

# All the default Omarchy aliases and functions
# (don't mess with these directly, just overwrite them here!)
# /etc/omarchy.conf is written by omarchy-dev-link. When absent, force the
# package default instead of preserving a stale inherited dev-link value before
# we decide which rc file to source.
if [[ -f /etc/omarchy.conf ]]; then
  source /etc/omarchy.conf
  export OMARCHY_PATH="${OMARCHY_PATH:-/usr/share/omarchy}"
else
  export OMARCHY_PATH=/usr/share/omarchy
fi
source "$OMARCHY_PATH/default/bash/rc"

# Add your own exports, aliases, and functions here.
#
# Make an alias for invoking commands you use constantly
# alias p='python'

# NVM Konfiguration
export NVM_DIR="$([ -z "${XDG_CONFIG_HOME-}" ] && printf %s "${HOME}/.nvm" || printf %s "${XDG_CONFIG_HOME}/nvm")"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion" # Dies lädt nvm bash_completion

# Aliase
alias v='/usr/bin/nvim'
alias nv='/usr/bin/nvim'
alias oc='/usr/bin/opencode'
alias uc='ollama run qwen35-35b-uncensored'
alias rw='omarchy restart waybar'

# Qwen3.6-35B (LM Studio) als Coding-Agent in opencode starten
# Startet bei Bedarf den LM-Studio-Server und lädt das Modell.
qc() {
  local lms="$HOME/.lmstudio/bin/lms"
  "$lms" server status 2>&1 | grep -q 'running' || "$lms" server start >/dev/null
  if ! "$lms" ps 2>/dev/null | grep -q 'qwen3.6-35b-agent'; then
    echo "Lade Qwen3.6-35B ..."
    "$lms" load huihui-qwen3.6-35b-a3b-abliterated-mtp --identifier qwen3.6-35b-agent --parallel 1 -y >/dev/null 2>&1 \
      || { echo "Modell konnte nicht geladen werden"; return 1; }
  fi
  /usr/bin/opencode -m lmstudio/qwen3.6-35b-agent "$@"
}

# Tmux Konfiguration
# Sicherstellen, dass TMUX Konfiguration korrekt eingebunden ist.
export TMUX_CONF="$HOME/.config/tmux/tmux.conf"
alias tmux="tmux -f $TMUX_CONF"

# Wenn tmux nicht läuft, eine neue Sitzung starten oder eine bestehende anfügen
# if [ -z "$TMUX" ]; then
#   tmux attach-session -t main || tmux new-session -s main
# fi

# Starship falls du es in bash verwenden möchtest (optional, kannst du auch weglassen)
# eval "$(starship init bash)"

# Oh my Posh setup
eval "$(oh-my-posh init bash --config 'https://raw.githubusercontent.com/JanDeDobbeleer/oh-my-posh/main/themes/tokyonight_storm.omp.json')"

# Laden von zusätzlichen Funktionen (falls du sie für bash verwendest, z.B. für alias oder andere)
[[ -f ~/.bash_aliases ]] && source ~/.bash_aliases
[[ -f ~/.bash_functions ]] && source ~/.bash_functions

# OpenClaw Completion
source "/home/raheem/.openclaw/completions/openclaw.bash"

# Added by LM Studio CLI (lms)
export PATH="$PATH:/home/raheem/.lmstudio/bin"
# End of LM Studio CLI section

export PATH=$PATH:/home/raheem/.spicetify
