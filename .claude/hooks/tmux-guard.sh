#!/bin/sh
# tmux-guard checks direct tmux commands in Claude's Bash PreToolUse hook.
#
#   1. new-session / new-window / split-window need -d, or they steal focus
#      from whatever the user is looking at.
#   2. capture-pane needs -p, or the dump lands on the paste-buffer stack and
#      the user's next paste inserts a screen scrape.
#   3. send-keys goes only to a pane this session created — tmux-record-pane
#      (PostToolUse) records every pane id a `-P -F '#{pane_id}'` printed.
#   4. Read commands must not include shell jobs in tmux formats.
#
# These checks cover direct invocations. Denied calls include a reason so
# the caller can correct the command.
set -u

mode=${1:-check}
in=$(cat)
# The examples in tmux-panes wrap a single command with backslash-newline.
cmd=$(printf '%s' "$in" | jq -r '.tool_input.command // empty | split("\\\n") | join("")')
[ -n "$cmd" ] || exit 0
case $cmd in *tmux*) ;; *) exit 0 ;; esac
if [ "$mode" = --record ]; then
    case $cmd in *pane_id*) ;; *) exit 0 ;; esac
fi
sid=$(printf '%s' "$in" | jq -r '.session_id // empty')
case $sid in *[!0-9a-fA-F-]*) sid='' ;; esac   # a path component; UUID shape only
panes="${XDG_CACHE_HOME:-$HOME/.cache}/agent-panes/${sid:-none}"

deny() {
    jq -n --arg r "$1" '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:$r}}'
    exit 0
}

# Pane IDs are local to one server. Keep quoted paths together so a space
# in -S or -f cannot hide the verb. Never evaluate the command or path.
tmux_invocation() {
    printf '%s\n' "$1" | awk '
        {
            while (match($0, /("([^"\\]|\\.)*"|\047[^\047]*\047|\\.|[^"\\\047[:space:]])+/)) {
                arg[++n] = substr($0, RSTART, RLENGTH)
                # tmux also splits its own command list at a trailing
                # semicolon, even when quoted or escaped for the shell.
                if (n > 1 && arg[n-1] ~ /;["\047]?$/) { print "chain"; exit }
                $0 = substr($0, RSTART+RLENGTH)
            }
            server = "current:" ENVIRON["TMUX"]
            for (i=2; i<=n && arg[i] ~ /^-/; i++) {
                if (arg[i] == "-f" || arg[i] == "-T") { i++; continue }
                if (arg[i] !~ /^-[LS]/) continue
                flag = substr(arg[i], 1, 2)
                socket = substr(arg[i], 3)
                if (!length(socket)) socket = arg[++i]
                gsub(/^["\047]|["\047]$/, "", socket)
                if (socket !~ /^[a-zA-Z0-9_.+:\/ -]+$/) { server = ""; continue }
                server = flag ":" socket
            }
            verb = arg[i]
            if (verb ~ /^(list-.*|ls|show-.*|display-message|has-session)$/) {
                for (i++; i<=n; i++) {
                    if (index(arg[i], "#(")) { print "job"; exit }
                }
                next
            }
            # Options that take a value, attached or separate. Stop at the
            # child command so e.g. docker run -d cannot count as tmux -d.
            kind = "create"
            if (verb ~ /^(new-session|new|new-s)$/) takes = "ceFfnstxy"
            else if (verb ~ /^(new-window|neww|new-w)$/) takes = "ceFnt"
            else if (verb ~ /^(split-window|splitw|split)$/) takes = "BceFlmpsSRTt"
            else if (verb ~ /^(capture-pane|capturep|capture)$/) { kind = "capture"; takes = "bESt" }
            else if (verb ~ /^(send-keys|send)$/) { kind = "send"; takes = "cNt" }
            else next
            for (i++; i<=n && arg[i] ~ /^-[a-zA-Z]/; i++) {
                for (j=2; j<=length(arg[i]); j++) {
                    flag = substr(arg[i], j, 1)
                    flags = flags flag
                    if (!index(takes, flag)) continue
                    value = substr(arg[i], j+1)
                    if (!length(value)) value = arg[++i]
                    gsub(/^["\047]|["\047]$/, "", value)
                    if (flag == "t") target = (target == "" && value ~ /^%[0-9]+$/ ? value : "?")
                    if (flag == "F") format = value
                    break
                }
            }
            if (kind == "create" && !index(flags, "d")) print "attached"
            else if (kind == "create" && format == "#{pane_id}" && index(flags, "P")) print "record", "", server
            else if (kind == "capture" && !index(flags, "p")) print "buffer"
            else if (kind == "send") print "send", target, server
        }'
}

