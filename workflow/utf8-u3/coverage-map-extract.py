import subprocess, xml.etree.ElementTree as ET, re, collections, sys, os
REPO = '/home/heziode/.paseo/worktrees/2sulhz1d/utf8-u3'
BASE = '43c95630'
FILES = ['enumerations', 'fixed_point', 'floats', 'integers', 'modular', 'strings', 'booleans', 'enumerations-boolean_forms']
def hunks(path):
    out = subprocess.run(['git', '-C', REPO, 'diff', '-U0', f'{BASE}..HEAD', '--', path],
                         capture_output=True, text=True, check=True).stdout
    rng = []
    for m in re.finditer(r'^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@', out, re.M):
        start = int(m.group(1)); cnt = int(m.group(2)) if m.group(2) is not None else 1
        if cnt > 0: rng.append((start, start + cnt - 1))
    return rng
rows = []
totals = collections.Counter()
for f in FILES:
    src = f'libs/cli/src/aclida-cli-types-constrained-{f}.adb'
    rng = hunks(src)
    t = ET.parse(os.path.join(REPO, f'reports/coverage/xml/aclida-cli-types-constrained-{f}.adb.xml')); r = t.getroot()
    ids = {}
    for el in r.iter():
        if 'id' in el.attrib:
            ln = el.find('.//line')
            ids[el.get('id')] = int(ln.get('num')) if ln is not None and ln.get('num') else None
    for m in r.iter('message'):
        if m.get('kind') != 'violation': continue
        sco = m.get('SCO'); msg = m.get('message')
        sid = re.search(r'#(\d+)', sco).group(1)
        kind = sco.split(':')[1].strip() if ':' in sco else '?'
        typ = {'STATEMENT': 'stmt', 'DECISION': 'decision', 'CONDITION': 'mcdc'}.get(kind, kind)
        line = ids.get(sid)
        tag = 'base'
        if line is not None and any(a <= line <= b for a, b in rng): tag = 'U3'
        rows.append((f, str(line), typ, msg, tag))
        totals[(f, tag)] += 1
with open('/tmp/u3-cov-G1/violations.tsv', 'w', encoding='utf-8') as fh:
    fh.write('file\tline\ttype\tmessage\torigin\n')
    for row in rows: fh.write('\t'.join(row) + '\n')
for f in FILES:
    print(f'{f}: U3={totals[(f,"U3")]} base={totals[(f,"base")]} total={totals[(f,"U3")]+totals[(f,"base")]}')
print('rows', len(rows))
