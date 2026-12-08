# ── vibe · matrix · rëal · whisper ───────────────────────────────

# matrix — purple digital rain, any key to exit
matrix() {
  local cols=$COLUMNS rows=$LINES x y key out
  local chars='ｱｲｳｴｵｶｷｸｹｺｻｼｽｾｿﾀﾁﾂﾃﾄﾅﾆﾇﾈﾉ0123456789'
  local n=$#chars
  local -a drops
  for (( x = 1; x <= cols; x++ )); do drops[x]=$(( -(RANDOM % rows) )); done
  print -n '\e[?1049h\e[?25l\e[2J'
  {
    while true; do
      out=''
      for (( x = 1; x <= cols; x += 2 )); do
        y=${drops[x]}
        (( y >= 1 && y <= rows ))       && out+="\e[${y};${x}H\e[38;5;189m${chars[RANDOM % n + 1]}"
        (( y-1 >= 1 && y-1 <= rows ))   && out+="\e[$((y-1));${x}H\e[38;5;141m${chars[RANDOM % n + 1]}"
        (( y-5 >= 1 && y-5 <= rows ))   && out+="\e[$((y-5));${x}H\e[38;5;98m${chars[RANDOM % n + 1]}"
        (( y-10 >= 1 && y-10 <= rows )) && out+="\e[$((y-10));${x}H\e[38;5;55m${chars[RANDOM % n + 1]}"
        (( y-15 >= 1 && y-15 <= rows )) && out+="\e[$((y-15));${x}H "
        (( drops[x] = y > rows + 15 ? -(RANDOM % rows) : y + 1 ))
      done
      print -n -- "$out"
      read -rs -t 0.05 -k 1 key && break
    done
  } always {
    print -n '\e[0m\e[?25h\e[?1049l'
  }
}

# rëal — play a song from your Mac with a purple visualizer, any key to stop
#   set the path to your own audio file:  REAL_SONG=/Users/you/Music/song.mp3
REAL_SONG=${REAL_SONG:-}

real() {
  [[ -n $REAL_SONG && -r $REAL_SONG ]] || { print "Song not found · set REAL_SONG=/path/to/song.mp3 in ~/.zshrc"; return 1 }
  afplay "$REAL_SONG" &!
  local pid=$! cols=$COLUMNS rows=$LINES key i row line out
  local title=${REAL_TITLE:-'IF WE BEING RËAL'} sub=${REAL_SUB:-'yeat · now playing · any key to stop'}
  local glitch='▓▒░#@&*'
  local -a shades=(55 92 98 135 141 183) hgt
  local nb=24 r0=$(( rows / 2 - 5 ))
  (( r0 < 1 )) && r0=1
  for (( i = 1; i <= nb; i++ )); do hgt[i]=3; done
  print -n '\e[?1049h\e[?25l\e[2J'
  {
    while kill -0 $pid 2>/dev/null; do
      local ttl='' ch
      for (( i = 1; i <= $#title; i++ )); do
        ch=${title[i]}
        [[ $ch != ' ' ]] && (( RANDOM % 12 == 0 )) && ch=${glitch[RANDOM % $#glitch + 1]}
        ttl+=$ch
      done
      local p1=$(( (cols - $#title) / 2 )) p2=$(( (cols - $#sub) / 2 )) bx=$(( (cols - nb * 2) / 2 ))
      (( p1 < 1 )) && p1=1; (( p2 < 1 )) && p2=1; (( bx < 1 )) && bx=1
      out="\e[${r0};1H\e[2K\e[${r0};${p1}H\e[38;5;183m${ttl}"
      out+="\e[$((r0 + 1));1H\e[2K\e[$((r0 + 1));${p2}H\e[38;5;242m${sub}"
      for (( i = 1; i <= nb; i++ )); do
        (( hgt[i] += RANDOM % 5 - 2 ))
        (( hgt[i] < 1 )) && hgt[i]=1; (( hgt[i] > 7 )) && hgt[i]=7
      done
      for (( row = 7; row >= 1; row-- )); do
        line=''
        for (( i = 1; i <= nb; i++ )); do
          if (( hgt[i] >= row )); then line+="\e[38;5;${shades[row < 6 ? row : 6]}m█ "; else line+='  '; fi
        done
        out+="\e[$((r0 + 10 - row));1H\e[2K\e[$((r0 + 10 - row));${bx}H${line}"
      done
      print -n -- "$out"
      read -rs -t 0.12 -k 1 key && break
    done
  } always {
    kill $pid 2>/dev/null
    print -n '\e[0m\e[?25h\e[?1049l'
  }
}
alias rëal=real

# whisper — quiet "welcome back" when a new window opens (WHISPER=off to disable)
WHISPER=${WHISPER:-on}
[[ $WHISPER == on && -o interactive ]] && { say -v Whisper "welcome back, $USER" 2>/dev/null & } 2>/dev/null
