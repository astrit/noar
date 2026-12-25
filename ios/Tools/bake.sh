#!/bin/zsh
# Rebuilds every generated asset: models, textures, sound. Needs only Xcode.
set -e
cd "$(dirname "$0")"; B=$(mktemp -d); R=../Noar/Resources; mkdir -p $R/Models $R/Textures $R/Audio $B/wav
swiftc -O Sculpt/*.swift -o $B/sculpt && $B/sculpt $R/Models && mv $R/Models/people.json $R/people.json
swiftc -O Textures/main.swift -o $B/tex && $B/tex $R/Textures ../..
mkdir -p $R/Fonts && python3 Font/make_font.py $R/Fonts/NoarCarved.ttf
swiftc -O Audio/main.swift -o $B/audio && $B/audio $B/wav
for f in $B/wav/*.wav; do n=$(basename $f .wav); case $n in music_*) afconvert -f caff -d ima4 $f $R/Audio/$n.caf;; *) afconvert -f caff -d LEI16 -c 1 --mix $f $R/Audio/$n.caf;; esac; done
rm -rf $B
B=$(mktemp -d); swiftc -O Portraits/main.swift -o $B/p && $B/p $R ../Noar/Assets.xcassets/AppIcon.appiconset/icon.png; rm -rf $B
