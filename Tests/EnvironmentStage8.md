# Этап 8 — тестовая сцена окружения

Откройте `Scenes/EnvironmentTest.tscn` в Godot 4.8 и нажмите F6. После запуска нажмите кнопку начала игры. Основная сцена проекта и настройки запуска остались прежними.

## Состав

- `Scenes/EnvironmentTest.tscn`, `Scenes/WorldEnvironmentTest.tscn` и `Scenes/EnvironmentFood.tscn` — отдельная игровая сцена, мир и предметы.
- `Scripts/EnvironmentDecorations.gd` — размещение окружения, препятствия и три уровня детализации деревьев.
- `Scripts/EnvironmentFood.gd`, `Scripts/EnvironmentFoodSpawner.gd`, `Scripts/EnvironmentGameManager.gd` — подключение предметов и управление тестовой сценой.
- `Shaders/ForestGround.gdshader` и `Assets/Textures/Environment/` — покрытие земли.
- `Assets/Blender/Environment/` и `Assets/Models/EnvironmentLOD/Trees/` — исходники и экспорт дополнительного уровня детализации деревьев.
- `Assets/Previews/Environment/Environment_gameplay.png` — снимок игрового вида.

## Проверки

`Tests/EnvironmentGameSmoke.gd` проверяет размещение, препятствия, проход под аркой, уровни детализации, сбор, рост, движение, контакт с мобом и паузу. Все проверки прошли. `Tests/EnvironmentAssetsSmoke.gd` проверяет импорт моделей и обёртки сцен. Проверено 42 GLB и 17 сцен. `Tests/inspect_environment_glb.py` проверяет структуру GLB.

В коротком замере `Tests/EnvironmentBenchmark.gd` с графическим рендерингом на RTX 2060 SUPER при 1280×720 без VSync среднее время кадра составило 11,60 мс, 95-й процентиль — 16,55 мс. Замер длился 300 кадров после прогрева. Результат зависит от оборудования и участка карты. Длительная нагрузка и очень длинная змея отдельно не проверялись.

При запуске консоль Godot сообщила об ошибке чтения системного хранилища корневых сертификатов. Проверки завершились успешно. Коллизии окружения приближённые, переключение уровней детализации дискретное и может быть заметно при движении.
