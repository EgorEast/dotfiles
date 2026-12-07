#!/bin/sh
# ssh-bootstrap.sh - remote-side bootstrap for the kitty ssh kitten.
# Referenced from ssh.conf:
#   copy --dest .kitty-ssh/bootstrap.sh <local path>
#   login_shell $HOME/.kitty-ssh/bootstrap.sh
#
# Installs any missing fish/btop/gdu/nvim (best effort), then execs fish as the
# login shell with kitty's shell integration. Deliberately no `set -e`: a
# failed package install must never abort the remote session.

warn() { printf '[kitty-ssh-bootstrap] %s\n' "$*" >&2; }

export PATH="$HOME/.local/bin:$PATH"

# --- what is missing ------------------------------------------------------
missing=""
for tool in fish btop gdu nvim; do
    command -v "$tool" >/dev/null 2>&1 || missing="$missing $tool"
done

# --- install missing tools ------------------------------------------------
if [ -n "$missing" ]; then
    warn "missing:$missing"

    can_install=1
    if [ "$(id -u)" -eq 0 ]; then
        SUDO=""
    elif command -v sudo >/dev/null 2>&1; then
        SUDO="sudo"
    else
        warn "no sudo available; skipping package installation"
        can_install=0
    fi

    if [ "$can_install" = 1 ]; then
        pkgs=""
        for tool in $missing; do
            case "$tool" in
                nvim) pkgs="$pkgs neovim" ;;
                *)    pkgs="$pkgs $tool" ;;
            esac
        done

        if command -v apt-get >/dev/null 2>&1; then
            $SUDO apt-get update || warn "apt-get update failed; trying install anyway"
            $SUDO apt-get install -y $pkgs || warn "apt-get install failed; continuing"
        elif command -v dnf >/dev/null 2>&1; then
            $SUDO dnf -y install $pkgs || warn "dnf install failed; continuing"
        elif command -v zypper >/dev/null 2>&1; then
            $SUDO zypper --non-interactive install $pkgs || warn "zypper install failed; continuing"
        elif command -v pacman >/dev/null 2>&1; then
            $SUDO pacman -Sy --noconfirm --needed $pkgs || warn "pacman install failed; continuing"
        elif command -v apk >/dev/null 2>&1; then
            $SUDO apk add $pkgs || warn "apk install failed; continuing"
        else
            warn "no supported package manager found; skipping installation"
        fi
    fi
fi

# --- gdu fallback: not packaged everywhere (e.g. Ubuntu 22.04) ------------
if ! command -v gdu >/dev/null 2>&1; then
    case "$(uname -m)" in
        x86_64)        gdu_arch=amd64 ;;
        aarch64|arm64) gdu_arch=arm64 ;;
        *)             gdu_arch="" ;;
    esac

    if [ -z "$gdu_arch" ]; then
        warn "gdu: unsupported architecture $(uname -m); skipping"
    elif ! command -v curl >/dev/null 2>&1 && ! command -v wget >/dev/null 2>&1; then
        warn "gdu: neither curl nor wget available; skipping"
    else
        gdu_tmp=$(mktemp -d 2>/dev/null)
        if [ -z "$gdu_tmp" ]; then
            warn "gdu: could not create a temp dir; skipping"
        else
            gdu_url="https://github.com/dundee/gdu/releases/latest/download/gdu_linux_${gdu_arch}.tgz"
            downloaded=0
            if command -v curl >/dev/null 2>&1; then
                curl -fsSL "$gdu_url" -o "$gdu_tmp/gdu.tgz" && downloaded=1
            elif command -v wget >/dev/null 2>&1; then
                wget -q "$gdu_url" -O "$gdu_tmp/gdu.tgz" && downloaded=1
            fi

            if [ "$downloaded" = 1 ] && tar -xzf "$gdu_tmp/gdu.tgz" -C "$gdu_tmp" 2>/dev/null; then
                gdu_src="$gdu_tmp/gdu_linux_${gdu_arch}"
                if [ -f "$gdu_src" ]; then
                    mkdir -p "$HOME/.local/bin"
                    if mv "$gdu_src" "$HOME/.local/bin/gdu"; then
                        chmod +x "$HOME/.local/bin/gdu" || warn "gdu: failed to mark binary executable"
                    else
                        warn "gdu: failed to move binary into place"
                    fi
                else
                    warn "gdu: expected binary not found in archive"
                fi
            else
                warn "gdu: download or extraction failed"
            fi
            rm -rf "$gdu_tmp"
        fi
    fi
fi

command -v nvim >/dev/null 2>&1 || warn "nvim is still missing; install it manually"

# --- exec fish with kitty's shell integration ----------------------------
fish_path=$(command -v fish 2>/dev/null)
if [ -z "$fish_path" ]; then
    for candidate in /usr/local/bin/fish /usr/bin/fish /opt/homebrew/bin/fish; do
        if [ -x "$candidate" ]; then
            fish_path="$candidate"
            break
        fi
    done
fi

if [ -n "$fish_path" ]; then
    integration_dir=""
    if [ -n "$SSH_KITTEN_KITTY_DIR" ]; then
        kitty_data_dir=$(dirname "$SSH_KITTEN_KITTY_DIR")
        if [ -d "$kitty_data_dir/shell-integration" ]; then
            integration_dir="$kitty_data_dir/shell-integration"
        fi
    fi
    if [ -n "$integration_dir" ]; then
        export XDG_DATA_DIRS="$integration_dir:${XDG_DATA_DIRS:-}"
        export KITTY_FISH_XDG_DATA_DIR="$integration_dir"
    fi
    exec "$fish_path" -l
fi

warn "fish is not available; falling back to the account shell"
if [ -n "$SHELL" ] && [ -x "$SHELL" ]; then
    exec "$SHELL" -l
fi
exec /bin/sh -l
