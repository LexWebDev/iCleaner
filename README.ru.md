<div align="center">

<img src=".github/images/ru-cover.jpg" alt="iCleaner удаляет программы со всем, что они оставляют">

[English](README.md) · [Українська](README.uk.md) · **Русский**

[![Release](https://img.shields.io/github/v/release/LexWebDev/iCleaner?style=flat-square&color=1c8a78)](https://github.com/LexWebDev/iCleaner/releases/latest)
[![CI](https://img.shields.io/github/actions/workflow/status/LexWebDev/iCleaner/ci.yml?branch=main&style=flat-square&label=tests)](https://github.com/LexWebDev/iCleaner/actions/workflows/ci.yml)
![macOS 27+](https://img.shields.io/badge/macOS-27%2B-1b6a9c?style=flat-square&logo=apple)
![Swift 6](https://img.shields.io/badge/Swift-6-e8734a?style=flat-square&logo=swift&logoColor=white)

Если просто перетащить программу в корзину, её кэш, настройки, журналы и вспомогательные файлы останутся на диске.<br>iCleaner находит их, объясняет, что это, и убирает вместе с программой.

### [Скачать](https://github.com/LexWebDev/iCleaner/releases/latest)

</div>

## Удалить программу целиком

Всё, что программа оставила на диске, собрано на одной странице: по смыслу и с размерами. То, в чём iCleaner не уверен, не отмечено, а файлы, нужные другим программам, подписаны.

<img src=".github/images/ru-remove.jpg" alt="Удалить программу целиком">

## Или только очистить

Оставь программу и освободи место от кэша, журналов и скачанных медиа. Вход в аккаунт и настройки останутся на месте.

<img src=".github/images/ru-clean.jpg" alt="Или только очистить">

## Передумать

Файлы уходят в корзину, а не мимо неё. Пока открыт экран итогов, одна кнопка вернёт всё на место.

<img src=".github/images/ru-result.jpg" alt="Передумать">

## Что ещё есть

- **Две темы:** «Глубокая вода» и «Графит и медь».
- **Три языка:** украинский, русский, английский.
- **Обновляется сам:** сообщает о новой версии и ставит её по кнопке. Каждое обновление подписано.
- **Ничего не собирает:** без аккаунтов и аналитики. Из интернета запрашивает только собственные обновления.
- **Родной для macOS:** написан на Swift и SwiftUI, загрузка около 3 МБ.

<img src=".github/images/ru-graphite.jpg" alt="«Графит и медь»">

## Как установить

Нужны macOS 27 и Mac с чипом Apple.

1. Скачай `.dmg` из [последнего выпуска](https://github.com/LexWebDev/iCleaner/releases/latest), открой его и перетащи iCleaner в «Программы».
2. Открой iCleaner. macOS не пустит его в первый раз: нажми «Готово».
3. Открой Системные настройки → «Конфиденциальность и безопасность», прокрути вниз и нажми «Все равно открыть».

iCleaner попросит полный доступ к диску: без него macOS скрывает часть папок программ.

## Вернуть файлы позже

После каждого удаления в `~/Library/Application Support/iCleaner/Journal` остаётся запись, куда перемещён каждый файл. Если перенос в корзину прервался, файлы лежат рядом, в папке `Removed`.

## Поддержать проект

iCleaner бесплатный. Если он вернул тебе несколько гигабайт, поставь репозиторию ⭐: так его найдут другие. Есть ошибка или чего-то не хватает? [Напиши об этом](https://github.com/LexWebDev/iCleaner/issues/new).
