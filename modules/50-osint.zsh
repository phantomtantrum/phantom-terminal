# ~/.zsh/osint.zsh — phantom OSINT case toolkit
#
#   osint new <name> [--self]   create a case (scope first)
#   osint open <name> · osint close · osint ls
#   osint recon <domain>        run recon and save it as evidence
#   osint checklist · osint check <n> · osint go <n>   (self-audit cases)
#   note "text" · ev <file|url> · tl · report · exifcheck <photo>
#
# Everything is stored locally in ~/osint/cases/<name>/
# Network is used only by: ev <url> (one normal page request),
# osint recon (same as your recon), osint go (opens a site in your browser).

OSINT_HOME=${OSINT_HOME:-$HOME/osint/cases}
zmodload zsh/datetime

# ── helpers ────────────────────────────────────────────────────────
_o_now()  { strftime '%Y-%m-%d %H:%M' $EPOCHSECONDS }
_o_ok()   { print -P "%F{114}✓%f ${1//\%/%%}" }
_o_err()  { print -P "%F{167}✗%f ${1//\%/%%}" >&2; return 1 }
_o_need() { [[ -n $OSINT_CASE ]] || _o_err "no open case · osint open <name>  or  osint new <name>" }
_o_log()  { print -r -- "$(_o_now)  $1" >> "$OSINT_DIR/timeline.log" }
_o_meta() { sed -n "s/^$1=//p" "$2/.case" 2>/dev/null }
_o_row()  { [[ -n ${2// /} ]] || return 0; print -nP "%F{183}${(r:9:)1}%f "; print -r -- "$2" }
_o_next() { local l=$(wc -l < "$OSINT_DIR/evidence/index.tsv"); print $(( l )) }
_o_addev() {   # _o_addev <n> <source> <file>
  local h=$(shasum -a 256 "$3" | cut -d' ' -f1)
  print -r -- "$1"$'\t'"$(_o_now)"$'\t'"$2"$'\t'"$h"$'\t'"${3:t}" >> "$OSINT_DIR/evidence/index.tsv"
  _o_log "evidence #$1  $2"
  REPLY=$h
}

# active case shows in the prompt: [name] phantom ~ %
setopt prompt_subst
[[ $PROMPT == *'${_o_tag}'* ]] || PROMPT='${_o_tag}'"$PROMPT"
_o_set() {
  if [[ -n $1 ]]; then
    OSINT_CASE=$1; OSINT_DIR=$OSINT_HOME/$1; _o_tag="%F{242}[$1]%f "
  else
    unset OSINT_CASE OSINT_DIR _o_tag
  fi
}

# ── osint <command> ────────────────────────────────────────────────
osint() {
  local cmd=$1; (( $# )) && shift
  case $cmd in
    new)       _o_new "$@" ;;
    open)      _o_open "$@" ;;
    close)     _o_close ;;
    ls|list)   _o_ls ;;
    recon)     _o_recon "$@" ;;
    checklist) _o_checklist ;;
    check)     _o_check "$@" ;;
    go)        _o_go "$@" ;;
    *)         _o_help ;;
  esac
}

_o_help() {
  print -P "%F{141}osint%f %F{242}· case toolkit%f"
  print -P "  %F{183}osint new%f <name> [--self]   create a case"
  print -P "  %F{183}osint open%f <name> · %F{183}close%f · %F{183}ls%f"
  print -P "  %F{183}osint recon%f <domain>        recon saved as evidence"
  print -P "  %F{183}osint checklist%f · %F{183}check%f <n> · %F{183}go%f <n>   self-audit"
  print -P "  %F{183}note%f \"text\" · %F{183}ev%f <file|url> · %F{183}tl%f · %F{183}report%f · %F{183}exifcheck%f <photo>"
}

