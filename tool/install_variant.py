#!/usr/bin/env python3
"""Temporary: makes a stripped build to find what stops the APK installing
on a Samsung S24 Ultra. Usage: python3 tool/install_variant.py <variant>"""
import re, shutil, sys

def edit(path, f):
    s = open(path).read()
    t = f(s)
    assert t != s, path
    open(path, 'w').write(t)

def drop_class(s, name, stub):
    i = s.index(f'class {name}')
    j = s.index('{', i)
    depth = 0
    for k in range(j, len(s)):
        depth += {'{': 1, '}': -1}.get(s[k], 0)
        if depth == 0:
            return s[:i] + stub + s[k + 1:]
    raise ValueError(name)

def nogeo():
    edit('pubspec.yaml', lambda s: re.sub(r'\n  geolocator:[^\n]*', '', s))
    edit('lib/core/location/location_service.dart', lambda s: drop_class(
        s.replace("import 'package:geolocator/geolocator.dart';\n", ''),
        'DeviceLocationService',
        'class DeviceLocationService extends NoLocation {\n'
        '  DeviceLocationService();\n}'))

def nosensors():
    edit('pubspec.yaml', lambda s: re.sub(r'\n  sensors_plus:[^\n]*', '', s))
    edit('lib/core/location/compass.dart', lambda s: drop_class(
        s.replace("import 'package:sensors_plus/sensors_plus.dart';\n", ''),
        'SensorCompass',
        'class SensorCompass extends NoCompass {\n  SensorCompass();\n}'))

def noexact():
    edit('android/app/src/main/AndroidManifest.xml', lambda s: re.sub(
        r'\n *<uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM" />', '', s))

def noraw():
    shutil.rmtree('android/app/src/main/res/raw')

{'full': lambda: None, 'nogeo': nogeo, 'nosensors': nosensors, 'noexact': noexact,
 'noraw': noraw}[sys.argv[1]]()
