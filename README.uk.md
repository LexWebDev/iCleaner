<div align="center">

<img src=".github/images/uk-cover.jpg" alt="iCleaner видаляє програми з усім, що вони залишають">

[English](README.md) · **Українська** · [Русский](README.ru.md)

[![Release](https://img.shields.io/github/v/release/LexWebDev/iCleaner?style=flat-square&color=1c8a78)](https://github.com/LexWebDev/iCleaner/releases/latest)
[![CI](https://img.shields.io/github/actions/workflow/status/LexWebDev/iCleaner/ci.yml?branch=main&style=flat-square&label=tests)](https://github.com/LexWebDev/iCleaner/actions/workflows/ci.yml)
![macOS 27+](https://img.shields.io/badge/macOS-27%2B-1b6a9c?style=flat-square&logo=apple)
![Swift 6](https://img.shields.io/badge/Swift-6-e8734a?style=flat-square&logo=swift&logoColor=white)

Якщо просто перетягнути програму до смітника, її кеш, параметри, журнали та допоміжні файли залишаться на диску.<br>iCleaner знаходить їх, пояснює, що це, і прибирає разом із програмою.

### [Завантажити](https://github.com/LexWebDev/iCleaner/releases/latest)

</div>

## Видалити програму повністю

Усе, що програма залишила на диску, зібрано на одній сторінці: за змістом і з розмірами. Те, у чому iCleaner не впевнений, не позначено, а файли, потрібні іншим програмам, підписано.

<img src=".github/images/uk-remove.jpg" alt="Видалити програму повністю">

## Або лише очистити

Залиш програму та звільни місце від кешу, журналів і завантажених медіа. Вхід в обліковий запис і параметри залишаться на місці.

<img src=".github/images/uk-clean.jpg" alt="Або лише очистити">

## Передумати

Файли йдуть до смітника, а не повз нього. Доки відкрито екран підсумків, одна кнопка поверне все на місце.

<img src=".github/images/uk-result.jpg" alt="Передумати">

## Що ще є

- **Дві теми:** «Глибока вода» та «Графіт і мідь».
- **Три мови:** українська, російська, англійська.
- **Оновлюється сам:** повідомляє про нову версію та встановлює її за кнопкою. Кожне оновлення підписано.
- **Нічого не збирає:** без облікових записів і аналітики. З інтернету питає лише власні оновлення.
- **Рідний для macOS:** написаний на Swift і SwiftUI, завантаження близько 3 МБ.

<img src=".github/images/uk-graphite.jpg" alt="«Графіт і мідь»">

## Як встановити

Потрібні macOS 27 і Mac із чипом Apple.

1. Завантаж `.dmg` з [останнього випуску](https://github.com/LexWebDev/iCleaner/releases/latest), відкрий його та перетягни iCleaner до «Програм».
2. Відкрий iCleaner. macOS не пустить його першого разу: натисни «Готово».
3. Відкрий Системні параметри → «Приватність і безпека», прокрути вниз і натисни «Все одно відкрити».

iCleaner попросить повний доступ до диска: без нього macOS приховує частину папок програм.

## Повернути файли пізніше

Після кожного видалення в `~/Library/Application Support/iCleaner/Journal` залишається запис, куди переміщено кожен файл. Якщо перенесення до смітника перервалося, файли лежать поруч, у папці `Removed`.

## Підтримати проєкт

iCleaner безкоштовний. Якщо він повернув тобі кілька гігабайтів, постав репозиторію ⭐: так його знайдуть інші. Є помилка чи чогось бракує? [Напиши про це](https://github.com/LexWebDev/iCleaner/issues/new).
