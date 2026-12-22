#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
BACKUP_DIR="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
BACKED_UP=false

ACTION=""
INCLUDE_SYSTEM=true
USER_LINKS=()
SYSTEM_LINKS=(
    "$DOTFILES_DIR/scripts/lid-close/lid.conf|/etc/systemd/logind.conf.d/lid.conf"
)
EXAMPLE_SEEDS=(
    "config/eww/bar/color.scss"
    "config/hypr/scheme/current.lua"
    "config/rofi/themes/colors.rasi"
    "config/swaync/color.css"
)

usage() {
    cat <<EOF
Uso: $(basename "$0") <--install|--uninstall|--status> [--no-system]

Opciones:
  --install     Crea los symlinks (respalda conflictos en ~/.dotfiles-backup/)
  --uninstall   Elimina solo los symlinks que apuntan a este repositorio
  --status      Muestra el estado actual de cada enlace sin modificar nada
  --no-system   Omite enlaces de sistema (/etc/systemd/logind.conf.d/lid.conf)
  -h, --help    Muestra esta ayuda
EOF
}

set_action() {
    if [[ -n "$ACTION" ]]; then
        echo "Error: especifica solo una acción (--install, --uninstall o --status)." >&2
        exit 1
    fi
    ACTION="$1"
}

collect_user_links() {
    local entry name src
    for entry in "$DOTFILES_DIR"/config/*; do
        [[ -e "$entry" ]] || continue
        name="$(basename "$entry")"
        src="$entry"
        # config/fastfetch agrupa logos y preview junto al subdirectorio de config real.
        if [[ "$name" == "fastfetch" && -d "$entry/fastfetch" ]]; then
            src="$entry/fastfetch"
        fi
        USER_LINKS+=("$src|$XDG_CONFIG_HOME/$name")
    done

    USER_LINKS+=(
        "$DOTFILES_DIR/config/rofi/scripts/rofi-wifi-menu.sh|$HOME/.local/bin/rofi-wifi-menu.sh"
        "$DOTFILES_DIR/scripts/obsidian-sync/obsidian|$HOME/bin/obsidian"
        "$DOTFILES_DIR/scripts/obsidian-sync/.obsidian-watch-sync.sh|$HOME/.obsidian-watch-sync.sh"
    )
}

seed_examples() {
    local rel target
    for rel in "${EXAMPLE_SEEDS[@]}"; do
        target="$DOTFILES_DIR/$rel"
        if [[ ! -e "$target" && -f "${target}.example" ]]; then
            cp "${target}.example" "$target"
            printf '[seed] %s\n' "$target"
        fi
    done
}

points_to_source() {
    local dst="$1" src="$2"
    [[ -L "$dst" && "$(readlink -m "$dst")" == "$(readlink -m "$src")" ]]
}

link_item() {
    local src="$1" dst="$2" use_sudo="$3"
    local -a cmd=()
    [[ "$use_sudo" == true ]] && cmd=(sudo)

    if [[ ! -e "$src" ]]; then
        printf '[miss] %s (origen no existe)\n' "$src" >&2
        return 1
    fi

    if points_to_source "$dst" "$src"; then
        printf '[ok]   %s -> %s\n' "$dst" "$src"
        return 0
    fi

    if [[ -e "$dst" || -L "$dst" ]]; then
        local rel backup_dst
        if [[ "$dst" == "$HOME/"* ]]; then
            rel="${dst#"$HOME/"}"
        else
            rel="${dst#/}"
        fi
        backup_dst="$BACKUP_DIR/$rel"
        mkdir -p "$(dirname "$backup_dst")"
        "${cmd[@]}" mv "$dst" "$backup_dst"
        BACKED_UP=true
        printf '[bak]  %s -> %s\n' "$dst" "$backup_dst"
    fi

    "${cmd[@]}" mkdir -p "$(dirname "$dst")"
    "${cmd[@]}" ln -s "$src" "$dst"
    printf '[link] %s -> %s\n' "$dst" "$src"
}

unlink_item() {
    local src="$1" dst="$2" use_sudo="$3"
    local -a cmd=()
    [[ "$use_sudo" == true ]] && cmd=(sudo)

    if [[ ! -e "$dst" && ! -L "$dst" ]]; then
        printf '[--]   %s (no existe)\n' "$dst"
        return 0
    fi

    if points_to_source "$dst" "$src"; then
        "${cmd[@]}" rm "$dst"
        printf '[del]  %s\n' "$dst"
        return 0
    fi

    printf '[skip] %s (no apunta a este repo)\n' "$dst"
}

status_item() {
    local src="$1" dst="$2"
    if points_to_source "$dst" "$src"; then
        printf '[ok]   %s -> %s\n' "$dst" "$src"
    elif [[ -L "$dst" ]]; then
        printf '[ext]  %s -> %s\n' "$dst" "$(readlink "$dst")"
    elif [[ -e "$dst" ]]; then
        printf '[real] %s\n' "$dst"
    else
        printf '[--]   %s\n' "$dst"
    fi
}

run_list() {
    local use_sudo="$1"
    shift
    local pair src dst
    for pair in "$@"; do
        src="${pair%%|*}"
        dst="${pair#*|}"
        case "$ACTION" in
            install)   link_item "$src" "$dst" "$use_sudo" ;;
            uninstall) unlink_item "$src" "$dst" "$use_sudo" ;;
            status)    status_item "$src" "$dst" ;;
        esac
    done
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --install)   set_action install ;;
        --uninstall) set_action uninstall ;;
        --status)    set_action status ;;
        --no-system) INCLUDE_SYSTEM=false ;;
        -h|--help)   usage; exit 0 ;;
        *)
            echo "Opción desconocida: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
    shift
done

if [[ -z "$ACTION" ]]; then
    usage >&2
    exit 1
fi

collect_user_links

if [[ "$ACTION" == "install" ]]; then
    seed_examples
fi

run_list false "${USER_LINKS[@]}"

if [[ "$INCLUDE_SYSTEM" == true ]]; then
    run_list true "${SYSTEM_LINKS[@]}"
fi

if [[ "$BACKED_UP" == true ]]; then
    printf '\nRespaldo guardado en: %s\n' "$BACKUP_DIR"
fi
