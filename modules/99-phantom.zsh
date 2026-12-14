# ── phantom · help · update · doctor · version ───────────────────
#   phantom           all commands of the loaded modules
#   phantom update    pull the latest version from GitHub
#   phantom doctor    check that everything is in place
#   phantom version

PHANTOM_VERSION=$(cat "${PHANTOM_HOME:-.}/VERSION" 2>/dev/null)
PHANTOM_VERSION=${PHANTOM_VERSION:-dev}

phantom() {
  case $1 in
    update)     _ph_update ;;
    doctor)     _ph_doctor ;;
    version|-v) print -P "%F{141}phäntom tërminal%f v$PHANTOM_VERSION" ;;
    *)          _ph_help ;;
  esac
}

_ph_ok()   { print -P "%F{114}✓%f ${1//\%/%%}" }
_ph_warn() { print -P "%F{179}⚠%f ${1//\%/%%}" }
_ph_bad()  { print -P "%F{167}✗%f ${1//\%/%%}" }

_ph_help() {
  print
  print -P "%F{141}✦ phäntom tërminal%f %F{242}v$PHANTOM_VERSION%f"
  local -a rows=(
    "look|here|here [folder]|open a folder in Finder"
    "look|ghostmode|ghostmode|this window leaves no history"
    "look|aura|aura|your aura of the day"
    "look|flex|flex|your terminal stats"
    "look|spin|spin <command>|spinner for long commands"
    "look|matrix|matrix|purple digital rain"
    "look|real|real|your song + visualizer"
    "recon|recon|recon example.com|passive domain report"
    "recon|scanhome|scanhome [full]|devices on your home network"
    "recon|osint|osint|investigation cases · note · ev · tl · report"
    "recon|exifcheck|exifcheck photo.jpg|what a photo reveals"
    "money|fx|fx 100 chf eur|currency converter"
    "money|crypto|crypto btc eth|prices + 24h change"
    "money|compound|compound 5000 200 5% 10y|compound interest"
    "money|wealth|wealth|your net worth"
    "money|okx|okx pnl week|exact OKX PnL"
    "scalp|pairs|pairs|best pairs to scalp now"
    "scalp|book|book btc|live order book"
    "scalp|tape|tape btc|live trades + delta"
    "scalp|pos|pos btc 81200 80950 10 20|fee-aware position size"
    "scalp|guard|guard [on|off]|daily loss / trade limits"
  )
  local -A title=(look "vibe" recon "recon" money "money" scalp "scalp")
  local grp last='' fn usage desc row
  for row in $rows; do
    grp=${row%%|*}; row=${row#*|}
    fn=${row%%|*}; row=${row#*|}
    usage=${row%%|*}; desc=${row#*|}
    (( $+functions[$fn] )) || continue
    if [[ $grp != $last ]]; then print -P "\n%F{183}${title[$grp]}%f"; last=$grp; fi
    print -nP "  %F{141}${(r:28:)${usage//\%/%%}}%f"; print -P "%F{242}$desc%f"
  done
  print -P "\n%F{183}phantom%f"
  print -P "  %F{141}${(r:28:)${:-phantom update}}%f%F{242}get the latest version%f"
  print -P "  %F{141}${(r:28:)${:-phantom doctor}}%f%F{242}check your setup%f"
  print
}

_ph_update() {
  local dir=${PHANTOM_HOME:-}
  [[ -n $dir && -d $dir/.git ]] || { _ph_bad "not a git checkout: ${dir:-unknown} · clone from github first"; return 1 }
  local before=$(git -C "$dir" rev-parse --short HEAD 2>/dev/null)
  print -P "%F{242}checking github …%f"
  if ! git -C "$dir" pull --ff-only -q 2>/dev/null; then
    _ph_bad "update failed — local changes? see: git -C ${dir/#$HOME/~} status"
    return 1
  fi
  local after=$(git -C "$dir" rev-parse --short HEAD 2>/dev/null)
  if [[ $before == $after ]]; then
    _ph_ok "already up to date · v$PHANTOM_VERSION"
  else
    _ph_ok "updated $before → $after · v$(cat "$dir/VERSION" 2>/dev/null)"
    git -C "$dir" log --format='  %C(141)·%Creset %s' "$before..$after" 2>/dev/null
    print -P "%F{242}open a new Terminal window to load it%f"
  fi
}

_ph_doctor() {
  print
  print -P "%F{141}✦ phantom doctor%f %F{242}v$PHANTOM_VERSION%f"
  print

  print -P "%F{183}core%f"
  _ph_ok "zsh $ZSH_VERSION"
  local c
  for c in python3 git curl; do
    (( $+commands[$c] )) && _ph_ok "$c" || _ph_bad "$c missing · run: xcode-select --install"
  done
  (( $+commands[osascript] )) && _ph_ok "notifications (osascript)" || _ph_warn "osascript not found · no notifications"

  print -P "\n%F{183}optional%f"
  (( $+commands[nmap] )) && _ph_ok "nmap · scanhome works" || _ph_warn "nmap not installed · scanhome won't work"
  if say -v '?' 2>/dev/null | grep -q '^Whisper '; then _ph_ok "Whisper voice"
  else _ph_warn "Whisper voice missing · System Settings → Accessibility → Spoken Content"; fi
  if [[ -n $REAL_SONG && -r $REAL_SONG ]]; then _ph_ok "REAL_SONG · ${REAL_SONG:t}"
  else _ph_warn "REAL_SONG not set · real has nothing to play"; fi
  if security find-generic-password -s phantom-okx -a key &>/dev/null; then _ph_ok "OKX key in Keychain"
  else _ph_warn "no OKX key · run: okx setup (read-only key)"; fi

  print -P "\n%F{183}setup%f"
  if (( ${#PHANTOM_MODULES} )); then _ph_ok "modules: ${(j:, :)PHANTOM_MODULES}"; fi
  (( ${#PHANTOM_SKIP} )) && print -P "%F{242}  skipped: ${(j:, :)PHANTOM_SKIP}%f"
  local zrc=~/.zshrc old=0 m
  for m in '# quiet greeting' '# ── swag' 'phantom OSINT case toolkit' '# ── finance: fx' '# ── okx: exact PnL' '# ── scalp: tools'; do
    grep -qF -- "$m" "$zrc" 2>/dev/null && (( old++ ))
  done
  if (( old )); then
    _ph_bad "~/.zshrc still has $old old copy-pasted block(s) · they run twice next to phantom.zsh"
    print -P "%F{242}  keep only your own lines + the source line · a backup was made by install.sh%f"
  else
    _ph_ok "~/.zshrc is clean"
  fi
  if [[ -d ${PHANTOM_HOME:-}/.git ]]; then
    git -C "$PHANTOM_HOME" -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=5 fetch -q 2>/dev/null
    local behind=$(git -C "$PHANTOM_HOME" rev-list --count "HEAD..@{u}" 2>/dev/null)
    (( ${behind:-0} > 0 )) && _ph_warn "$behind update(s) available · phantom update" || _ph_ok "up to date with github"
  fi
  print
}
