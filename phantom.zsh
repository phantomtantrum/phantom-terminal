# phäntom tërminal — loader
#
#   source this file from ~/.zshrc:
#     source ~/.phantom-terminal/phantom.zsh
#
#   skip modules you don't want (names without the number), before the source line:
#     PHANTOM_SKIP=(scalp okx)
#
#   type `phantom` for all commands, `phantom update` to update

PHANTOM_HOME=${${(%):-%x}:A:h}
typeset -ga PHANTOM_MODULES=()

for _p in $PHANTOM_HOME/modules/*.zsh(N); do
  (( ${PHANTOM_SKIP[(I)${${_p:t:r}#*-}]} )) && continue
  source "$_p" && PHANTOM_MODULES+=${${_p:t:r}#*-}
done
unset _p
