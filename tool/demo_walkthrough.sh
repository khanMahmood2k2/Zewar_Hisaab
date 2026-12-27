#!/usr/bin/env bash
# Drives the Zewar Hisaab demo on the AC2001 phone (1080x2400) over ADB.
# Start the phone's built-in Screen Recorder FIRST, then run this script.
# Needs: a signed-in account, the sample bill as the first photo in the gallery.
#
#   tool/demo_walkthrough.sh [adb-serial]
set -euo pipefail
D="${1:-adb-6300d403-5pNA1F._adb-tls-connect._tcp}"
PKG=com.example.zewar_hisaab

adb -s "$D" shell cmd notification set_dnd on   # no notifications in the video
trap 'adb -s "$D" shell cmd notification set_dnd off' EXIT
adb -s "$D" shell am force-stop "$PKG"
adb -s "$D" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null
sleep 9

# All taps/sleeps run on the phone so timing is exact (~135 s in total).
adb -s "$D" shell '
sleep 4;
input tap 540 1031; sleep 6;            # gold rates board
input tap 80 195; sleep 2;              # back
input tap 180 1440; sleep 3;            # Check a bill
input tap 540 408; sleep 2.5;           # Scan bill
input tap 372 2062; sleep 4.5;          # Choose from gallery
input tap 176 1640; sleep 13;           # pick the bill, wait for Gemini scan
input swipe 540 1900 540 600 600; sleep 3;   # review extracted charges
input tap 540 2220; sleep 6;            # Check bill -> breakdown
input swipe 540 1700 540 900 600; sleep 3;
input tap 80 195; sleep 2; input tap 80 195; sleep 2;   # back to home
input tap 228 1812; sleep 13;           # Gold Shops Map
input tap 254 2226; sleep 6;            # Directions to nearest shop
input tap 400 372; sleep 3;             # edit the start field
input tap 348 1164; sleep 5;            # Choose on map
input swipe 540 1100 700 1500 600; sleep 3;  # move the pin
input tap 540 2198; sleep 7; sleep 3;   # Use this location
input tap 282 2248; sleep 7; sleep 3;   # Route preview with green start pin
input tap 80 195; sleep 2; input tap 80 195; sleep 2; input tap 80 195; sleep 3;
input tap 780 1812; sleep 3;            # Zewar assistant
input tap 540 1160; sleep 12; sleep 4;  # ask "What are making charges?"
input tap 80 195; sleep 4               # back to home
'
echo "Walkthrough finished - stop the phone's screen recorder now."
