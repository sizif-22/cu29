# The copper prompt. No framework: a few functions, so it takes almost no memory.
#
#   …/projects/my-app   main ↑2 ↓1  +3 ~2 ?1                    took 12s   18:20
#   ❯
#
# Git can need many seconds on a slow disk. So the prompt never waits: the details appear when they are there,
# until then the last known ones stay.  A command that was run keeps only a short prompt, so the history is easy to read.
zmodload zsh/datetime zsh/system
[[ $COLORTERM == (truecolor|24bit) || $TERM == foot* ]] || zmodload zsh/nearcolor 2>/dev/null

typeset -gA cu=(ink '#ebe2da' dim '#8f8076' faint '#5b4d43' copper '#dc7c3f' warm '#e9a878' ice '#8fc6ea' green '#a9b08a' red '#e0745c')
typeset -gA cu_git          # git folder -> details as last seen
typeset -g cu_dir cu_fd cu_pid cu_start cu_took cu_code=0 cu_branch cu_state cu_line

# ------------------------------------------------------------- git, in the background
cu_stop() {
    [[ -n $cu_fd ]] && { zle -F $cu_fd 2>/dev/null; exec {cu_fd}<&-; }
    [[ -n $cu_pid ]] && kill $cu_pid 2>/dev/null
    cu_fd= cu_pid=
}
cu_ask() {
    cu_stop
    [[ -n $cu_dir ]] || return
    # Without locks, so it never gets in the way of a git command of yours.
    exec {cu_fd}< <(GIT_OPTIONAL_LOCKS=0 exec nice -n 10 git status --porcelain=v2 --branch --show-stash 2>/dev/null)
    cu_pid=$sysparams[procsubstpid]
    zle -F $cu_fd cu_answer
}
cu_answer() {
    local all= part; while sysread -i $1 part; do all+=$part; done
    zle -F $1; exec {cu_fd}<&-; cu_fd= cu_pid=
    [[ -n $all ]] || return
    local l up=0 down=0 staged=0 changed=0 new=0 clash=0 stash=0 track=
    for l in ${(f)all}; do case $l in
        '# branch.ab '*) up=${${l#*+}% *} down=${l##*-} track=1;;
        '# branch.upstream '*) track=${track:-gone};;
        '# stash '*) stash=${l##* };;
        '1 '*|'2 '*) [[ $l[3] == . ]] || (( staged++ )); [[ $l[4] == . ]] || (( changed++ ));;
        'u '*) (( clash++ ));;
        '? '*) (( new++ ));;
    esac; done
    local o=
    (( up )) && o+=" %F{$cu[ice]}↑$up%f"; (( down )) && o+=" %F{$cu[ice]}↓$down%f"
    [[ $track == gone ]] && o+=" %F{$cu[dim]}gone from the server%f"
    [[ -z $track ]] && o+=" %F{$cu[dim]}only here%f"
    (( clash )) && o+="  %F{$cu[red]}!$clash%f"
    (( staged )) && o+="  %F{$cu[green]}+$staged%f"
    (( changed )) && o+="  %F{$cu[warm]}~$changed%f"
    (( new )) && o+="  %F{$cu[dim]}?$new%f"
    (( stash )) && o+="  %F{$cu[dim]}≡$stash%f"
    (( clash + staged + changed + new )) || o+=" %F{$cu[green]}✓%f"
    [[ $cu_git[$cu_dir] == $o ]] && return
    cu_git[$cu_dir]=$o
    cu_draw; zle && zle reset-prompt
}

