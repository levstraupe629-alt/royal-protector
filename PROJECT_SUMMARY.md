# Royal Protector — Полный отчёт по проекту

## Что делали (цели и задачи)

### 1. HUD-блок CrystalHUD
- Иконка кристалла
- Счётчик: «Кристаллы: N»
- Кнопки «Магазин» (res://shop.tscn) и «Навыки» (res://skill_tree.tscn)

### 2. Древо навыков (skill_tree.gd / res://skill_tree.tscn)
- Радиальное древо в стиле созвездия
- Ядро + 4 ветки: стрелки/скорость, ближний бой, защита/башни, экономика
- Панорамирование, зум, панель информации
- **106 навыков** (16 основных + 90 по 6 секторам на 4 орбитах)

### 3. Магазин персонажей (shop.gd / res://shop.tscn)
- Горизонтальная прокрутка с кнопками < и >
- 4 новых героя:
  - **Маг (char_mage)** — урон по площади
  - **Рыцарь (char_knight)** — стандартный урон и скорость
  - **Арбалетчик/Ван Хельсинг (char_crossbowman)** — маленький урон, быстрая стрельба
  - **Ассасин (char_assassin)** — нормальный урон, быстрая скорость, усиленная атака x2 сзади

### 4. Начисление кристаллов
- После победы: +5 на обычных уровнях, +10 на уровне 3
- Отображение награды на панели информации уровня в world_map.gd

### 5. Применение бонусов из skill_tree в game.gd
- Все навыки из древа применяются к бойцам в бою

### 6. Уровень 4
- Новая карта: «Ночная поляна» (menu_bg_castle.png / level4_night_*.png)
- Путь слева направо
- Реалистичная детализированная эстетика (без мультяшности)

### 7. Главное меню (main_menu.gd / main_menu.tscn)
- Фон: замок и долина на рассвете (menu_bg_castle.png)
- Логотип: logo_royal_protector.png (корона + мечи)
- Подзаголовок: «Defend the Kingdom»
- Кнопки: NEW GAME / CONTINUE / SETTINGS / QUIT
- Все кнопки задаются через код, без VBoxContainer

---

## Файлы проекта

### Скрипты (.gd)
| Файл | Описание |
|------|----------|
| `skill_tree.gd` | Древо навыков, 106 узлов, сохранение в user://progress.cfg |
| `shop.gd` | Магазин персонажей, покупка героев, сохранение в user://progress.cfg |
| `mage.gd` | Маг — атака по площади, splash_radius = 95 |
| `knight.gd` | Рыцарь — 1-в-1 по коду Гладиатора (сектор удара, круг дальности) |
| `crossbowman.gd` | Арбалетчик — быстрая стрельба, attack_cooldown = 0.35, damage = 10 |
| `assassin.gd` | Ассасин — быстрый ближний бой, удар сзади x2 урон |
| `game.gd` | Интеграция всех бонусов skill_tree, купленных персонажей |
| `world_map.gd` | Карта мира, начисление кристаллов, кнопки магазина/навыков |
| `main_menu.gd` | Главное меню, создание UI через код |

### Сцены (.tscn)
| Файл | Описание |
|------|----------|
| `skill_tree.tscn` | Древо навыков |
| `shop.tscn` | Магазин персонажей |
| `main_menu.tscn` | Главное меню |

### Изображения
| Файл | Описание |
|------|----------|
| `menu_bg_castle.png` | Фон главного меню — замок и долина на рассвете |
| `logo_royal_protector.png` | Логотип с короной и перекрёстными мечами |
| `btn_newgame.png` | Кнопка NEW GAME (380×60, прозрачный фон) |
| `btn_continue.png` | Кнопка CONTINUE |
| `btn_settings.png` | Кнопка SETTINGS |
| `btn_quit.png` | Кнопка QUIT |
| `mage_profile.png` | Портрет Мага |
| `knight_profile.png` | Портрет Рыцаря |
| `crossbowman_profile.png` | Портрет Арбалетчика |
| `assassin_profile.png` | Портрет Ассасина |
| `mage_spritesheet_clean.png` | Спрайт-лист Мага (4 кадра, чёрный фон) |
| `assassin_spritesheet.png` | Спрайт-лист Ассасина (прозрачный) |
| `assassin_spritesheet_blue.png` | Спрайт-лист Ассасина (синий фон) |
| `level4_night_*.png` | Карта 4 уровня (ночная) |

---

## Сохранение прогресса

### skill_tree.gd → user://progress.cfg
Секция `skill_tree`:
- `max_hp`, `start_gold`, `extra_tower_slot`, `archer_damage`, `attack_speed`, `crit_chance`, `gladiator_damage`, `all_damage`, `kill_gold`

### shop.gd → user://progress.cfg
Секция `shop`:
- `char_mage`, `char_knight`, `char_crossbowman`, `char_assassin`

---

## Архитектура сохранения
- `user://progress.cfg` — единый файл конфигурации для прогресса
- Секции: `skill_tree` и `shop`
- Обработка в `world_map.gd` и `skill_tree.gd`
