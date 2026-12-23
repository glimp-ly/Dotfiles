#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
BACKUP_ROOT="$HOME/.dotfiles-backup"
BACKUP_DIR="$BACKUP_ROOT/$(date +%Y%m%d-%H%M%S)"
BACKED_UP=false

ACTION=""
REPLACE_MODE="backup"
INCLUDE_SYSTEM=true
ASSUME_YES=false
SELECTED_MODULES=()
AVAILABLE_MODULES=()
ENTRIES=()
EXAMPLE_SEEDS=(
    "eww|config/eww/bar/color.scss"
    "hypr|config/hypr/scheme/current.lua"
    "rofi|config/rofi/themes/colors.rasi"
    "swaync|config/swaync/color.css"
)

add_module() {
    local mod="$1" m
    for m in "${AVAILABLE_MODULES[@]}"; do
        [[ "$m" == "$mod" ]] && return 0
    done
    AVAILABLE_MODULES+=("$mod")
}

has_module() {
    local mod="$1" m
    for m in "${AVAILABLE_MODULES[@]}"; do
        [[ "$m" == "$mod" ]] && return 0
    done
    return 1
}

collect_entries() {
    local entry name mod src
    for entry in "$DOTFILES_DIR"/config/*; do
        [[ -e "$entry" ]] || continue
        name="$(basename "$entry")"
        mod="${name%.*}"
        src="$entry"
        # config/fastfetch agrupa logos y preview junto al subdirectorio de config real.
        if [[ "$name" == "fastfetch" && -d "$entry/fastfetch" ]]; then
            src="$entry/fastfetch"
        fi
        ENTRIES+=("$mod|$src|$XDG_CONFIG_HOME/$name|false")
        add_module "$mod"
    done

    ENTRIES+=(
        "rofi|$DOTFILES_DIR/config/rofi/scripts/rofi-wifi-menu.sh|$HOME/.local/bin/rofi-wifi-menu.sh|false"
        "obsidian|$DOTFILES_DIR/scripts/obsidian-sync/obsidian|$HOME/bin/obsidian|false"
        "obsidian|$DOTFILES_DIR/scripts/obsidian-sync/.obsidian-watch-sync.sh|$HOME/.obsidian-watch-sync.sh|false"
        "lid|$DOTFILES_DIR/scripts/lid-close/lid.conf|/etc/systemd/logind.conf.d/lid.conf|true"
    )
    add_module "obsidian"
    add_module "lid"
}

usage() {
    local flags="" m
    for m in "${AVAILABLE_MODULES[@]}"; do
        flags+=" --$m"
    done

    cat <<EOF
Uso: $(basename "$0") [--install|--uninstall|--status|--remove-backup] [rm] [--<dot> ...] [--no-system] [-y|--yes]

Acciones:
  --install        Crea los symlinks (acción por defecto si solo indicas --<dot>)
  --uninstall      Elimina solo los symlinks que apuntan a este repositorio
  --status         Muestra el estado actual de cada enlace sin modificar nada
  --remove-backup  Elimina todo el contenido de ~/.dotfiles-backup/

Opciones:
  rm               Al reemplazar, elimina la config anterior en lugar de respaldarla
  --no-system      Omite enlaces de sistema (/etc/systemd/logind.conf.d/lid.conf)
  -y, --yes        Confirma sin preguntar
  -h, --help       Muestra esta ayuda

Dots disponibles:
 ${flags}
EOF
}

set_action() {
    if [[ -n "$ACTION" ]]; then
        echo "Error: especifica solo una acción (--install, --uninstall, --status o --remove-backup)." >&2
        exit 1
    fi
    ACTION="$1"
}

is_selected() {
    local mod="$1" use_sudo="$2" m
    if [[ "$use_sudo" == true && "$INCLUDE_SYSTEM" == false ]]; then
        return 1
    fi
    if [[ ${#SELECTED_MODULES[@]} -eq 0 ]]; then
        return 0
    fi
    for m in "${SELECTED_MODULES[@]}"; do
        [[ "$m" == "$mod" ]] && return 0
    done
    return 1
}

seed_examples() {
    local pair mod rel target
    for pair in "${EXAMPLE_SEEDS[@]}"; do
        mod="${pair%%|*}"
        rel="${pair#*|}"
        is_selected "$mod" false || continue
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

confirm_replace() {
    local mod="$1" dst="$2" reply
    if [[ "$ASSUME_YES" == true ]]; then
        return 0
    fi
    if [[ "$REPLACE_MODE" == "delete" ]]; then
        printf 'Ya existe una config de %s en %s. ¿Deseas eliminarla sin respaldo y reemplazarla? (y/N): ' "$mod" "$dst"
    else
        printf 'Ya existe una config de %s en %s. ¿Deseas reemplazarla? (y/N): ' "$mod" "$dst"
    fi
    read -r reply || return 1
    [[ "$reply" =~ ^[yYsS]$ ]]
}

remove_backup() {
    if [[ ! -d "$BACKUP_ROOT" ]]; then
        printf '[--]   %s (no existe)\n' "$BACKUP_ROOT"
        return 0
    fi
    if [[ "$ASSUME_YES" != true ]]; then
        local size reply
        size="$(du -sh "$BACKUP_ROOT" | awk '{print $1}')"
        printf '¿Eliminar todos los respaldos en %s (%s)? (y/N): ' "$BACKUP_ROOT" "$size"
        read -r reply || return 0
        if [[ ! "$reply" =~ ^[yYsS]$ ]]; then
            printf '[skip] %s (conservado)\n' "$BACKUP_ROOT"
            return 0
        fi
    fi
    rm -rf "$BACKUP_ROOT"
    printf '[del]  %s\n' "$BACKUP_ROOT"
}

link_item() {
    local mod="$1" src="$2" dst="$3" use_sudo="$4"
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
        if ! confirm_replace "$mod" "$dst"; then
            printf '[skip] %s (conservado)\n' "$dst"
            return 0
        fi
        if [[ "$REPLACE_MODE" == "delete" ]]; then
            "${cmd[@]}" rm -rf "$dst"
            printf '[rm]   %s\n' "$dst"
        else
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

collect_entries

while [[ $# -gt 0 ]]; do
    case "$1" in
        --install)       set_action install ;;
        --uninstall)     set_action uninstall ;;
        --status)        set_action status ;;
        --remove-backup) set_action remove-backup ;;
        rm)              REPLACE_MODE="delete" ;;
        --no-system)     INCLUDE_SYSTEM=false ;;
        -y|--yes)        ASSUME_YES=true ;;
        -h|--help)       usage; exit 0 ;;
        --*)
            mod="${1#--}"
            if has_module "$mod"; then
                SELECTED_MODULES+=("$mod")
            else
                echo "Opción desconocida: $1" >&2
                usage >&2
                exit 1
            fi
            ;;
        *)
            echo "Opción desconocida: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
    shift
done

if [[ -z "$ACTION" ]]; then
    if [[ ${#SELECTED_MODULES[@]} -gt 0 ]]; then
        ACTION="install"
    else
        usage >&2
        exit 1
    fi
fi

if [[ "$REPLACE_MODE" == "delete" && "$ACTION" != "install" ]]; then
    echo "Error: 'rm' solo se usa junto a --install o --<dot>." >&2
    exit 1
fi

if [[ "$ACTION" == "remove-backup" ]]; then
    remove_backup
    exit 0
fi

if [[ "$ACTION" == "install" ]]; then
    seed_examples
fi

for entry in "${ENTRIES[@]}"; do
    IFS='|' read -r mod src dst use_sudo <<< "$entry"
    is_selected "$mod" "$use_sudo" || continue
    case "$ACTION" in
        install)   link_item "$mod" "$src" "$dst" "$use_sudo" ;;
        uninstall) unlink_item "$src" "$dst" "$use_sudo" ;;
        status)    status_item "$src" "$dst" ;;
    esac
done

if [[ "$BACKED_UP" == true ]]; then
    printf '\nRespaldo guardado en: %s\n' "$BACKUP_DIR"
fi
