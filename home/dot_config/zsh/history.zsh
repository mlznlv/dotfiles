# Managed by dotfiles. Large history that all open shells share.
HISTFILE="$HOME/.zsh_history"
HISTSIZE=100000
SAVEHIST=100000

# Commands can contain sensitive arguments, so only the user may read the file.
# The type and owner check keeps a link to a device or a shared file unchanged.
if [[ ! -e "$HISTFILE" ]]; then
  (umask 077; : >>| "$HISTFILE")
elif [[ -f "$HISTFILE" && -O "$HISTFILE" ]]; then
  chmod 600 "$HISTFILE" 2>/dev/null || true
fi

# Sharing needs the timestamps of EXTENDED_HISTORY. Without them, Zsh also removes
# existing timestamps when it saves the file.
setopt EXTENDED_HISTORY
setopt SHARE_HISTORY
setopt HIST_IGNORE_ALL_DUPS
setopt HIST_SAVE_NO_DUPS
setopt HIST_IGNORE_SPACE
