# ── greeting · typewriter + quote of the day ──────────────────────
#   Good evening, phantom · Saturday, 5 December
#   "Security is a process, not a product."
#     — Bruce Schneier
# Turn off with PHANTOM_GREETING=off before loading.

zmodload zsh/zselect

# print a prompt-formatted string letter by letter
_type() {
  local s=${(%)1} i esc=$'\e' buf
  for (( i = 1; i <= $#s; i++ )); do
    if [[ ${s[i]} == $esc ]]; then
      buf=''
      while (( i <= $#s )); do buf+=${s[i]}; [[ ${s[i]} == m ]] && break; (( i++ )); done
      print -rn -- "$buf"
    else
      print -rn -- "${s[i]}"
      zselect -t 1 2>/dev/null
    fi
  done
  print
}

if [[ ${PHANTOM_GREETING:-on} == on && -o interactive ]]; then
  () {
    local h=${(%):-%D{%H}} hello
    if   (( h >= 5  && h < 12 )); then hello='Good morning'
    elif (( h >= 12 && h < 18 )); then hello='Good afternoon'
    elif (( h >= 18 && h < 23 )); then hello='Good evening'
    else                               hello='Hello, night owl'
    fi
    local -a days=(Sunday Monday Tuesday Wednesday Thursday Friday Saturday)
    local -a months=(January February March April May June July August September October November December)
    local wd=${(%):-%D{%w}} mo=${(%):-%D{%m}}
    _type "%F{183}$hello, %F{141}%n%f %F{242}· ${days[wd+1]}, %D{%f} ${months[mo]}%f"
  }

  () {
    local -a q=(
      "Simplicity is prerequisite for reliability.|Edsger W. Dijkstra"
      "Talk is cheap. Show me the code.|Linus Torvalds"
      "Any sufficiently advanced technology is indistinguishable from magic.|Arthur C. Clarke"
      "The best way to predict the future is to invent it.|Alan Kay"
      "Premature optimization is the root of all evil.|Donald Knuth"
      "Security is a process, not a product.|Bruce Schneier"
      "Make it work, make it right, make it fast.|Kent Beck"
      "Programs must be written for people to read.|Harold Abelson"
      "There are only two hard things in Computer Science: cache invalidation and naming things.|Phil Karlton"
      "Code is like humor. When you have to explain it, it's bad.|Cory House"
      "Amateurs hack systems, professionals hack people.|Bruce Schneier"
      "Simple things should be simple, complex things should be possible.|Alan Kay"
    )
    local pick=${q[RANDOM % $#q + 1]}
    print -P "%F{242}\"${pick%%|*}\"%f"
    print -P "%F{242}  — ${pick##*|}%f"
    print
  }
fi
