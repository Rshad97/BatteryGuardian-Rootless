"""Analyze each iOS translation unit with the same SDK and Theos declarations used by the build."""
from pathlib import Path
import os, plistlib, subprocess, tempfile
root=Path(__file__).resolve().parents[1]
theos=Path(os.environ['THEOS'])
sdk=theos/'sdks/iPhoneOS16.5.sdk'
flags=['xcrun','clang','--analyze','-target','arm64-apple-ios17.0','-isysroot',str(sdk),'-fobjc-arc','-fblocks','-DTHEOS_PACKAGE_INSTALL_PREFIX="/var/jb"']
for path in [root/'Core',theos/'include',theos/'vendor/include',theos/'vendor/include/iphone',theos/'vendor/include/iphone/rootless']:
    flags.extend(['-I',str(path)])
flags.extend(['-F',str(sdk/'System/Library/PrivateFrameworks')])
with tempfile.TemporaryDirectory() as tmp:
    for path in [root/'Monitor.m',*(p for directory in ('Core','App','Settings','ControlCenter','Helper') for p in (root/directory).glob('*.m'))]:
        report=Path(tmp)/'analysis.plist'
        subprocess.run([*flags,'-Xanalyzer','-analyzer-output=plist','-o',str(report),str(path)],check=True)
        issues=plistlib.loads(report.read_bytes())['diagnostics']
        if issues: raise SystemExit(str(path)+': '+str([row['description'] for row in issues]))
    print('All iOS Objective-C translation units analyzed.')
