# ==========================================================
#                    ~/.bashrc  —  riced
# ==========================================================

# Interactive shells only
[[ $- != *i* ]] && return

# Use UTF-8 only if the system hasn't set it (fixes prompt wrapping on minimal distros)
case "${LC_ALL:-${LC_CTYPE:-$LANG}}" in
    *UTF-8*|*utf8*|*UTF8*|*utf-8*) ;;
    *) export LANG=C.UTF-8; unset LC_ALL ;;
esac


# ---------- SETTINGS (set to 0 to disable) ----------
SHOW_WELCOME=1        # welcome banner on new shell
SHOW_CMD_TIME=1       # show duration of commands slower than 3s
CMD_TIME_MIN_MS=3000

# ==========================================================
#  COLORS
#  Two sets on purpose:
#    C_*  = raw escapes   -> for printf / echo (welcome, etc.)
#    P_*  = \[ \]-wrapped -> ONLY inside PS1 (so line-wrapping works)
# ==========================================================
C_RESET=$'\e[0m';  C_BOLD=$'\e[1m';  C_DIM=$'\e[2m'
C_RED=$'\e[31m';   C_GREEN=$'\e[32m'; C_YELLOW=$'\e[33m'
C_BLUE=$'\e[34m';  C_MAGENTA=$'\e[35m'; C_CYAN=$'\e[36m'
C_GRAY=$'\e[90m';  C_BRED=$'\e[91m';  C_BGREEN=$'\e[92m'
C_BYELLOW=$'\e[93m'; C_BBLUE=$'\e[94m'; C_BMAGENTA=$'\e[95m'; C_BCYAN=$'\e[96m'

for __c in RESET BOLD DIM RED GREEN YELLOW BLUE MAGENTA CYAN GRAY BRED BGREEN BYELLOW BBLUE BMAGENTA BCYAN; do
    __v="C_$__c"
    printf -v "P_$__c" '\\[%s\\]' "${!__v}"
done
unset __c __v

# ==========================================================
#  COMMAND TIMER  (uses bash 5's $EPOCHREALTIME)
# ==========================================================
__timer_start() { [[ -z $__t_start ]] && __t_start=${EPOCHREALTIME//[.,]/}; }
trap '__timer_start' DEBUG

__fmt_duration() {          # $1 = milliseconds
    local ms=$1 s m h
    (( s = ms / 1000, m = s / 60, h = m / 60 ))
    if   (( h > 0 )); then printf '%dh%dm' "$h" $((m % 60))
    elif (( m > 0 )); then printf '%dm%ds' "$m" $((s % 60))
    else printf '%d.%ds' "$s" $(( (ms % 1000) / 100 ))
    fi
}

# ==========================================================
#  GIT  (one fast `git status` call)
#  shows:  branch  ↑ahead ↓behind  +staged !modified ?untracked
# ==========================================================
__git_segment() {
    local line branch oid ahead=0 behind=0 staged=0 modified=0 untracked=0 conflict=0
    local out
    out=$(git status --porcelain=v2 --branch 2>/dev/null) || return

    while IFS= read -r line; do
        case $line in
            '# branch.oid '*)  oid=${line#\# branch.oid } ;;
            '# branch.head '*) branch=${line#\# branch.head } ;;
            '# branch.ab '*)
                line=${line#\# branch.ab +}
                ahead=${line%% *}; behind=${line##*-} ;;
            '? '*) ((untracked++)) ;;
            'u '*) ((conflict++)) ;;
            [12]' '*)
                [[ ${line:2:1} != . ]] && ((staged++))
                [[ ${line:3:1} != . ]] && ((modified++)) ;;
        esac
    done <<< "$out"

    [[ $branch == '(detached)' ]] && branch="➦ ${oid:0:7}"

    local s=""
    (( ahead ))     && s+=" ${P_BCYAN}↑$ahead"
    (( behind ))    && s+=" ${P_BCYAN}↓$behind"
    (( conflict ))  && s+=" ${P_BRED}✖$conflict"
    (( staged ))    && s+=" ${P_BGREEN}+$staged"
    (( modified ))  && s+=" ${P_BYELLOW}!$modified"
    (( untracked )) && s+=" ${P_GRAY}?$untracked"
    [[ -z $s ]]     && s=" ${P_BGREEN}✓"

    printf '%s' "${P_GREEN}─[${P_BMAGENTA} ${branch}${s}${P_GREEN}]"
}

