# App names

Every file in dots names an app the same way: by its file name in lowercase, with `_` between words. Malum looks the name up among the installed apps and uses the app's bundle ID wherever macOS or another app needs one.

| App | Name |
| --- | --- |
| `Bitwarden.app` | `bitwarden` |
| `Home Assistant.app` | `home_assistant` |
| `Mail.app` | `mail` |
| `Finder.app` | `finder` |

Apps are found where the [launcher](launcher.md) looks: `/Applications`, `~/Applications`, Apple's own apps and Finder. Any run of characters other than letters and digits becomes one `_`. When two apps make the same name, the first one keeps it.

A few parts of macOS have no app file of their own, so they have a fixed name:

| Name | What it is |
| --- | --- |
| `password_prompts` | The dialogs that ask for your password. |
| `open_and_save_dialogs` | The Open and Save dialogs of every app. |
| `system_alerts` | macOS's own alerts, such as the one before an app from the internet opens. |
| `archive_utility` | Archive Utility, which opens zip files. |

A name no installed app has is a warning at its line, with the nearest name when one is close, such as `no app is called bitwardn, did you mean bitwarden?`. Everything else in the file still works. The menu bar app looks the names up each time it reads the config, so after installing an app, use Reload in the menu. `malum run` looks them up again after it installs the packages, so on a new Mac the warnings it shows when it starts, for apps it's about to install, can be ignored.

Inspect window shows an app's name under "name in dots", ready to copy into a file.
