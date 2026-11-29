#
# ~/.bashrc
#

# If not running interactively, don't do anything
[[ $- != *i* ]] && return

alias ls='ls --color=auto'
alias grep='grep --color=auto'
alias ll='ls -lh'

[ -r /etc/profile.d/contuxt-prompt.sh ] && . /etc/profile.d/contuxt-prompt.sh
