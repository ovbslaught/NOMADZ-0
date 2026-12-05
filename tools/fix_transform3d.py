#!/usr/bin/env python3
"""Idempotent fixer for residual '1. 0' period tokens in .tscn Transform3D constructors.
Run from repo root. Replaces '1. 0' with '1, 0' in transform lines only.
"""
import os
import re

def fix_file(path: str) -> bool:
    with open(path, 'r', encoding='utf-8') as f:
        content = f.read()
    original = content
    # Targeted replacement for the common artifact
    content = content.replace('1. 0', '1, 0')
    content = content.replace('0. 0', '0, 0')
    if content != original:
        with open(path, 'w', encoding='utf-8') as f:
            f.write(content)
        return True
    return False

def main():
    fixed = 0
    for root, _, files in os.walk('.'):
        for name in files:
            if name.endswith('.tscn'):
                path = os.path.join(root, name)
                if fix_file(path):
                    print(f'Fixed: {path}')
                    fixed += 1
    print(f'Total files fixed: {fixed}')

if __name__ == '__main__':
    main()
