#!/usr/bin/env bash

sshm() {
    # 0. Check required tools (only fzf, curl, and standard POSIX/GNU tools)
    local missing_tools=()
    for cmd in fzf curl ssh awk grep timeout; do
        if ! command -v "$cmd" >/dev/null 2>&1; then
            missing_tools+=("$cmd")
        fi
    done

    if [ ${#missing_tools[@]} -gt 0 ]; then
        echo "Error: Missing required tools: ${missing_tools[*]}" >&2
        echo "Please install them first (e.g., fzf, curl)." >&2
        return 1
    fi

    if [ ! -f "$HOME/.ssh/config" ]; then
        echo "Error: $HOME/.ssh/config not found." >&2
        return 1
    fi

    # Disable job control locally (Zsh & Bash compatible)
    local monitor_was_on=0
    if [ -n "$ZSH_VERSION" ]; then
        setopt localoptions nomonitor
    elif [ -n "$BASH_VERSION" ]; then
        [[ $- == *m* ]] && monitor_was_on=1 && set +m
    fi

    local tmp_dir=""
    local bg_pid=""

    # Cleanup function (runs on exit, error, or Ctrl+C)
    _sshm_cleanup() {
        [ -n "$bg_pid" ] && kill "$bg_pid" 2>/dev/null
        [ -n "$tmp_dir" ] && rm -rf "$tmp_dir"
        if [ -n "$BASH_VERSION" ] && [ "$monitor_was_on" -eq 1 ]; then
            set -m
        fi
    }
    trap _sshm_cleanup EXIT INT TERM

    # 1. Fetch all or filtered hosts from ~/.ssh/config using standard awk & grep
    local filter="${1:-}"
    local hosts

    hosts=$(awk '
        BEGIN { IGNORECASE = 1 }
        /^[[:space:]]*Host[[:space:]]+/ {
            for (i = 2; i <= NF; i++) {
                if ($i !~ /[*?]/) print $i
            }
        }
    ' "$HOME/.ssh/config" | sort -u)

    if [ -n "$filter" ]; then
        hosts=$(printf "%s\n" "$hosts" | grep -i -- "$filter")
    fi

    if [ -z "$hosts" ]; then
        echo "No hosts found matching '$filter'."
        return 1
    fi

    # 2. Create helper script for parallel port checks via Bash /dev/tcp
    tmp_dir=$(mktemp -d)
    local check_script="$tmp_dir/check.sh"
    local hosts_file="$tmp_dir/hosts.txt"

    printf "%s\n" "$hosts" > "$hosts_file"

    cat << 'EOF' > "$check_script"
#!/usr/bin/env bash
hosts_file="$1"
out_file=$(mktemp)

while read -r host; do
    [ -z "$host" ] && continue
    (
        read -r real_target real_port < <(ssh -G "$host" 2>/dev/null | awk '/^hostname / {h=$2} /^port / {p=$2} END {print h, p}')
        : "${real_target:=$host}"
        : "${real_port:=22}"

        if timeout 1 bash -c "</dev/tcp/$real_target/$real_port" >/dev/null 2>&1; then
            printf "\033[32m%-10s\033[0m %s\n" "Online" "$host"
        else
            printf "\033[31m%-10s\033[0m %s\n" "Offline" "$host"
        fi
    ) >> "$out_file" &
done < "$hosts_file"
wait

sort -k1,1r -k2,2 "$out_file"
rm -f "$out_file"
EOF
    chmod +x "$check_script"

    # 3. Find a free local port for the fzf API
    local fzf_port=$(( 30000 + RANDOM % 10000 ))

    # 4. Start background loop to reload fzf every 5 seconds
    {
        while true; do
            sleep 5
            if ! curl -s -XPOST "http://localhost:$fzf_port" -d "reload($check_script $hosts_file)" >/dev/null 2>&1; then
                break
            fi
        done
    } >/dev/null 2>&1 &
    bg_pid=$!
    disown "$bg_pid" 2>/dev/null

    # 5. Start fzf with live preview
    local selected
    selected=$("$check_script" "$hosts_file" | fzf --listen "$fzf_port" --height 50% --layout=reverse --border --ansi --prompt="SSH Host > " --preview '
        clean_host=$(echo {} | awk "{print \$2}")
        awk -v host="$clean_host" '\''
            $1 == "Host" { p = 0; for(i=2; i<=NF; i++) if($i == host) p = 1; }
            p { print }
            $1 == "Match" { p = 0; }
        '\'' ~/.ssh/config
    ')

    # Clean up before connecting
    _sshm_cleanup
    trap - EXIT INT TERM

    # 6. Connect to selected host
    if [ -n "$selected" ]; then
        local target_host
        target_host=$(echo "$selected" | awk '{print $2}')
        echo "Connecting to $target_host..."
        ssh "$target_host"
    fi
}

alias sm=sshm
