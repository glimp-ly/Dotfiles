# Dotfiles Linux - Glimp

Se encuentran los archivos de configuracion, mis dotfiles.

- eww
- fastfetch
- swaync
- matugen
- fish
- starship
- rofi y variaciones como el rofi-wifi o rofi-wp
- hyprland
- nvim
- wireplumber
- scripts propios (`obsidian-sync` y `lid-close`)

### Install 

Para instalarlo:

```
git clone https://github.com/glimp-ly/Dotfiles.git
cd Dotfiles
chmod +x setup.sh
./setup.sh --install
```

El script de instalación funciona creando enlaces simbólicos hacia `~/.config/` (además de los scripts en `~/bin/`, `~/.local/bin/`, `~/` y `/etc/systemd/logind.conf.d/`). Por ello una vez instalado tienes centralizados tus dots en `Dotfiles/`, donde si modificas los archivos dentro de este directorio se actualiza automáticamente en el sistema debido a que en la práctica son lo mismo.

### Opciones

Para desinstalar los Dotfiles (solo elimina enlaces que apunten a este repositorio):

```
./setup.sh --uninstall
```

Para revisar el estado actual de los Dots sin modificar nada:

```
./setup.sh --status
```

Para omitir el enlace de sistema (`/etc/systemd/logind.conf.d/lid.conf`) y evitar que pida `sudo`:

```
./setup.sh --install --no-system
./setup.sh --uninstall --no-system
```

### Instalar o gestionar un dot específico

Si solo quieres aplicar una o varias configuraciones puntuales puedes usar su flag directamente (también funciona junto a `--uninstall` o `--status`):

```
./setup.sh --starship
./setup.sh --starship --fish --nvim
./setup.sh --uninstall --starship
./setup.sh --status --starship --rofi
```

Flags disponibles: `--eww`, `--fastfetch`, `--fish`, `--hypr`, `--matugen`, `--nvim`, `--rofi`, `--starship`, `--swaync`, `--wireplumber`, `--obsidian`, `--lid`.

### Reemplazo y backups

Cuando ya existe una configuración previa en el dispositivo, el script pregunta si deseas reemplazarla `(y/N)` (puedes pasar `-y` o `--yes` para confirmar sin preguntar).

Por defecto, reemplazar **no elimina** tu configuración anterior: la traslada a `~/.dotfiles-backup/<fecha>/` para que no pierdas nada.

Si prefieres que no se traslade a backup y se elimine totalmente lo anterior al reemplazar, agrega `rm`:

```
./setup.sh rm --starship
./setup.sh rm --install
```

Si ya acumulaste respaldos en `~/.dotfiles-backup/` y quieres eliminar todo lo guardado para recuperar espacio:

```
./setup.sh --remove-backup
```