# ==========================================================
#  PROMPT
#  ┌──(user@host)-[~/path]─[ main ✓]─[venv]
#  └─$
# ==========================================================
__prompt() {
    local exit=$?                     # MUST be first line

    # --- command duration ---
    local dur=""
    if [[ -n $__t_start && $SHOW_CMD_TIME == 1 ]]; then
        local now=${EPOCHREALTIME//[.,]/}
        local ms=$(( (now - __t_start) / 1000 ))
        (( ms >= CMD_TIME_MIN_MS )) && dur=" ${P_BYELLOW}⏱ $(__fmt_duration "$ms")"
    fi

    # --- exit status (with signal name, e.g. 130 -> INT) ---
    local status=""
    if (( exit != 0 )); then
        local sig=""
        (( exit > 128 && exit < 160 )) && sig=$(kill -l $((exit - 128)) 2>/dev/null) && sig=" $sig"
        status=" ${P_BRED}✘ ${exit}${sig}"
    fi

    # --- user color: red if root ---
    local ucol=$P_BCYAN scol=$P_BYELLOW sym='$'
    (( EUID == 0 )) && ucol=$P_BRED scol=$P_BRED sym='#'

    # --- extras ---
    local extra=""
    [[ -n $VIRTUAL_ENV ]]  && extra+="${P_GREEN}─[${P_BYELLOW}🐍 ${VIRTUAL_ENV##*/}${P_GREEN}]"
    [[ -n $CONDA_DEFAULT_ENV && $CONDA_DEFAULT_ENV != base ]] && extra+="${P_GREEN}─[${P_BYELLOW}🐍 ${CONDA_DEFAULT_ENV}${P_GREEN}]"
    [[ -n $SSH_CONNECTION ]] && extra+="${P_GREEN}─[${P_BRED}ssh${P_GREEN}]"
    local jobs_n; jobs_n=$(jobs -p | wc -l)
    (( jobs_n > 0 )) && extra+="${P_GREEN}─[${P_BBLUE}⚙ ${jobs_n}${P_GREEN}]"

    local title='\[\e]0;\u@\h: \w\a\]'   # terminal window title

    PS1="${title}${P_GREEN}┌──(${P_BOLD}${ucol}\u${P_RESET}${P_GREEN}@${P_BOLD}${P_BMAGENTA}\h${P_RESET}${P_GREEN})-[${P_BBLUE}\w${P_GREEN}]$(__git_segment)${extra}${dur}${status}${P_RESET}\n"
    PS1+="${P_GREEN}└─${P_BOLD}${scol}${sym}${P_RESET} "

    history -a                         # save history right away (share between tabs)
    unset __t_start
}
PROMPT_COMMAND=__prompt
PS2="${P_GREEN}  ╰─▸ ${P_RESET}"

# ==========================================================
#  HISTORY
# ==========================================================
HISTSIZE=50000
HISTFILESIZE=100000
HISTCONTROL=ignoreboth:erasedups
HISTIGNORE='ls:ll:la:l:cd:pwd:exit:clear:c:cls:history'
HISTTIMEFORMAT='%F %T  '

shopt -s histappend cmdhist
shopt -s checkwinsize autocd cdspell dirspell globstar nocaseglob

# ==========================================================
#  READLINE / COMPLETION
# ==========================================================
bind 'set completion-ignore-case on'      2>/dev/null
bind 'set show-all-if-ambiguous on'       2>/dev/null
bind 'set colored-stats on'               2>/dev/null
bind 'set colored-completion-prefix on'   2>/dev/null
bind 'set mark-symlinked-directories on'  2>/dev/null
# type the start of a command, then Up/Down to search history for it
bind '"\e[A": history-search-backward'    2>/dev/null
bind '"\e[B": history-search-forward'     2>/dev/null

[[ -r /usr/share/bash-completion/bash_completion ]] && . /usr/share/bash-completion/bash_completion

# fzf: Ctrl+R fuzzy history, Ctrl+T file picker (if installed)
if command -v fzf >/dev/null; then
    eval "$(fzf --bash 2>/dev/null)" 2>/dev/null || {
        [[ -r /usr/share/doc/fzf/examples/key-bindings.bash ]] && . /usr/share/doc/fzf/examples/key-bindings.bash
    }
fi

# Colored man pages
export LESS_TERMCAP_mb=$'\e[1;31m' LESS_TERMCAP_md=$'\e[1;36m' LESS_TERMCAP_me=$'\e[0m'
export LESS_TERMCAP_so=$'\e[1;44;33m' LESS_TERMCAP_se=$'\e[0m'
export LESS_TERMCAP_us=$'\e[1;32m' LESS_TERMCAP_ue=$'\e[0m'
export LESS='-R'
export EDITOR=${EDITOR:-nano}

# ==========================================================
#  ALIASES
# ==========================================================
if command -v eza >/dev/null; then          # modern ls, if installed
    alias ls='eza --icons=auto --group-directories-first'
    alias ll='eza -lah --icons=auto --group-directories-first --git'
    alias la='eza -a --icons=auto --group-directories-first'
    alias lt='eza --tree --level=2 --icons=auto'
else
    alias ls='ls --color=auto --group-directories-first'
    alias ll='ls -lah --color=auto --group-directories-first'
    alias la='ls -A --color=auto'
    alias lt='ls -lhtr --color=auto'        # sorted by time
fi
alias l='ls -CF'

command -v batcat >/dev/null && ! command -v bat >/dev/null && alias bat='batcat'

alias grep='grep --color=auto'
alias diff='diff --color=auto'
alias ip='ip -color=auto'
alias cls='clear' c='clear'

alias ..='cd ..' ...='cd ../..' ....='cd ../../..'
alias -- -='cd -'

alias cp='cp -iv' mv='mv -iv' mkdir='mkdir -pv'   # ask before overwrite
alias df='df -h' du='du -h' free='free -h'
alias ports='ss -tulnp'
alias path='echo -e ${PATH//:/\\n}'
alias reload='source ~/.bashrc && echo "${C_BGREEN}✓ bashrc reloaded${C_RESET}"'
alias h='history | tail -30'
alias hg='history | grep'

alias py='python3'
alias serve='python3 -m http.server 8000'
alias venv='python3 -m venv .venv && source .venv/bin/activate'
alias activate='source .venv/bin/activate'

# Git
alias g='git'
alias gs='git status -sb'
alias ga='git add'
alias gaa='git add -A'
alias gc='git commit'
alias gcm='git commit -m'
alias gp='git push'
alias gpl='git pull'
alias gco='git checkout'
alias gb='git branch'
alias gd='git diff'
alias gl='git log --graph --pretty=format:"%C(yellow)%h%C(reset) %C(cyan)%ar%C(reset) %s %C(magenta)%d%C(reset)" -20'

# Package manager (works on Debian/Ubuntu-style distros)
if command -v apt >/dev/null; then
    alias update='sudo apt update && sudo apt upgrade -y'
    alias install='sudo apt install'
    (( EUID == 0 )) && alias update='apt update && apt upgrade -y' install='apt install'
fi

# ==========================================================
#  FUNCTIONS
# ==========================================================
mkcd()  { mkdir -p -- "$1" && cd -- "$1"; }
ff()    { find . -iname "*$1*" 2>/dev/null; }
ftext() { grep -rnI --color=auto -- "$1" .; }
bak()   { cp -r -- "$1" "$1.bak.$(date +%Y%m%d-%H%M%S)" && echo "backed up → $1.bak.*"; }

# up 3  ->  cd ../../..
up() { local d=""; for ((i=0; i<${1:-1}; i++)); do d+="../"; done; cd "$d" || return; }

# cd, then list
cl() { cd "${1:-$HOME}" && ls; }

extract() {
    [[ -f $1 ]] || { echo "extract: '$1' is not a file"; return 1; }
    case "$1" in
        *.tar.gz|*.tgz)   tar xzf "$1" ;;
        *.tar.xz|*.txz)   tar xJf "$1" ;;
        *.tar.bz2|*.tbz2) tar xjf "$1" ;;
        *.tar.zst)        tar --zstd -xf "$1" ;;
        *.tar)            tar xf "$1" ;;
        *.zip|*.jar|*.apk) unzip "$1" ;;
        *.7z)             7z x "$1" ;;
        *.rar)            unrar x "$1" ;;
        *.gz)             gunzip "$1" ;;
        *.xz)             unxz "$1" ;;
        *.bz2)            bunzip2 "$1" ;;
        *.zst)            unzstd "$1" ;;
        *.Z)              uncompress "$1" ;;
        *) echo "extract: unsupported archive '$1'"; return 1 ;;
    esac
}

