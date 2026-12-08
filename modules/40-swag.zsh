# ── swag · ghostmode · bells · flex · spin · aura ─────────────────
zmodload zsh/datetime zsh/zselect
autoload -Uz add-zsh-hook

# gradient helper (purple → pink)
_grad() {
  local s=$1 out='' i idx n=$#1
  local -a g=(99 135 141 177 213 218)
  for (( i = 1; i <= n; i++ )); do
    idx=$(( (i - 1) * $#g / n + 1 ))
    out+="%F{${g[idx]}}${s[i]}"
  done
  print -P -- "${out}%f"
}

# ghostmode — commands in this window are not saved to history
_ghost_hook() { [[ -n $_ghost ]] && return 1; return 0 }
add-zsh-hook zshaddhistory _ghost_hook
ghostmode() {
  if [[ -z $_ghost ]]; then
    _ghost=1; _ghost_prompt=$PROMPT; PROMPT="%F{242}[ghost]%f $PROMPT"
    print -P "%F{242}ghost mode on · history paused · run ghostmode again to exit%f"
  else
    unset _ghost; PROMPT=$_ghost_prompt
    print -P "%F{242}ghost mode off · history resumed%f"
  fi
}

# bells — sound + notification when a command takes BELLS_AFTER seconds or more
BELLS_AFTER=${BELLS_AFTER:-10}
_bells_pre() { _bells_start=$EPOCHSECONDS; _bells_cmd=$1 }
_bells_post() {
  [[ -n $_bells_start ]] || return
  local took=$(( EPOCHSECONDS - _bells_start )); unset _bells_start
  (( took >= BELLS_AFTER )) || return
  [[ ${_bells_cmd%% *} == (nano|vim|vi|ssh|man|less|top|matrix|real|rëal|ghostmode|book|tape) ]] && return
  local msg=${${_bells_cmd//[\"\\]/}[1,60]}
  afplay /System/Library/Sounds/Glass.aiff &!
  osascript -e "display notification \"$msg · ${took}s\" with title \"Done\"" &>/dev/null &!
}
add-zsh-hook preexec _bells_pre
add-zsh-hook precmd _bells_post

# flex — your terminal stats
flex() {
  local hf=${HISTFILE:-~/.zsh_history}
  [[ -r $hf ]] || { print "No history yet"; return 1 }
  local total=$(wc -l < "$hf" | tr -d ' ')
  local boot=$(sysctl -n kern.boottime | sed 's/^{ sec = \([0-9]*\).*/\1/')
  local up=$(( EPOCHSECONDS - boot ))
  local top=$(export LC_ALL=C; sed 's/^: [0-9]*:[0-9]*;//' "$hf" | awk 'NF{print $1}' | sort | uniq -c | sort -rn | head -5)
  print; _grad "flex · $USER"; print
  print -nP "%F{183}commands  %f "; print "$total all time"
  print -nP "%F{183}uptime    %f "; print "$(( up / 86400 ))d $(( up % 86400 / 3600 ))h"
  print -nP "%F{183}shell     %f "; print "zsh $ZSH_VERSION"
  print -P "\n%F{183}top commands%f"
  local max=0 cnt cmd bar pct
  while read -r cnt cmd; do
    [[ -n $cnt ]] || continue
    (( max == 0 )) && max=$cnt
    bar=''; repeat $(( cnt * 20 / max > 0 ? cnt * 20 / max : 1 )) bar+='█'
    pct=$(( cnt * 100 / total ))
    printf "  %-10s " "$cmd"; print -P "%F{141}${bar}%f %F{242}${pct}%%%f"
  done <<< "$top"
  print
}

# spin — purple spinner while a command runs: spin npm install
spin() {
  (( $# )) || { print "Usage: spin <command>"; return 1 }
  setopt local_options no_notify no_monitor
  local log=$(mktemp -t spin) frames='⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏' i=1 start=$EPOCHSECONDS rc
  local label=${*//\%/%%}
  "$@" > "$log" 2>&1 &
  local pid=$!
  print -n '\e[?25l'
  {
    while kill -0 $pid 2>/dev/null; do
      print -nP "\r%F{141}${frames[i]}%f $label %F{242}· $(( EPOCHSECONDS - start ))s%f\e[K"
      (( i = i % 10 + 1 ))
      zselect -t 8 2>/dev/null
    done
    wait $pid; rc=$?
  } always {
    kill $pid 2>/dev/null
    print -n '\e[?25h'
  }
  local took=$(( EPOCHSECONDS - start ))
  if (( rc == 0 )); then
    print -P "\r%F{114}✓%f $label %F{242}· done in ${took}s%f\e[K"
  else
    print -P "\r%F{167}✗%f $label %F{242}· failed (exit $rc) after ${took}s%f\e[K"
    tail -n 15 "$log"
  fi
  rm -f "$log"
  return $rc
}

# aura — your aura of the day (new every day)
aura() {
  (
    RANDOM=${(%):-%D{%Y%m%d}}
    local -a moods=(untouchable mysterious unstoppable "low-key legendary" "main character" "in stealth mode" "dangerously calm" "on another frequency" untraceable "built different")
    local -a lucky=("git push" "matrix" "real" "recon" "flex" "ls -la" "cd ~" "brew upgrade" "clear" "ghostmode")
    local level=$(( RANDOM % 9000 + 1000 ))
    print; _grad "✦ aura level ${level[1]},${level[2,4]} ✦"
    print -P "%F{242}  mood: ${moods[RANDOM % $#moods + 1]}%f"
    print -P "%F{242}  lucky command: ${lucky[RANDOM % $#lucky + 1]}%f"
    print
  )
}
