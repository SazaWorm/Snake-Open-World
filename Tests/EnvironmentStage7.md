# Этап 7 — библиотека окружения

## Исходники Blender

В `Assets/Blender/Environment/` сохранены `forest_trees.blend`, `forest_rocks.blend`, `forest_vegetation.blend`, `environment_props.blend`, `game_pickups.blend` и `forest_trees_lod.blend`.

`generate_environment.py` создаёт модели и GLB. Общая карта мелкого рельефа находится в `Assets/Textures/Environment/forest_micro_normal.png`. Цвета поверхностей передаются через атрибуты вершин.

## Отдельные GLB

Все модели находятся в `Assets/Models/Environment/`.

| Категория | Файлы без расширения |
| --- | --- |
| Trees | oak_01, oak_02, pine_01, birch_01, willow_01 |
| Rocks | pebble_01, field_rock_01, boulder_01, slab_01, rock_cluster_01 |
| Vegetation | grass_patch_01, tall_grass_01, fern_01, shrub_01, daisy_01, poppy_01, lavender_01, cornflower_01 |
| Props | stump_01, fallen_log_01, branch_01, mushroom_01, arch_01, column_01, barrel_01, crate_01, jug_01, lantern_01, cart_01 |
| Pickups | coin_01, coin_stack_01, banknotes_01 |

В `Assets/Scenes/Environment/` находятся 17 готовых сцен с приближёнными коллизиями для деревьев, камней и крупных предметов. Их создаёт `prepare_collisions.py`. Коллизии можно подстроить под масштаб и правила размещения.

В `Assets/Models/EnvironmentLOD/Trees/` находятся пять облегчённых деревьев. Их создаёт `export_tree_lod.py` из исходного Blender-файла.

## Проверки

`Tests/inspect_environment_glb.py` проверяет заголовки GLB, геометрию, UV, цвета и карту нормалей. `Tests/EnvironmentAssetsSmoke.gd` загрузил в Godot 4.8 все 37 моделей и 17 сцен с коллизиями без ошибок проверки. В журнале Godot есть предупреждение о недоступности системного хранилища сертификатов.

Рендеры Blender и пример отображения в Godot находятся в `Assets/Previews/Environment/`.

Деревья содержат 47–81 тысячу треугольников, облегчённые версии — 11–20 тысяч. Для массового размещения стоит использовать LOD и пространственно сгруппированные MultiMesh, затем провести замер на целевом оборудовании. Полноценная тестовая сцена окружения и проверка производительности остаются на этапе 8. Игровая карта и подбор предметов не изменены.