_o_new() {
  local name=$1 self=0 type='' target='' purpose='' consent=''
  [[ $1 == --self ]] && { self=1; name=$2 }
  [[ $2 == --self ]] && self=1
  [[ $name =~ '^[a-z0-9][a-z0-9_-]*$' ]] || { _o_err "usage: osint new <name> [--self]  (lowercase, digits, - and _)"; return 1 }
  local dir=$OSINT_HOME/$name
  [[ -e $dir ]] && { _o_err "case '$name' already exists · osint open $name"; return 1 }

  if (( self )); then
    type=self; target="$USER (myself)"; purpose="digital footprint self-audit"; consent="self"
  else
    while true; do
      read -r "type?target type [domain/org/persona]: "
      [[ $type == (domain|org|persona) ]] && break
      [[ $type == self ]] && { print "use: osint new $name --self"; return 1 }
      print -P "%F{242}choose domain, org or persona · real people only via --self (yourself)%f"
    done
    [[ $type == persona ]] && print -P "%F{242}persona = fictional training identity with instructor-provided data%f"
    while [[ -z $target  ]]; do read -r "target?target      : "; done
    while [[ -z $purpose ]]; do read -r "purpose?purpose     : "; done
    while [[ -z $consent ]]; do read -r "consent?consent/auth: "; done
  fi

  mkdir -p "$dir/evidence" || return 1
  print -r -- "type=$type
status=open
created=$(_o_now)" > "$dir/.case"
  cat > "$dir/scope.md" <<SCOPE
# Case: $name

- created: $(_o_now)
- type: $type
- target: $target
- purpose: $purpose
- consent / authorization: $consent

## Boundaries
- passive collection of publicly available information only
- no logging into others' accounts, no social engineering, no contacting the target
- real people only via --self (your own footprint)
SCOPE
  print -r -- "# Notes — $name" > "$dir/notes.md"
  print -r -- "n"$'\t'"added"$'\t'"source"$'\t'"sha256"$'\t'"file" > "$dir/evidence/index.tsv"

  _o_set "$name"
  _o_log "case opened · $type · $target"
  _o_ok "case created · ${dir/#$HOME/\~}"
  print -P "%F{242}  scope.md · notes.md · timeline.log · evidence/%f"

  if (( self )); then
    cat > "$dir/checklist.md" <<'LIST'
1. [ ] Search your full name (+ city) · osint go 1
2. [ ] Check your email on haveibeenpwned · osint go 2
3. [ ] Search your own usernames on sites you use (manually)
4. [ ] exifcheck your recent photos before posting
5. [ ] Review privacy settings: Instagram, TikTok, LinkedIn, Facebook
6. [ ] Review your Google data and privacy · osint go 6
LIST
    print; _o_checklist
  fi
}

_o_open() {
  [[ -n $1 && -d $OSINT_HOME/$1 ]] || { _o_err "no case '$1' · osint ls"; return 1 }
  _o_set "$1"
  sed -i '' 's/^status=closed/status=open/' "$OSINT_DIR/.case"
  _o_log "case resumed"
  _o_ok "opened $1 · $(_o_meta type $OSINT_DIR)"
}

_o_close() {
  _o_need || return 1
  sed -i '' 's/^status=open/status=closed/' "$OSINT_DIR/.case"
  _o_log "case closed"
  _o_ok "closed $OSINT_CASE"
  _o_set ''
}

