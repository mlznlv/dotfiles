# Managed by dotfiles. Native completion, one cache file for each Zsh version.
() {
  local cache="${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
  [[ -d "$cache" ]] || mkdir -p -- "$cache"
  autoload -Uz compinit
  compinit -d "$cache/zcompdump-$ZSH_VERSION"
}

zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'

# Tab completes and Shift-Tab goes back. The arrow keys walk through history one
# command at a time, also where the system startup files bind a history search.
bindkey -e
bindkey '^[[Z' reverse-menu-complete
bindkey '^[[A' up-line-or-history
bindkey '^[OA' up-line-or-history
bindkey '^[[B' down-line-or-history
bindkey '^[OB' down-line-or-history
