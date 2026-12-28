#!/bin/bash -l
# Builds, signs and installs the app through Apple's Windows USB service (Apple Devices must be open).
# Used instead of plain `xtool dev` because usbipd-win breaks large transfers: github.com/dorssel/usbipd-win/issues/924
cd "$(dirname "$0")" || exit 1
socat TCP-LISTEN:27115,bind=127.0.0.1,reuseaddr,fork EXEC:"/mnt/c/Python314/python.exe relay.py" 2>/dev/null &
trap "kill $!" EXIT
sleep 1
USBMUXD_SOCKET_ADDRESS=127.0.0.1:27115 xtool dev
