# ── prompt ────────────────────────────────────────────────────────
#   phantom projects main %                              18:42
# purple user, lavender folder, git branch, quiet clock on the right

setopt prompt_subst
autoload -Uz vcs_info add-zsh-hook
zstyle ':vcs_info:*' enable git
zstyle ':vcs_info:git:*' formats       ' %F{139}%b%f'
zstyle ':vcs_info:git:*' actionformats ' %F{139}%b%f %F{167}%a%f'
add-zsh-hook precmd vcs_info

PROMPT='%F{141}%n%f %F{183}%1~%f${vcs_info_msg_0_} %# '
RPROMPT='%F{242}%D{%H:%M}%f'