_o_ls() {
  local d n t s ev rep
  local -a dirs=($OSINT_HOME/*(/N))
  (( $#dirs )) || { print -P "%F{242}no cases yet · osint new <name>%f"; return 0 }
  for d in $dirs; do
    n=${d:t}; t=$(_o_meta type $d); s=$(_o_meta status $d)
    ev=$(( $( { wc -l < "$d/evidence/index.tsv"; } 2>/dev/null || print 1) - 1 ))
    rep=''; [[ -f $d/report.md ]] && rep=' · report.md'
    if [[ $s == open ]]; then
      print -P "%F{141}●%f ${(r:16:)n} ${(r:8:)t} open    $ev evidence$rep"
    else
      print -P "%F{242}○ ${(r:16:)n} ${(r:8:)t} closed  $ev evidence$rep%f"
    fi
  done
  [[ -n $OSINT_CASE ]] && print -P "%F{242}active: $OSINT_CASE%f"
}

# ── self-audit checklist ───────────────────────────────────────────
_o_checklist() {
  _o_need || return 1
  [[ -f $OSINT_DIR/checklist.md ]] || { _o_err "this case has no checklist (only --self cases)"; return 1 }
  print -P "%F{141}self-audit checklist%f"
  local line
  while IFS= read -r line; do
    if [[ $line == *'[x]'* ]]; then print -P "%F{114}${line//\%/%%}%f"
    else print -r -- "$line"; fi
  done < "$OSINT_DIR/checklist.md"
  print -P "%F{242}mark done: osint check <n> · open link: osint go <n>%f"
}

_o_check() {
  _o_need || return 1
  [[ $1 == <1-9> ]] || { _o_err "usage: osint check <n>"; return 1 }
  sed -i '' "s/^$1\. \[ \]/$1. [x]/" "$OSINT_DIR/checklist.md"
  _o_log "checklist #$1 done"
  _o_checklist
}

_o_go() {
  _o_need || return 1
  [[ $(_o_meta type $OSINT_DIR) == self ]] || { _o_err "osint go works only in a --self case"; return 1 }
  case $1 in
    1) local q enc
       read -r "q?your name (+ city): "
       [[ -n $q ]] || return 1
       enc=$(python3 -c 'import sys, urllib.parse; print(urllib.parse.quote_plus(sys.argv[1]))' "$q")
       open "https://duckduckgo.com/?q=$enc" ;;
    2) open "https://haveibeenpwned.com" ;;
    6) open "https://myaccount.google.com/data-and-privacy" ;;
    *) print "items with links: 1, 2, 6"; return 1 ;;
  esac
  _o_log "opened checklist link #$1"
}

# ── notes, evidence, timeline, report ──────────────────────────────
note() {
  _o_need || return 1
  [[ -n $* ]] || { _o_err 'usage: note "text"'; return 1 }
  local n=$(( $(grep -c '^- \*\*#' "$OSINT_DIR/notes.md") + 1 ))
  print -r -- "- **#$n** $(_o_now) — $*" >> "$OSINT_DIR/notes.md"
  _o_log "note #$n  $*"
  _o_ok "note #$n · $(strftime '%H:%M' $EPOCHSECONDS)"
}

function ev {
  _o_need || return 1
  local src=$1 n num out
  [[ -n $src ]] || { _o_err "usage: ev <file|url>"; return 1 }
  n=$(_o_next); num=${(l:3::0:)n}
  if [[ $src == http(s|)://* ]]; then
    local slug=${${src#*://}//[^A-Za-z0-9.]/-}
    out=$OSINT_DIR/evidence/$num-${slug[1,60]}.html
    local res=$(curl -sL --max-time 20 --max-filesize 50000000 -A 'Mozilla/5.0' \
                  -o "$out" -w '%{http_code} %{url_effective}' "$src")
    local code=${res%% *} final=${res#* }
    if [[ $code != 2* ]]; then rm -f "$out"; _o_err "could not save page (HTTP ${code:-error})"; return 1; fi
    [[ $final != $src ]] && src="$src -> $final"
  elif [[ -f $src ]]; then
    out=$OSINT_DIR/evidence/$num-${src:t}
    cp -p "$src" "$out" || return 1
    src=${src:A}
  else
    _o_err "not a file or http(s) URL: $src"; return 1
  fi
  _o_addev "$n" "$src" "$out"
  local kb=$(( $(stat -f%z "$out") / 1024 ))
  _o_ok "evidence #$n · ${kb} KB · sha256 ${REPLY[1,4]}…${REPLY[-4,-1]}"
}
alias ev='noglob ev'   # URLs with ? and & work without quotes

tl() {
  _o_need || return 1
  local line
  while IFS= read -r line; do
    print -nP "%F{242}${line[6,16]}%f  "; print -r -- "${line[19,-1]}"
  done < "$OSINT_DIR/timeline.log"
}

report() {
  _o_need || return 1
  local d=$OSINT_DIR r=$OSINT_DIR/report.md
  local nn=$(grep -c '^- \*\*#' "$d/notes.md")
  local ne=$(( $(wc -l < "$d/evidence/index.tsv") - 1 ))
  {
    cat "$d/scope.md"
    print "\n## Notes\n"
    grep '^- \*\*#' "$d/notes.md" || print "_no notes_"
    print "\n## Evidence\n"
    if (( ne > 0 )); then
      print "| # | file | source | sha256 | added |"
      print "|---|---|---|---|---|"
      tail -n +2 "$d/evidence/index.tsv" | while IFS=$'\t' read -r n dt src h f; do
        print -r -- "| $n | $f | ${src//\|/\\|} | \`$h\` | $dt |"
      done
    else
      print "_no evidence_"
    fi
    [[ -f $d/checklist.md ]] && { print "\n## Self-audit checklist\n"; cat "$d/checklist.md" }
    print "\n## Timeline\n"
    print '```'; cat "$d/timeline.log"; print '```'
    print "\n---\n_Generated $(_o_now) · phantom osint toolkit_"
  } > "$r"
  _o_log "report generated"
  _o_ok "report.md · scope · $nn notes · $ne evidence · timeline"
  print -P "%F{242}  open it: open -e ${r/#$HOME/\~}%f"
}

# ── recon into the case ────────────────────────────────────────────
_o_recon() {
  _o_need || return 1
  [[ -n $1 ]] || { _o_err "usage: osint recon example.com"; return 1 }
  (( $+functions[recon] )) || { _o_err "recon is not defined in your ~/.zshrc"; return 1 }
  local n=$(_o_next)
  local f=$OSINT_DIR/evidence/${(l:3::0:)n}-recon-${1//[^A-Za-z0-9.]/-}-$(strftime '%Y-%m-%d-%H%M' $EPOCHSECONDS).txt
  recon "$1" | tee /dev/tty | sed $'s/\e\\[[0-9;]*m//g' > "$f"
  _o_addev "$n" "recon $1" "$f"
  _o_ok "report → evidence/${f:t}"
  local subs=$(sed -n '/── Subdomains/,$p' "$f" | grep -cE '^  [a-z0-9.-]+$')
  (( subs > 0 )) && note "recon $1: $subs subdomains found (evidence #$n)"
}

# ── what a photo reveals ───────────────────────────────────────────
exifcheck() {
  local f=$1 k v
  [[ -f $f ]] || { _o_err "usage: exifcheck <photo>"; return 1 }
  mdimport "$f" &>/dev/null
  local -A m
  for k in AcquisitionMake AcquisitionModel ContentCreationDate Latitude Longitude Altitude Creator PixelWidth PixelHeight; do
    v=$(mdls -raw -name kMDItem$k "$f" 2>/dev/null)
    [[ $v == '(null)' ]] && v=''
    m[$k]=$v
  done
  print -P "%F{141}── ${${f:t}//\%/%%} ──%f"
  _o_row camera   "${m[AcquisitionMake]} ${m[AcquisitionModel]}"
  _o_row taken    "${m[ContentCreationDate]}"
  _o_row size     "${m[PixelWidth]:+${m[PixelWidth]}×${m[PixelHeight]}}"
  _o_row software "${m[Creator]}"
  local gps=no
  if [[ -n ${m[Latitude]} ]]; then
    gps=yes
    print -nP "%F{183}GPS      %f "
    printf '%.4f, %.4f' "${m[Latitude]}" "${m[Longitude]}"
    print -P "  %F{179}⚠ location embedded%f"
    [[ -n ${m[Altitude]} ]] && _o_row altitude "$(printf '%.0f' "${m[Altitude]}") m"
    print -P "%F{242}tip: iPhone → Share → Options → Location off · Mac Photos → Export without location%f"
  else
    print -P "%F{183}GPS      %f %F{114}none ✓%f"
  fi
  [[ -z ${m[AcquisitionModel]}${m[ContentCreationDate]}${m[Latitude]} ]] &&
    print -P "%F{242}little metadata found — the photo may already be stripped%f"
  [[ -n $OSINT_CASE ]] && _o_log "exifcheck ${f:t} · GPS: $gps"
  return 0
}

# ── Tab completion (if completion is enabled) ──────────────────────
_o_complete() {
  if (( CURRENT == 2 )); then compadd new open close ls recon checklist check go help
  elif [[ $words[2] == open ]]; then compadd $OSINT_HOME/*(/N:t)
  fi
}
(( $+functions[compdef] )) && compdef _o_complete osint
