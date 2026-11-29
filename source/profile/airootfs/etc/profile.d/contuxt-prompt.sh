# Teal prompt for interactive bash. Login shells get it through /etc/profile;
# terminals in the desktop session get it from ~/.bashrc.
if [ -n "${BASH_VERSION:-}" ] && [[ $- == *i* ]]; then
    PS1='\[\e[38;2;46;139;139m\]\u@\h\[\e[0m\] \[\e[1m\]\W\[\e[0m\] \$ '
fi
