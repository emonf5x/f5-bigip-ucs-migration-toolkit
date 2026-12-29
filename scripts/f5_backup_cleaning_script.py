import re

p = "config/bigip_base.conf"
s = open(p).read()

def end_of_block(s, i):
    j = s.index("{", i)
    d = 0
    for k in range(j, len(s)):
        if s[k] == "{":
            d += 1
        elif s[k] == "}":
            d -= 1
            if d == 0:
                return k + 1
    raise SystemExit("unbalanced braces")

# 1. remove all top-level trunk objects
while True:
    m = re.search(r"^net trunk [^\n]*\{", s, re.M)
    if not m:
        break
    e = end_of_block(s, m.start())
    s = s[:m.start()] + s[e:].lstrip("\n")

# 2. inside net vlan and net stp, remove interfaces { } and trunks { } blocks
def strip_inner(s, header):
    hp = re.compile(header, re.M)
    ip = re.compile(r"^[ \t]+(?:interfaces|trunks) \{", re.M)
    pos = 0
    while True:
        m = hp.search(s, pos)
        if not m:
            break
        end = end_of_block(s, m.start())
        block = s[m.start():end]
        im = ip.search(block)
        while im:
            ie = end_of_block(block, im.start())
            block = block[:im.start()] + block[ie:].lstrip("\n")
            im = ip.search(block)
        s = s[:m.start()] + block + s[end:]
        pos = m.start() + len(block)
    return s

s = strip_inner(s, r"^net vlan [^\n]*\{")
s = strip_inner(s, r"^net stp [^\n]*\{")

# 3. remove any empty trunks/interfaces blocks left behind
s = re.sub(r"^[ \t]+(?:trunks|interfaces) \{\s*\}\n", "", s, flags=re.M)

open(p, "w").write(s)
print("braces:", s.count("{"), s.count("}"))
if s.count("{") != s.count("}"):
    raise SystemExit("ERROR: braces unbalanced, do not use this file")