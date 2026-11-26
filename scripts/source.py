#!/usr/bin/env python3
"""Add one verified package to an existing flat APT repository and check every referenced file."""
import argparse,bz2,email.utils,gzip,hashlib,json,pathlib,shutil,subprocess
ROOT=pathlib.Path(__file__).resolve().parents[1]
IDENT="com.rashad.batteryguardian"
def digest(b,name="sha256"):return hashlib.new(name,b).hexdigest()
def fields(block):
    return dict(line.split(": ",1) for line in block.splitlines() if ": " in line and not line.startswith(" "))
def check(directory):
    packages=(directory/"Packages").read_bytes()
    assert gzip.decompress((directory/"Packages.gz").read_bytes())==packages
    assert bz2.decompress((directory/"Packages.bz2").read_bytes())==packages
    counts={}
    for block in packages.decode().strip().split("\n\n"):
        f=fields(block); key=f["Package"]; counts[key]=counts.get(key,0)+1
        path=(directory/f["Filename"]).resolve();assert path.is_relative_to(directory.resolve()) and path.is_file()
        b=path.read_bytes();assert len(b)==int(f["Size"]) and digest(b)==f["SHA256"],key
    assert counts.get(IDENT)==1
    hashes={}
    for line in (directory/"Release").read_text().split("SHA256:\n",1)[1].splitlines():
        if not line.startswith(" "):break
        h,size,name=line.split();hashes[name]=(h,int(size))
    for name in ("Packages","Packages.gz","Packages.bz2"):
        data=(directory/name).read_bytes();assert hashes[name]==(digest(data),len(data)),name
    for line in (directory/"SHA256SUMS").read_text().splitlines():
        h,name=line.split(None,1);assert digest((directory/name.strip().lstrip("*")).read_bytes())==h,name
    dep=json.loads((directory/"depictions/batteryguardian/depiction.json").read_text())
    assert dep["class"]=="DepictionTabView" and (directory/"assets/batteryguardian.png").is_file()
    print("Validated",len(counts),"indexed package IDs, all payload SHA-256 digests, compressed indexes, Release and depiction.")
def stage(deb,d):
    # A signed source must go through its existing signing workflow.
    if (d/"InRelease").exists() or (d/"Release.gpg").exists():raise SystemExit("Use the source signing workflow before replacing signed metadata.")
    old=(d/"Packages").read_bytes(); blocks=old.decode().strip().split("\n\n")
    old_entries=[b for b in blocks if fields(b).get("Package")!=IDENT]
    info=subprocess.check_output(["dpkg-deb","-f",deb],text=True).strip()
    f=fields(info);assert f["Package"]==IDENT and f["Version"]=="1.0.0"
    name=f'{IDENT}_{f["Version"]}_{f["Architecture"]}.deb';assert name==deb.name
    target=d/"debs"/name;target.parent.mkdir(exist_ok=True);shutil.copyfile(deb,target)
    b=target.read_bytes();new=info+"\nFilename: ./debs/"+name+"\nSize: "+str(len(b))
    for key,alg in (("MD5sum","md5"),("SHA1","sha1"),("SHA256","sha256"),("SHA512","sha512")):new+=f"\n{key}: {digest(b,alg)}"
    data=("\n\n".join(old_entries+[new])+"\n\n").encode()
    (d/"Packages").write_bytes(data);(d/"Packages.gz").write_bytes(gzip.compress(data,mtime=0));(d/"Packages.bz2").write_bytes(bz2.compress(data))
    previous=(d/"Release").read_text().split("MD5Sum:",1)[0].split("SHA256:",1)[0].rstrip().splitlines()
    head=[("Date: "+email.utils.formatdate(usegmt=True)) if x.startswith("Date:") else x for x in previous]
    for section,alg in (("MD5Sum","md5"),("SHA256","sha256")):
        head.append(section+":")
        for n in ("Packages","Packages.gz","Packages.bz2"):
            content=(d/n).read_bytes();head.append(f" {digest(content,alg)} {len(content):16} {n}")
    (d/"Release").write_text("\n".join(head)+"\n")
    sums=(d/"SHA256SUMS").read_text().splitlines();sums=[s for s in sums if s.split()[-1]!="debs/"+name]
    (d/"SHA256SUMS").write_text("\n".join(sums+[digest(b)+"  debs/"+name])+"\n")
    (d/"assets").mkdir(exist_ok=True);shutil.copyfile(ROOT/"App/Resources/Icon60@3x.png",d/"assets/batteryguardian.png")
    depiction=d/"depictions/batteryguardian";depiction.mkdir(parents=True,exist_ok=True)
    for n in ("index.html","depiction.json"):shutil.copyfile(ROOT/"Packaging"/n,depiction/n)
    index=d/"index.html";html=index.read_text()
    if "depictions/batteryguardian/" not in html:
        html=html.replace("</body>",'<div class="pkg"><h2>BatteryGuardian – Rootless <small>1.0.0</small></h2><p><a href="depictions/batteryguardian/">Battery diagnostics and charging reminders</a></p></div>\n</body>');index.write_text(html)
    check(d)
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("directory",type=pathlib.Path);p.add_argument("--add",type=pathlib.Path);o=p.parse_args()
    if o.add:stage(o.add,o.directory)
    else:check(o.directory)