# weather [city]   — needs internet
weather() { curl -s "wttr.in/${1:-}?0"; }
# cheat <command>  — quick cheatsheet, needs internet
cheat()   { curl -s "cht.sh/$1"; }

# ==========================================================
#  WELCOME
# ==========================================================
__welcome() {
    local up mem os
    os=$(. /etc/os-release 2>/dev/null && echo "$PRETTY_NAME")
    up=$(uptime -p 2>/dev/null | sed 's/^up //')
    mem=$(awk '/MemTotal/{t=$2} /MemAvailable/{a=$2} END{if(t) printf "%.1f / %.1f GiB", (t-a)/1048576, t/1048576}' /proc/meminfo 2>/dev/null)

    local h=$(date +%H) greet="Hello"
    (( 10#$h < 12 )) && greet="Good morning" || { (( 10#$h < 18 )) && greet="Good afternoon" || greet="Good evening"; }

    printf '\n'
    printf '  %s%s%s, %s%s%s!\n' "$C_BOLD$C_BCYAN" "$greet" "$C_RESET" "$C_BOLD$C_BMAGENTA" "$USER" "$C_RESET"
    printf '  %s%s%s\n\n' "$C_GRAY" "$(date '+%A, %d %B %Y  •  %H:%M')" "$C_RESET"
    printf '  %s %-7s%s %s\n' "$C_GREEN" "OS"     "$C_RESET" "${os:-$(uname -s)}"
    printf '  %s %-7s%s %s\n' "$C_GREEN" "Kernel" "$C_RESET" "$(uname -r)"
    printf '  %s %-7s%s %s\n' "$C_GREEN" "Shell"  "$C_RESET" "bash ${BASH_VERSION%%(*}"
    [[ -n $up  ]] && printf '  %s %-7s%s %s\n' "$C_GREEN" "Uptime" "$C_RESET" "$up"
    [[ -n $mem ]] && printf '  %s %-7s%s %s\n' "$C_GREEN" "Memory" "$C_RESET" "$mem"
    printf '\n'
}

if [[ $SHOW_WELCOME == 1 && -z $__WELCOMED ]]; then
    if command -v fastfetch >/dev/null; then fastfetch
    else __welcome
    fi
    export __WELCOMED=1     # don't repeat on `reload` or in nested shells
fi

# Personal additions go in ~/.bashrc.local (kept separate so updates are easy)
if [[ -r ~/.bashrc.local ]]; then . ~/.bashrc.local; fi
true   # start with a clean exit status
 
