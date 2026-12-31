# Ardor Delta

Нативный конфигуратор мыши ARDOR GAMING Delta (CompX 8K, PAW3950) для
Caelestia: окно QML/Quickshell на палитре и токенах Caelestia, демон C++/Qt с
доступом к hidraw, CLI через Unix-сокет.

Текущая версия: 0.8.11.

## Сборка и установка

```
cmake -S . -B build -DCMAKE_INSTALL_PREFIX="$HOME/.local"
cmake --build build -j4
cmake --install build
```

Требуется системный QML-модуль `Caelestia.Palette` (пакет `caelestia-palette>=1.0.1`, который тянет `caelestia-shell>=2.7.0`) и Qt 6
(`Core`, `Network`). Установка без root в `~/.local`:
`caelestia-ardor-delta` и `caelestia-ardor-deltactl` в `bin`,
`caelestia-ardor-deltad` в `bin`, QML в `share/caelestia-ardor-delta`.

## Запуск

- Окно: `caelestia-ardor-delta` (запускает демон, если его нет, и открывает окно).
- CLI: `caelestia-ardor-deltactl status | battery | dpi <50..30000> | rate <hz> | backup [file] | restore [file]`.
- Демон можно запустить отдельно: `caelestia-ardor-deltad`.

## Лицензия

GPL-3.0-or-later. См. `LICENSE`.
