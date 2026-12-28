# FINCER

A private iPhone app for logging what you are about to spend. Double-tap the back of the phone, type the amount, tap **Spend**.

- Monthly budget with the amount left, updating as you type
- Quick amounts, optional categories (Food, Studies, Misc, Petrol), undo
- History with editing and a Week / Month / Year graph
- Evening reminder and CSV export
- Everything stays on the phone: no account, no network calls

Built with SwiftUI and [xtool](https://github.com/xtool-org/xtool), from Windows, without a Mac. The project and bundle ID are still called SpendTracker: changing the ID would install a separate app without the saved spending.

## Set up on Windows

1. Install Ubuntu: `wsl --install Ubuntu-24.04`
2. In Ubuntu, as root, install the packages:
   `apt install binutils git unzip zip curl gnupg2 socat libc6-dev libcurl4-openssl-dev libedit2 libgcc-13-dev libpython3-dev libsqlite3-0 libstdc++-13-dev libxml2-dev libncurses-dev libz3-dev pkg-config tzdata zlib1g-dev libfuse2t64`
3. Install [Swift 6.4](https://swift.org/install/linux) and [xtool](https://xtool.sh/documentation/xtooldocs/installation-linux) in Ubuntu, with both on root's login `PATH`.
4. Download **Xcode 27.1** as a `.xip` from [Apple](https://developer.apple.com/download/all/?q=Xcode%2027.1). xtool 1.27 cannot open the `.aea` files used from 27.3 on.
5. Run `xtool auth login`, then `xtool sdk install <path to the .xip> --slim`.
6. On Windows, install [Apple Devices](https://apps.microsoft.com/detail/9np83lwlpz9k) and Python. `refresh.sh` expects Python at `C:\Python314\python.exe`; change the path there if yours differs.
7. On the iPhone, turn on Developer Mode in Settings → Privacy & Security.

## Install, and refresh every 7 days

A free Apple ID signs the app for 7 days. Plug in and unlock the phone, open Apple Devices, then run this in PowerShell from the project folder:

```powershell
wsl -d Ubuntu-24.04 -u root --cd "$PWD" -- bash -l refresh.sh
```

Do not delete the app first: that erases the spending history.

`refresh.sh` goes through Apple's USB service on Windows because [usbipd-win breaks large transfers](https://github.com/dorssel/usbipd-win/issues/924).

## Back Tap

Make a Shortcut with **Open App → FINCER**, then choose it in Settings → Accessibility → Touch → Back Tap → Double Tap.

## Check the storage, money and graph logic

In Ubuntu, from the project folder:

```bash
swiftc Sources/SpendTracker/Expense.swift Tests/main.swift -o /tmp/check && /tmp/check
```
