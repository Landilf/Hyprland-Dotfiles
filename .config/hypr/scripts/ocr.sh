#!/usr/bin/env bash

# Prevent multiple instances of slurp
if pgrep -x "slurp" > /dev/null; then
    exit 0
fi

# Create temporary image file
temp_img=$(mktemp --suffix=.png) || exit 1
trap 'rm -f -- "$temp_img"' EXIT

# Select region and capture screen
if ! region=$(slurp) || ! grim -g "$region" "$temp_img"; then
    notify-send "OCR" "Screen capture cancelled"
    exit 1
fi

# Check available languages
available_langs=$(tesseract --list-langs)
langs="eng"

if echo "$available_langs" | grep -q "rus"; then
    langs="rus+eng"
fi

if ! text=$(tesseract "$temp_img" stdout -l "$langs"); then
    notify-send "OCR" "Error during text recognition" -u critical
    exit 1
elif [[ -z "$text" ]]; then
    notify-send "OCR" "No text found in the image" -u critical
elif ! printf '%s\n' "$text" | wl-copy; then
    notify-send "OCR" "Unable to copy text to clipboard" -u critical
    exit 1
else
    notify-send "OCR" "Text copied to clipboard" -i chat-history-symbolic
fi
