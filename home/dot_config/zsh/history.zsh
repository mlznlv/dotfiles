# Managed by dotfiles. Large history that all open shells share.
HISTFILE="$HOME/.zsh_history"
HISTSIZE=100000
SAVEHIST=100000

# Commands can contain sensitive arguments, so only the user may read the file.
if [[ ! -e "$HISTFILE" ]]; then
  (umask 077; : >>| "$HISTFILE")
fi
chmod 600 "$HISTFILE" 2>/dev/null || true

setopt HIST_IGNORE_ALL_DUPS
setopt HIST_SAVE_NO_DUPS
setopt HIST_IGNORE_SPACE
setopt SHARE_HISTORY
