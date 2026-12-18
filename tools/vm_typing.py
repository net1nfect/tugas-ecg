#!/usr/bin/env python3
"""Ketik teks ke VM Windows lewat QEMU monitor sendkey (tanpa guest agent)."""
import subprocess, sys, time

SOCK = "/home/si-hitam/vm/win11/mon/mon.sock"

MAP = {
    ' ': 'spc', '\\': 'backslash', ':': 'shift-semicolon', '.': 'dot',
    '-': 'minus', '/': 'slash', '_': 'shift-minus', '"': 'shift-apostrophe',
    '=': 'equal', '(': 'shift-9', ')': 'shift-0', '&': 'shift-7', '%': 'shift-5',
    '|': 'shift-backslash', ',': 'comma', ';': 'semicolon', "'": 'apostrophe',
    '+': 'shift-equal', '@': 'shift-2', '#': 'shift-3', '$': 'shift-4',
    '*': 'shift-8', '!': 'shift-1', '?': 'shift-slash', '<': 'shift-comma',
    '>': 'shift-dot', '[': 'bracket_left', ']': 'bracket_right',
}

def send(key):
    subprocess.run(["socat", "-", f"UNIX-CONNECT:{SOCK}"],
                   input=f"sendkey {key}\n", text=True, capture_output=True)

def send_text(text):
    for ch in text:
        if ch.isalpha():
            k = ch if ch.islower() else 'shift-' + ch.lower()
        elif ch.isdigit():
            k = ch
        elif ch in MAP:
            k = MAP[ch]
        else:
            continue
        send(k)
        time.sleep(0.05)

def send_special(name):
    send(name)
    time.sleep(0.2)

if __name__ == "__main__":
    cmd = sys.argv[1]
    if cmd == "text":
        send_text(sys.argv[2])
    elif cmd == "key":
        send_special(sys.argv[2])
    elif cmd == "winr":
        send("meta_l-r")
        time.sleep(1.2)
