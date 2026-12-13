# sshm (SSH Menu)

An interactive, fast SSH connection manager for Bash and Zsh powered by `fzf`. It parses your `~/.ssh/config`, checks host availability in parallel, and **live-updates the online status every 5 seconds** while you search.

---
## Example Output
![ssh Menu Screenshot](docs/sshm.png)
---

## Features
- **Live Status Updates:** Automatically refreshes host availability every 5 seconds in the background without interrupting your search.
- **Fast & Parallel:** Resolves real hostnames and custom ports via `ssh -G` and checks them concurrently.
- **Config Preview:** Displays the matching block from `~/.ssh/config` in a preview window.
- **Quick Filtering:** Pass an optional argument (e.g., `sm prod`) to pre-filter hosts.
- **Cross-Shell:** Works seamlessly in both **Zsh** and **Bash** without leaving background job noise.

## Requirements
- `fzf` (>= 0.36.0 for `--listen` API support)
- `ripgrep` (`rg`)
- `netcat` (`nc`)
- `curl`, `awk`, `ssh`

## Installation

1. Clone the repository:
   ```bash
   git clone https://github.com ~/.sshm
   ```

2. Source it in your `~/.zshrc` or `~/.bashrc`:
   ```bash
   echo 'source ~/.sshm/sshm.sh' >> ~/.zshrc
   ```

3. Reload your shell:
   ```bash
   source ~/.zshrc
   ```

## Usage
```bash
sshm          # Show all hosts from ~/.ssh/config
sm            # Short alias
sm web        # Filter hosts matching "web"
```
