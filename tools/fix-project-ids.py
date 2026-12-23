"""XcodeGen on Linux leaves placeholder ids for config files; give them real ones."""
import re, hashlib, pathlib
p = pathlib.Path(__file__).parent.parent / 'Platewise.xcodeproj/project.pbxproj'
s = p.read_text()
for t in set(re.findall(r'TEMP_[A-Za-z0-9_-]+', s)):
    s = s.replace('"' + t + '"', t).replace(t, hashlib.md5(t.encode()).hexdigest().upper()[:24])
p.write_text(s)
