#!/usr/bin/env python3
"""Distributable Android build guard. Ordinary CI debug APKs are not distributable."""
import argparse
import ipaddress
import pathlib
import shutil
import subprocess
import urllib.parse

def validate_api_url(value):
    parsed = urllib.parse.urlsplit(value)
    host = (parsed.hostname or '').lower()
    if parsed.scheme != 'https' or not host or parsed.username or parsed.password or parsed.query or parsed.fragment or parsed.path != '/api':
        raise ValueError('An explicit HTTPS API URL ending /api is required')
    try:
        address = ipaddress.ip_address(host)
    except ValueError:
        if '.' not in host or host.endswith(('.localhost', '.local', '.internal')) or host == 'localhost':
            raise ValueError('Local or unqualified API hosts are forbidden')
    else:
        if not address.is_global:
            raise ValueError('Loopback, private and reserved API addresses are forbidden')
    _ = parsed.port  # reject invalid ports
    return value

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--api-url', required=True)
    parser.add_argument('--kind', choices=['apk', 'appbundle'], default='appbundle')
    parser.add_argument('--check-only', action='store_true')
    args = parser.parse_args()
    try:
        validate_api_url(args.api_url)
    except ValueError as error:
        parser.error(str(error))
    if args.check_only:
        print('Public HTTPS API input valid; signing and native build NOT RUN')
    else:
        root = pathlib.Path(__file__).resolve().parents[2]
        key = root / 'frontend/android/key.properties'
        if not key.is_file():
            parser.error('A restricted release key.properties is required; debug signing is forbidden')
        properties = dict(line.split('=', 1) for line in key.read_text().splitlines() if '=' in line and not line.lstrip().startswith('#'))
        if any(not properties.get(name, '').strip() for name in ['storeFile', 'storePassword', 'keyAlias', 'keyPassword']):
            parser.error('All four release signing properties are required; no build started')
        if properties['keyAlias'].strip().lower() == 'androiddebugkey':
            parser.error('The Android debug signing alias is forbidden')
        store_file = pathlib.Path(properties['storeFile'].strip())
        if store_file.name.lower() == 'debug.keystore':
            parser.error('The Android debug keystore is forbidden')
        if not store_file.is_absolute() or not store_file.is_file():
            parser.error('storeFile must name an existing absolute release keystore')
        flutter = shutil.which('flutter')
        if not flutter:
            parser.error('Pinned Flutter SDK is required on PATH')
        subprocess.run([flutter, 'build', args.kind, '--release', '--dart-define=API_BASE_URL=' + args.api_url], cwd=root / 'frontend', check=True)
