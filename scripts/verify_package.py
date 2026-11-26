#!/usr/bin/env python3
"""Verify the actual rootless package, including every installed Mach-O slice."""
import argparse
import hashlib
import pathlib
import plistlib
import struct
import subprocess
import tempfile
from collections import Counter
ROOT=pathlib.Path(__file__).resolve().parents[1]
PKG="com.rashad.batteryguardian"
VERSION="1.0.0"
ARCH="iphoneos-arm64"
def run(*args):
    return subprocess.check_output(args,text=True).strip()
def slices(data):
    if data[:4]==bytes.fromhex("cafebabe"):
        n=struct.unpack_from(">I",data,4)[0]
        entries=[struct.unpack_from(">IIIII",data,8+20*i) for i in range(n)]
        return [data[off:off+size] for _,_,off,size,_ in entries]
    return [data]
def inspect(binary,system,release):
    subs=[]
    for part in slices(binary.read_bytes()):
        magic,cpu,sub,typ,ncmds,sz,flags,pad=struct.unpack_from("<8I",part)
        assert magic==0xfeedfacf and cpu==0x100000c, binary
        off=32; signed=False;target=False
        for _ in range(ncmds):
            cmd,length=struct.unpack_from("<II",part,off)
            assert length>=8 and off+length<=len(part)
            if cmd==0x1d:
                pos,size=struct.unpack_from("<II",part,off+8)
                signed=size>0 and pos+size<=len(part) and part[pos:pos+4]==bytes.fromhex("fade0cc0")
            if cmd==0x32:
                platform,minos=struct.unpack_from("<II",part,off+8)
                target=platform==2 and minos==0x110000
            if cmd==0x25: target=struct.unpack_from("<I",part,off+8)[0]==0x110000
            off+=length
        assert signed and target,(binary,hex(sub),signed,target)
        if release and (sub&0xffffff)==2: assert sub&0x80000000, "arm64e slice uses the legacy ABI: "+str(binary)
        subs.append(sub&0xffffff)
    assert sorted(subs)==([0,2] if system else [0]),(binary,subs)
def verify(deb,release):
    for k,v in {"Package":PKG,"Version":VERSION,"Architecture":ARCH,"Needs":"respring"}.items():assert run("dpkg-deb","-f",deb,k)==v,k
    assert run("dpkg-deb","-f",deb,"Depends")== "firmware (>= 17.0), firmware (<< 18.0), ellekit, preferenceloader, uikittools"
    with tempfile.TemporaryDirectory() as tmp:
        root=pathlib.Path(tmp); data=root/"data";ctrl=root/"control"
        subprocess.run(["dpkg-deb","-x",deb,data],check=True);subprocess.run(["dpkg-deb","-e",deb,ctrl],check=True)
        files=[p for p in data.rglob("*") if p.is_file()]
        assert files and all(p.is_relative_to(data/"var/jb") and not p.is_symlink() for p in files)
        jb=data/"var/jb";app=jb/"Applications/BatteryGuardian.app"
        prefs=jb/"Library/PreferenceBundles/BGPrefs.bundle";cc=jb/"Library/ControlCenter/Bundles/BGModule.bundle"
        for d in (app,prefs,cc):
            info=plistlib.loads((d/"Info.plist").read_bytes());assert info["CFBundleShortVersionString"]==info["CFBundleVersion"]==VERSION
            inspect(d/info["CFBundleExecutable"],d!=app,release)
        inspect(jb/"Library/MobileSubstrate/DynamicLibraries/BGObserver.dylib",True,release)
        filt=plistlib.loads((jb/"Library/MobileSubstrate/DynamicLibraries/BGObserver.plist").read_bytes())
        assert filt=={"Filter":{"Bundles":["com.apple.springboard"]}}
        inspect(jb/"usr/libexec/batteryguardian/bgrestore",False,release)
        for lang in ("en","ar"):
            assert (app/(lang+".lproj")/"Localizable.strings").stat().st_size>2000
        assert (app/"Icon60@3x.png").read_bytes()[:8]==b"\x89PNG\r\n\x1a\n"
        assert (app/"Guardian.wav").read_bytes()[:4]==b"RIFF"
        prefentry=plistlib.loads((jb/"Library/PreferenceLoader/Preferences/BatteryGuardian.plist").read_bytes())
        assert prefentry["entry"]["bundle"]=="BGPrefs" and prefentry["entry"]["detail"]=="BGPrefsRoot"
        for f in ("postinst","prerm"):
            assert (ctrl/f).stat().st_mode&0o111;subprocess.run(["sh","-n",ctrl/f],check=True)
        # Exercise the real maintainer scripts with isolated command recorders.
        # Mobile Mach-O programs and SpringBoard are exercised on a device separately.
        helper=jb/"usr/libexec/batteryguardian/bgrestore";uicache=jb/"usr/bin/uicache";uicache.parent.mkdir(parents=True,exist_ok=True)
        for prog in (helper,uicache):
            prog.write_text('#!/bin/sh\necho "$(basename "$0") $1" >> "$DPKG_ROOT/calls"\n');prog.chmod(0o755)
        import os
        env={**os.environ,"DPKG_ROOT":str(data)}
        for script,arg in (("postinst","configure"),("prerm","upgrade"),("postinst","configure"),("prerm","remove")):
            subprocess.run([ctrl/script,arg],check=True,env=env)
        assert (data/"calls").read_text().splitlines()==["bgrestore install","uicache -p","bgrestore install","uicache -p","bgrestore remove","uicache -u"]
    print(f"{deb.name}: payload, metadata, 5 Mach-O binaries, signatures, localization and simulated install/upgrade/removal passed.")
    print("SHA256",hashlib.sha256(deb.read_bytes()).hexdigest())
if __name__=="__main__":
    parser=argparse.ArgumentParser();parser.add_argument("deb",type=pathlib.Path);parser.add_argument("--release",action="store_true");args=parser.parse_args();verify(args.deb,args.release)
