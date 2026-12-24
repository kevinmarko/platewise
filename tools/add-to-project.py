#!/usr/bin/env python3
"""Add new .swift files to Platewise.xcodeproj without XcodeGen.

Each file joins the group and the target of an existing file in the same folder,
so it only works for folders that already have one. Safe to run again.
"""
import hashlib, pathlib, re, subprocess

root = pathlib.Path(__file__).resolve().parent.parent
project = root / 'Platewise.xcodeproj/project.pbxproj'
text = project.read_text()

def new_id(kind, path):
    return hashlib.md5(f'{kind}:{path}'.encode()).hexdigest().upper()[:24]

def references():
    return {m.group(2): m.group(1) for m in re.finditer(r'\t\t(\w{24}) /\* [^*]+ \*/ = \{isa = PBXFileReference;[^}]*?path = "?([^";]+)"?;', text)}

files = subprocess.check_output(['git', 'ls-files', '-co', '--exclude-standard', 'App', 'Watch', 'Widgets', 'Shared', 'UITests'], cwd=root, text=True).split()
files = sorted(f for f in files if f.endswith('.swift'))
for path in files:
    name = pathlib.Path(path).name
    refs = references()
    if name in refs:
        continue
    folder = str(pathlib.Path(path).parent)
    sibling = next((pathlib.Path(f).name for f in files if str(pathlib.Path(f).parent) == folder and pathlib.Path(f).name in refs), None)
    assert sibling, f'no file from {folder} is in the project yet: add {path} in Xcode'
    old_ref = refs[sibling]
    file_ref, build_file = new_id('ref', path), new_id('build', path)

    text = text.replace('/* End PBXFileReference section */',
        f'\t\t{file_ref} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {name}; sourceTree = "<group>"; }};\n/* End PBXFileReference section */')
    text = text.replace(f'\t\t\t\t{old_ref} /* {sibling} */,\n', f'\t\t\t\t{old_ref} /* {sibling} */,\n\t\t\t\t{file_ref} /* {name} */,\n')
    builds = re.findall(rf'\t\t(\w{{24}}) /\* {re.escape(sibling)} in Sources \*/ = \{{isa = PBXBuildFile; fileRef = {old_ref} ', text)
    for i, old_build in enumerate(builds):
        this = build_file if i == 0 else new_id(f'build{i}', path)
        text = text.replace('/* End PBXBuildFile section */',
            f'\t\t{this} /* {name} in Sources */ = {{isa = PBXBuildFile; fileRef = {file_ref} /* {name} */; }};\n/* End PBXBuildFile section */')
        line = f'\t\t\t\t{old_build} /* {sibling} in Sources */,\n'
        assert line in text, line
        text = text.replace(line, line + f'\t\t\t\t{this} /* {name} in Sources */,\n')
    print(f'added {path} to {len(builds)} target(s)')

project.write_text(text)
