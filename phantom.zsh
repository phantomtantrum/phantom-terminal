# phäntom tërminal — loader
#
#   source this file from ~/.zshrc:
#     source ~/.phantom-terminal/phantom.zsh
#
#   skip modules you don't want (names without the number), before the source line:
#     PHANTOM_SKIP=(scalp okx)

PHANTOM_HOME=${${(%):-%x}:A:h}

for _p in $PHANTOM_HOME/modules/*.zsh(N); do
  (( ${PHANTOM_SKIP[(I)${${_p:t:r}#*-}]} )) && continue
  source "$_p"
done
unset _p
