#!/usr/bin/env python3
"""يكتب lib/build_info.dart من pubspec.yaml: مصدر واحد لرقم البناء.

كان الرقم مكتوبا باليد في main.dart فتخلّف عن pubspec، فصار التطبيق يقارن
بناء قديما (29) بكتالوج قديم (29) ولا يرى أي تحديث. التشغيل هنا في CI قبل كل بناء.
"""
import json
import re
import sys

src = open('pubspec.yaml', encoding='utf-8').read()
m = re.search(r'^version:\s*([0-9][^\s+]*)', src, re.M)
if not m:
    sys.exit('no version in pubspec.yaml')
name = m.group(1)
b = re.search(r'^version:\s*[^\s+]*\+(\d+)', src, re.M)
if not b:
    sys.exit('pubspec version has no +build number')
build = int(b.group(1))

open('lib/build_info.dart', 'w', encoding='utf-8').write(
    "// ملف مُولَّد آليا من pubspec.yaml — لا تعدّله يدويا.\n"
    "// tools/gen_build_info.py\n\n"
    f"const int kAppBuild = {build};\n"
    f"const String kAppVersion = '{name}';\n"
)
print(f'build_info: {name} +{build}')

# جدول مقاطع الأذكار ككود Kotlin: القراءة من assets داخل BroadcastReceiver تفشل
# لأن ملفات Flutter تحت flutter_assets/، فكانت القائمة تخرج فارغة ولا يُعرف أي صوت يشغّل.
try:
    clips = json.load(open('assets/adhkar_clips.json', encoding='utf-8'))
    lines = [
        '// ملف مُولَّد آليا من assets/adhkar_clips.json — لا تعدّله يدويا.',
        'package com.wsalahe.quran_app',
        '',
        'object AdhkarClips {',
        '    // (اسم ملف الصوت في res/raw، نص الذكر)',
        '    val CLIPS: Array<Array<String>> = arrayOf(',
    ]
    for c in clips:
        raw = str(c.get('raw', '')).replace('"', '')
        txt = str(c.get('text', 'ذكر')).replace('\\', '\\\\').replace('"', '\\"')
        lines.append(f'        arrayOf("{raw}", "{txt}"),')
    lines += ['    )', '}', '']
    open('android/app/src/main/kotlin/com/wsalahe/quran_app/AdhkarClips.kt', 'w', encoding='utf-8').write('\n'.join(lines))
    print(f'adhkar clips kotlin: {len(clips)}')
except FileNotFoundError:
    pass

# كتالوج التطبيق: رقم البناء الذي يقرأه التطبيق ليعرف أن هناك تحديثا
try:
    d = json.load(open('catalog.json', encoding='utf-8'))
    if int(d.get('app_build', 0)) != build:
        d['app_build'] = build
        json.dump(d, open('catalog.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
        print(f"catalog: app_build -> {build}")
    else:
        print(f'catalog: app_build already {build}')
except FileNotFoundError:
    pass
