// SPDX-License-Identifier: GPL-3.0-or-later
// RU→EN strings migrated from the original Ardor Delta i18n table.
.pragma library
var pairs = [
[
"Устройство Ardor Delta (3554:f517 / 3554:f515 / 3554:f5f6) не найдено. Проверьте подключение ресивера или кабеля.",
"Ardor Delta device (3554:f517 / 3554:f515 / 3554:f5f6) not found. Check the receiver or cable connection."
],
[
"Все параметры сенсора, DPI, частоты опроса и кнопок будут возвращены к эталонному заводскому дампу (",
"All sensor, DPI, polling rate and button parameters will be reverted to the reference factory dump ("
],
[
"Сохраняется в память мыши. Минимум одна кнопка всегда должна быть назначена на ЛКМ.",
"Saved to the mouse memory. At least one button must always stay assigned to LMB."
],
[
"Мышь в режиме сна — слегка сдвиньте её для чтения настроек (автоопрос каждые 2 с)",
"The mouse is asleep — move it slightly to read the settings (polled every 2 s)"
],
[
"Принудительная частота сканирования 20K FPS (заметно ускоряет разряд батареи)",
"Forced 20K FPS scan rate (noticeably drains the battery faster)"
],
[
"Записывает полный проверенный снимок 256 байт в ~/.local/state/compx-delta/",
"Writes a full verified 256-byte snapshot to ~/.local/state/compx-delta/"
],
[
"Удерживает максимальную частоту сканирования сенсора без провалов в простое",
"Keeps the maximum sensor scan rate without dips while idle"
],
[
"На частотах ≥ 2000 Гц и по кабелю автоматически активируется режим Ultra",
"At 2000 Hz and above, or over cable, Ultra mode activates automatically"
],
[
"Минимум одна кнопка должна оставаться назначенной на «Левый клик (ЛКМ)»",
"At least one button must stay assigned to Left click (LMB)"
],
[
"Время неподвижности до отключения радиоканала (пробуждение движением)",
"Idle time before the radio link turns off (wake on motion)"
],
[
"Выпрямление близких к осевым горизонтальных и вертикальных движений",
"Straightening of near-axis horizontal and vertical movements"
],
[
"Мышь уснула перед записью — сдвиньте её и нажмите «Применить» снова",
"The mouse fell asleep before writing — move it and press Apply again"
],
[
"Применяется сразу: окно и меню трея перестраиваются без перезапуска",
"Applies immediately: the window and tray menu rebuild without a restart"
],
[
"Хотя бы одна кнопка мыши обязана оставаться «Левым кликом (ЛКМ)»",
"At least one mouse button must stay assigned to Left click (LMB)"
],
[
"Оптические микрики Omron 70M штатно работают при задержке 0 мс.",
"Omron 70M optical switches work natively at 0 ms debounce."
],
[
"Нет ответа от ресивера/мыши. Слегка сдвиньте мышь и повторите.",
"No response from the receiver/mouse. Move the mouse slightly and retry."
],
[
"Отключение гасит светодиод, сохраняя выбранные цвета ступеней",
"Turning it off hides the LED while keeping the chosen stage colours"
],
[
"Управляет встроенным светодиодом индикации активной ступени.",
"Controls the built-in LED that indicates the active stage."
],
[
". Проверьте правило /etc/udev/rules.d/70-compx-delta.rules.",
". Check the rule /etc/udev/rules.d/70-compx-delta.rules."
],
[
"Мышь находится в режиме сна. Сдвиньте её для чтения памяти.",
"The mouse is asleep. Move it to read the memory."
],
[
"Дистанция прекращения трекинга при подъёме мыши над ковром",
"Distance at which tracking stops when the mouse is lifted off the pad"
],
[
"Записать изменённые настройки во флеш-память мыши (Ctrl+S)",
"Write the changed settings to the mouse flash memory (Ctrl+S)"
],
[
"Фильтрация микрошума на экстремально высоких значениях DPI",
"Micro-noise filtering at extremely high DPI values"
],
[
"Записать изменённые поля этого раздела во флеш-память мыши",
"Write this section's changed fields into the mouse flash memory"
],
[
"0 мс — минимальная задержка для оптических переключателей",
"0 ms — minimum debounce for optical switches"
],
[
"Настройки сохраняются напрямую во встроенную память мыши.",
"Settings are saved directly to the mouse onboard memory."
],
[
"Дампы хранятся локально в ~/.local/state/compx-delta/.",
"Dumps are stored locally in ~/.local/state/compx-delta/."
],
[
"Через сколько бездействия сбрасывать пиковое удержание",
"Idle time after which the peak hold resets"
],
[
"Диапазон PAW3950: 50–30000 DPI с точным шагом 50 DPI.",
"PAW3950 range: 50–30000 DPI in exact 50 DPI steps."
],
[
"Заводские настройки восстановлены (обновлено полей: ",
"Factory settings restored (fields updated: "
],
[
"Синхронизация выдачи кадров PAW3950 с тактами опроса",
"Syncs PAW3950 frame delivery with the polling ticks"
],
[
"Киберспортивный пиковый режим (Highest Performance)",
"Esports peak mode (Highest Performance)"
],
[
"Мышь в режиме сна — слегка сдвиньте её и повторите.",
"The mouse is asleep — move it slightly and retry."
],
[
"Ошибка контрольной суммы базовых параметров EEPROM",
"Checksum error in the base EEPROM parameters"
],
[
"Не удалось подключиться к сессионной шине D-Bus: ",
"Failed to connect to the session D-Bus: "
],
[
"Не удалось прочитать заряд батареи (мышь спит).",
"Failed to read the battery level (the mouse is asleep)."
],
[
"Действует в режиме «Постоянное свечение» (1–5)",
"Applies in Steady light mode (1–5)"
],
[
"Ardor Delta tray уже запущен в текущей сессии.",
"Ardor Delta tray is already running in this session."
],
[
"Количество ступеней DPI должно быть от 1 до 6",
"The number of DPI stages must be between 1 and 6"
],
[
"Перечитать настройки из памяти мыши (Ctrl+R)",
"Re-read the settings from the mouse memory (Ctrl+R)"
],
[
"Слегка сдвиньте мышь и повторите обновление.",
"Move the mouse slightly and refresh again."
],
[
"Паспорт устройства и резервные копии EEPROM",
"Device passport and EEPROM backups"
],
[
"Отменить несохранённые правки этого раздела",
"Discard the unsaved edits in this section"
],
[
"Отклик клика и производительность PAW3950",
"Click response and PAW3950 performance"
],
[
"Сохранить текущий 256-байтный дамп EEPROM",
"Save the current 256-byte EEPROM dump"
],
[
"Индекс активной ступени DPI вне диапазона",
"Active DPI stage index is out of range"
],
[
"Таблица кнопок должна содержать 6 записей",
"The button table must contain 6 records"
],
[
"Неверная контрольная сумма записи кнопки",
"Invalid checksum of the button record"
],
[
"Мышь в режиме сна (сдвиньте для чтения)",
"Mouse is asleep (move it to read)"
],
[
"Debounce должен быть в пределах 0–20 мс",
"Debounce must be within 0–20 ms"
],
[
"Быстрая подстановка в активную ступень",
"Quick insert into the active stage"
],
[
"режим Ultra (повышенный расход заряда)",
"Ultra mode (higher power draw)"
],
[
"» — сдвиньте мышь и попробуйте снова.",
"» — move the mouse and try again."
],
[
"Отменить несохранённые правки в окне",
"Discard unsaved changes in the window"
],
[
"» не совпала с прочитанными байтами.",
"» did not match the bytes read."
],
[
"Базовый режим сенсора (до 1000 Гц)",
"Base sensor mode (up to 1000 Hz)"
],
[
"Действует в режиме «Дыхание» (1–5)",
"Applies in Breathing mode (1–5)"
],
[
"Сглаживание углов (Angle Snapping)",
"Angle snapping"
],
[
"Восстановить заводские настройки?",
"Restore factory settings?"
],
[
"Неподдерживаемая частота опроса: ",
"Unsupported polling rate: "
],
[
"Антидребезг клика (Debounce, мс)",
"Click debounce (ms)"
],
[
"Несохранённые изменения отменены",
"Unsaved changes discarded"
],
[
"Подавление ряби (Ripple Control)",
"Ripple control"
],
[
"Сохранить резервную копию EEPROM",
"Save EEPROM backup"
],
[
"Фиксация 20 000 FPS (Turbo Scan)",
"Lock at 20 000 FPS (Turbo Scan)"
],
[
"Файл резервной копии не найден: ",
"Backup file not found: "
],
[
"Ожидание чтения состояния мыши…",
"Waiting for the mouse state…"
],
[
"Файл заводского дампа не найден",
"Factory dump file not found"
],
[
"Нет прав доступа к /dev/hidraw*",
"No access to /dev/hidraw*"
],
[
"Время удержания пикового режима",
"Peak mode hold time"
],
[
"Световой индикатор ступени DPI",
"DPI stage LED indicator"
],
[
"Ступени чувствительности (DPI)",
"Sensitivity stages (DPI)"
],
[
"Таймер перехода в глубокий сон",
"Deep sleep timer"
],
[
" Гц). Подключите кабель USB-C.",
" Hz). Connect the USB-C cable."
],
[
"Не удалось применить настройку",
"Failed to apply the setting"
],
[
"Частота опроса (Polling Rate)",
"Polling rate"
],
[
"Канал опроса и высота отрыва",
"Polling rate and lift-off distance"
],
[
"Высокая точность (High / HP)",
"High precision (High / HP)"
],
[
"1000 Гц · интервал 1.000 мс",
"1000 Hz · interval 1.000 ms"
],
[
"Восстановить заводской дамп",
"Restore factory dump"
],
[
"Цвет индикатора ступени DPI",
"DPI stage indicator colour"
],
[
"Недопустимое значение DPI: ",
"Invalid DPI value: "
],
[
"Некорректная длина записи (",
"Invalid record length ("
],
[
"Некорректный размер дампа (",
"Invalid dump size ("
],
[
"Энергосбережение (Eco / LP)",
"Power saving (Eco / LP)"
],
[
"Обработка движения сенсора",
"Sensor motion processing"
],
[
"Ошибка сохранения бэкапа: ",
"Backup save error: "
],
[
"Сохранено во флеш-память (",
"Saved to flash memory ("
],
[
"3. Средняя кнопка (колесо)",
"3. Middle button (wheel)"
],
[
"Изменения раздела отменены",
"Section changes discarded"
],
[
"Скорость эффекта дыхания",
"Breathing effect speed"
],
[
"Цвет индикатора ступени ",
"Indicator colour for stage "
],
[
"оптимальная автономность",
"optimal battery life"
],
[
"Критический заряд мыши (",
"Mouse battery critical ("
],
[
"Мышь и ресивер отключены",
"Mouse and receiver are disconnected"
],
[
"Сдвиньте мышь для чтения",
"Move the mouse to read"
],
[
"Открыть софт Ardor Delta",
"Open Ardor Delta app"
],
[
"Ошибка восстановления: ",
"Restore error: "
],
[
"Статус: В сне (2.4 ГГц)",
"Status: asleep (2.4 GHz)"
],
[
"Язык интерфейса изменён",
"Interface language changed"
],
[
"Не удалось применить: ",
"Failed to apply: "
],
[
"Проверьте udev-правило",
"Check the udev rule"
],
[
"2. Правая кнопка (ПКМ)",
"2. Right button (RMB)"
],
[
"Активная ступень DPI: ",
"Active DPI stage: "
],
[
"Недопустимый код LOD: ",
"Invalid LOD code: "
],
[
"Неполный дамп EEPROM (",
"Incomplete EEPROM dump ("
],
[
"Таймер пикового режима",
"Peak mode timer"
],
[
"Ошибка переключения: ",
"Toggle error: "
],
[
"1. Левая кнопка (ЛКМ)",
"1. Left button (LMB)"
],
[
"Аппаратная платформа",
"Hardware platform"
],
[
"Интерфейс и прошивка",
"Interface and firmware"
],
[
"Устройство отключено",
"Device disconnected"
],
[
"↻ Обновление данных…",
"↻ Updating data…"
],
[
"6. Нижняя кнопка DPI",
"6. Bottom DPI button"
],
[
"Число ступеней DPI: ",
"Number of DPI stages: "
],
[
"Ошибка перестройки: ",
"Rebuild error: "
],
[
"Завершить агент трея",
"Quit tray agent"
],
[
"Высота отрыва (LOD)",
"Lift-off distance (LOD)"
],
[
"Низкий заряд мыши (",
"Mouse battery low ("
],
[
"Открыть Ardor Delta",
"Open Ardor Delta"
],
[
"5. Боковая «Вперёд»",
"5. Side Forward"
],
[
"Не удалось открыть ",
"Failed to open "
],
[
"Нет прав доступа к ",
"No access to "
],
[
"Постоянное свечение",
"Steady light"
],
[
"Highest Performance",
"Highest Performance"
],
[
"Нет прав на hidraw",
"No permission on hidraw"
],
[
"4. Боковая «Назад»",
"4. Side Back"
],
[
"Средний клик (СКМ)",
"Middle click (MMB)"
],
[
"Яркость индикатора",
"Indicator brightness"
],
[
"Производительность",
"Performance"
],
[
"Turbo Scan 20K FPS",
"Turbo Scan 20K FPS"
],
[
"Назначение кнопок",
"Button assignment"
],
[
"Состояние питания",
"Power status"
],
[
"Мышь в режиме сна",
"Mouse is asleep"
],
[
" байт, ожидалось ",
" bytes, expected "
],
[
"USB-C кабель (1K)",
"USB-C cable (1K)"
],
[
"USB-C кабель (8K)",
"USB-C cable (8K)"
],
[
"Правый клик (ПКМ)",
"Right click (RMB)"
],
[
"Проверка записи «",
"Write verification «"
],
[
"Цикл ступеней DPI",
"Cycle DPI stages"
],
[
"обновлено полей: ",
"fields updated: "
],
[
"Бэкап сохранён: ",
"Backup saved: "
],
[
"Ожидание чтения…",
"Waiting for data…"
],
[
"Режим индикатора",
"Indicator mode"
],
[
"Энергосбережение",
"Power saving"
],
[
"Яркость свечения",
"Brightness"
],
[
"Боковая «Вперёд»",
"Side Forward"
],
[
"Левый клик (ЛКМ)",
"Left click (LMB)"
],
[
"Скорость дыхания",
"Breathing speed"
],
[
"Таймаут записи «",
"Write timeout «"
],
[
"Кнопки и память",
"Buttons and memory"
],
[
"От аккумулятора",
"On battery"
],
[
"Число ступеней:",
"Number of stages:"
],
[
" Гц · интервал ",
" Hz · interval "
],
[
"Обновить статус",
"Refresh status"
],
[
"Боковая «Назад»",
"Side Back"
],
[
"Индикатор: Выкл",
"Indicator: Off"
],
[
"Язык интерфейса",
"Interface language"
],
[
"Ошибка связи: ",
"Link error: "
],
[
"Сохранить дамп",
"Save dump"
],
[
"Частота опроса",
"Polling rate"
],
[
"Индикатор: Вкл",
"Indicator: On"
],
[
"Синхронизация…",
"Syncing…"
],
[
" байт вместо ",
" bytes instead of "
],
[
"Пиковый режим",
"Peak mode"
],
[
"Режим сенсора",
"Sensor mode"
],
[
"Цвет ступени ",
"Stage colour "
],
[
"Восстановить",
"Restore"
],
[
"2.4 ГГц (1K)",
"2.4 GHz (1K)"
],
[
"2.4 ГГц (2K)",
"2.4 GHz (2K)"
],
[
"2.4 ГГц (4K)",
"2.4 GHz (4K)"
],
[
"2.4 ГГц (8K)",
"2.4 GHz (8K)"
],
[
"DPI ступень ",
"DPI stage "
],
[
" · Прошивка",
" · Firmware "
],
[
"Пресеты DPI",
"DPI presets"
],
[
"Применить (",
"Apply ("
],
[
"Прочитано: ",
"Read: "
],
[
"% · Зарядка",
"% · Charging"
],
[
"Напряжение ",
"Voltage "
],
[
"Ступень DPI",
"DPI stage"
],
[
"Заряжается",
"Charging"
],
[
"✓ Снято в ",
"✓ Captured at "
],
[
"Таймер сна",
"Sleep timer"
],
[
" · Канал: ",
" · Link: "
],
[
" · Канал:",
" · Link: "
],
[
"Нет связи",
"No link"
],
[
"Повторить",
"Retry"
],
[
"Применить",
"Apply"
],
[
"● Активна",
"● Active"
],
[
"В сне · ~",
"Asleep · ~"
],
[
"Осталось ",
"Remaining "
],
[
"Питание: ",
"Power: "
],
[
"Отключена",
"Disabled"
],
[
"Интерфейс",
"Interface"
],
[
"Прошивка:",
"Firmware:"
],
[
"Особое (",
"Custom ("
],
[
"Ошибка: ",
"Error: "
],
[
"Сбросить",
"Reset"
],
[
"Ступень ",
"Stage "
],
[
" изм.): ",
" changed): "
],
[
"Заряд: ~",
"Charge: ~"
],
[
"Выключен",
"Off"
],
[
"Частота ",
"Rate "
],
[
"Сон 2.4G",
"Sleep 2.4G"
],
[
" В (мВ)",
" V (mV)"
],
[
"Выбрать",
"Select"
],
[
"Заряд: ",
"Charge: "
],
[
"Связь: ",
"Link: "
],
[
"2.4 ГГц",
"2.4 GHz"
],
[
"Дыхание",
"Breathing"
],
[
"Кнопка ",
"Button "
],
[
"Опрос…",
"Polling…"
],
[
"Отклик",
"Response"
],
[
"Отмена",
"Cancel"
],
[
"Сенсор",
"Sensor"
],
[
" Гц · ",
" Hz · "
],
[
") для ",
") for "
],
[
"0.7 мм",
"0.7 mm"
],
[
"1.0 мм",
"1.0 mm"
],
[
"2.0 мм",
"2.0 mm"
],
[
"10 мин",
"10 min"
],
[
"15 мин",
"15 min"
],
[
"30 мин",
"30 min"
],
[
"10 сек",
"10 s"
],
[
"30 сек",
"30 s"
],
[
"Связь:",
"Link:"
],
[
" мс ·",
" ms · "
],
[
" мВ ·",
" mV · "
],
[
" мВ (",
" mV ("
],
[
" Гц).",
" Hz)."
],
[
"1 мин",
"1 min"
],
[
"2 мин",
"2 min"
],
[
"5 мин",
"5 min"
],
[
"Узел:",
"Node:"
],
[
" В (",
" V ("
],
[
" мВ)",
" mV)"
],
[
" мВ,",
" mV, "
],
[
"Выкл",
"Off"
],
[
" Гц",
" Hz"
],
[
" мВ",
" mV"
],
[
"Сон",
"Sleep"
],
[
"Вкл",
"On"
],
[
"ГГц",
"GHz"
],
[
" мс",
" ms"
]
];