# ------------------------------------------------------------- the account, off until you name some
# In ~/.zshrc.local:  cu29_accounts=(work 'you@company.example' personal 'you@home.example')
# The prompt then shows the name whose address git would use in this folder.
typeset -gA cu29_accounts
typeset -g cu_account
cu_who() {
    cu_account=
    (( $#cu29_accounts )) || return
    local mail=$(git config user.email 2>/dev/null) k
    [[ -n $mail ]] || return
    for k in ${(ok)cu29_accounts}; do [[ $cu29_accounts[$k] == $mail ]] && { cu_account=$k; return; }; done
}

# ------------------------------------------------------------- the line
cu_width() { local s=${(S%%)1//(\%([KF1]|)\{*\}|\%[Bbkf])}; REPLY=${(m)#s}; }
cu_time() {
    local s=${1%.*}; REPLY=
    (( s >= 3600 )) && REPLY+="$(( s / 3600 ))h "
    (( s >= 60 )) && REPLY+="$(( s / 60 % 60 ))m "
    REPLY+="$(( s % 60 ))s"
}
cu_draw() {
    local left right REPLY
    left="%B%F{$cu[warm]}%(4~|…/%2~|%~)%f%b"
    [[ -w . ]] || left+=" %F{$cu[dim]}read only%f"
    if [[ -n $cu_branch ]]; then
        left+="   %F{$cu[copper]}"$'\ue0a0'"%f %F{$cu[ink]}${cu_branch//\%/%%}%f"
        [[ -n $cu_state ]] && left+=" %F{$cu[red]}$cu_state%f"
        left+=$cu_git[$cu_dir]
    fi
    [[ -n $VIRTUAL_ENV ]] && left+="   %F{$cu[dim]}python ${VIRTUAL_ENV:t}%f"

    (( cu_code )) && right+="%F{$cu[red]}✗ $cu_code%f   "
    (( cu_took >= 3 )) && { cu_time $cu_took; right+="%F{$cu[dim]}took $REPLY%f   "; }
    right+="%(1j.%F{$cu[dim]}%j in background%f   .)"
    [[ -n $cu_account ]] && { [[ $cu_account == personal ]] && right+="%F{$cu[copper]}" || right+="%F{$cu[ice]}"; right+="● ${cu_account//\%/%%}%f"; }
    [[ -n $SSH_CONNECTION ]] && right+="   %F{$cu[red]}%n@%m%f"
    (( COLUMNS >= 70 )) && right+="   %F{$cu[faint]}%D{%H:%M}%f"

    local a b; cu_width $left; a=$REPLY; cu_width $right; b=$REPLY
    if (( a + b + 3 <= COLUMNS )); then cu_line="$left${(l:COLUMNS-a-b-1:: :)}$right"
    else cu_line=$left$'\n'$right; fi
    local arrow=$cu[copper]; (( cu_code )) && arrow=$cu[red]
    PROMPT=$'\n'$cu_line$'\n'"%F{$arrow}❯%f "
}

cu_preexec() { cu_start=$EPOCHREALTIME; cu_stop; }
cu_precmd() {
    cu_code=$?
    cu_took=0; [[ -n $cu_start ]] && cu_took=$(( EPOCHREALTIME - cu_start )); cu_start=
    print -Pn '\e]0;%~\a'
    cu_branch= cu_state=
    cu_dir=$(git rev-parse --absolute-git-dir 2>/dev/null)
    if [[ -n $cu_dir ]]; then
        cu_branch=$(git symbolic-ref --short -q HEAD || git describe --tags --exact-match 2>/dev/null || git rev-parse --short HEAD 2>/dev/null)
        if [[ -d $cu_dir/rebase-merge || -d $cu_dir/rebase-apply ]]; then cu_state=rebasing
        elif [[ -f $cu_dir/MERGE_HEAD ]]; then cu_state=merging
        elif [[ -f $cu_dir/CHERRY_PICK_HEAD ]]; then cu_state=cherry-picking
        elif [[ -f $cu_dir/BISECT_LOG ]]; then cu_state=bisecting; fi
    fi
    cu_who; cu_draw; cu_ask
}
# A command that was run keeps a short prompt.
cu_short() {
    PROMPT="%F{$cu[dim]}%1~%f %F{$cu[faint]}❯%f "
    zle reset-prompt
}
# A window that changes its width gets a line that fits.
TRAPWINCH() { [[ -n $cu_line ]] && { cu_draw; zle && zle reset-prompt; }; }

unsetopt PROMPT_SUBST; setopt PROMPT_PERCENT   # a branch name is only text, never run
autoload -Uz add-zsh-hook
add-zsh-hook preexec cu_preexec
add-zsh-hook precmd cu_precmd
zle -N zle-line-finish cu_short
ZLE_RPROMPT_INDENT=0
