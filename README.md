# Dotfiles Linux - Glimp

Se encuentran los archivos de configuracion, mis dotfiles.

- eww
- swaync
- matugen
- fish
- starship
- rofi y variaciones como el rofi-wifi o rofi-wp
- hyprland
- nvim

### Install 

Para instalarlo:

```
git clone https://github.com/glimp-ly/Dotfiles.git
cd Dotfiles
chmod +x setup.sh
./setup.sh --install
```

El script de instalación funciona creando enlaces símbolicos al directorio `./config/`, por ello una vez instalado entonces tienes centralizado tus dots en `Dotfiles/` donde si modificas los respectivos archivos dentro de este directorio entonces se actualiza en `./config/` debido a que en la práctica son lo mismo.

### Opciones 

Para desinstalar los Dotfiles:

```
./setup.sh --uninstall
```

Para revisar el estado actual de los Dots:

```
./setup.sh --status
```