# One subcommand per line: rules must hold for each part of a pipeline. The
# split happens outside quotes only — a `;` inside '…' or "…" is part of an
# argument, not a separator — so `echo 'tmux new-window; …' > notes.txt` is
# one subcommand whose command word is echo, and is left alone. Only a
# subcommand whose command word IS tmux (bare, by path, or behind env/command)
# is checked. `sh -c '…'` wrappers are left to the permission classifier.
split_outside_quotes() {
    awk 'BEGIN { q = "" }
    {
        n = length($0); out = ""
        for (i = 1; i <= n; i++) {
            ch = substr($0, i, 1)
            if (q == "") {
                if (ch == "\047" || ch == "\"") { q = ch }
                else if (ch == "\\") { out = out ch substr($0, ++i, 1); continue }
                else if (ch == ";" || ch == "|" || ch == "&") { out = out "\n"; continue }
            } else if (ch == q) { q = "" }
            else if (q == "\"" && ch == "\\") { out = out ch substr($0, ++i, 1); continue }
            out = out ch
        }
        printf "%s\n", out
    }'
}
printf '%s\n' "$cmd" | split_outside_quotes | while IFS= read -r c; do
    # A combined command can print a pane ID unrelated to the create.
    if [ "$mode" = --record ] && [ "$c" != "$cmd" ]; then continue; fi
    c=$(printf '%s' "$c" | sed -E 's/^[[:space:]]*//; s/^(command[[:space:]]+|env[[:space:]]+|[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*//; s#^[^[:space:]]*/tmux([[:space:]]|$)#tmux\1#')
    case $c in tmux\ *|tmux) ;; *) continue ;; esac
    invocation=$(tmux_invocation "$c")
    verb=${invocation%% *}
    rest=${invocation#* }
    t=${rest%% *}
    server=${rest#* }
    if [ "$mode" = --record ]; then
        [ "$verb" = record ] && [ -n "$sid" ] && [ -n "$server" ] || exit 0
        pane=$(printf '%s' "$in" | jq -r '(.tool_response.stdout // .tool_response // "") | tostring')
        case $pane in %*) ;; *) exit 0 ;; esac
        case ${pane#%} in ""|*[!0-9]*) exit 0 ;; esac
        mkdir -p "${panes%/*}" && printf '%s %s\n' "$server" "$pane" >> "$panes"
        exit 0
    fi
    case $verb in
        job) deny "tmux: use plain fields in read commands. Shell jobs in formats are not allowed." ;;
        chain) deny "tmux: run one tmux command per invocation so each command and its pane can be checked" ;;
        attached) deny "tmux: creating a session/window/pane without -d steals the user's focus — add -d" ;;
        buffer) deny "tmux: capture-pane without -p clobbers the user's paste buffer — add -p" ;;
        send)
            [ -n "$t" ] || deny "tmux: send-keys with no -t targets the user's active pane — target a pane id you created"
            case $t in
                %*) if [ -z "$server" ] || ! grep -qxF -- "$server $t" "$panes" 2>/dev/null; then
                        deny "tmux: send-keys into $t — not a pane this session created on this server (use -P -F '#{pane_id}' when creating it)"
                    fi ;;
                *)  deny "tmux: send-keys needs a single literal %N pane id — indices shift with base-index; use the id you created" ;;
            esac ;;
    esac
done
exit 0
