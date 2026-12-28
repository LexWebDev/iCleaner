# Changelog

## 0.3.0

- Leftovers: finds files of apps that were removed long ago. Open it at the bottom of the app list, check the list and tick what you don’t need.
- Nothing is ticked in advance, doubtful finds are marked “Possibly”, and every file has a reason next to it.
- Right before moving anything iCleaner checks again that the app has not been installed since. Every app gets its own line in History and can be put back alone.
- The number of apps moved from the bottom of the list to the search field.

## 0.2.0

- History of removals: see what was removed or cleaned and when, and put it back while it is still in the Trash, even after a restart. Open it at the bottom of the app list or with ⌘Y.
- Never overwrites a file that has taken the old place, and says which files can no longer be put back.
- For safety, system services and files of Apple's own apps are not put back from History, only right after the removal.
- Removals made by versions 0.1.0 and 0.1.1 are listed, but can only be put back by hand.

## 0.1.1

- Finds more of what apps leave behind: downloaded Firefox and Zen updates, and the folders of VS Code, OBS and ChatGPT.
- Files of a separate release, such as Chrome Canary or Chrome for Testing, are no longer ticked together with the main app.
- Tells you which folders could not be read, so an incomplete list no longer looks complete.

## 0.1.0

- Removes apps together with the files they leave behind. Everything goes to the Trash and can be put back right after the removal.
- Cleans caches and downloaded media without touching the app itself.
- Updates itself: tells you about a new version and installs it when you press the button.
