import re,glob,sys,os,json
sites=[]
pat=re.compile(r'\b(Tr_Text_Plural|Tr_Text|Tr_Template_ST|Tr_Template|Tr_Plural|Localized_Message|Tr)\b\s*\(')
files=sorted(glob.glob('aclida-cli-*.adb')+glob.glob('aclida-cli-*.ads'))
skip={'aclida-cli-i18n-call_sites.adb','aclida-cli-i18n-call_sites.ads'}
for f in files:
    if f in skip: continue
    src=open(f).read()
    lines=src.split("\n")
    for m in pat.finditer(src):
        # skip declarations / comments
        ls=src.rfind("\n",0,m.start())+1
        le=src.find("\n",m.start())
        line=src[ls:le]
        if line.strip().startswith("--"): continue
        if re.search(r'^\s*(function|procedure)\b',line): continue
        # skip if preceded by 'Aclida.CLI.I18n.Call_Sites.' fine; skip definitions "function Tr"
        lineno=src.count("\n",0,m.start())+1
        # capture call text up to balanced paren
        i=m.end(); depth=1
        while i<len(src) and depth>0:
            c=src[i]
            if c=='(': depth+=1
            elif c==')': depth-=1
            elif c=='"':
                i+=1
                while i<len(src) and src[i]!='"': i+=1
            i+=1
        call=src[m.start():i]
        pm=re.search(r'Params\s*=>\s*(\[.*?\])\s*,\s*Default',call,re.S)
        if not pm:
            pm=re.search(r'Params\s*=>\s*(\[.*?\])',call,re.S)
        params=re.sub(r'\s+',' ',pm.group(1)) if pm else None
        if params is None:
            # Tr (Msgid, Ctxt) or positional
            params='-'
        mid=re.search(r'Msgid\s*=>\s*("(?:[^"]|"")*")',call) or re.search(r'\(\s*("(?:[^"]|"")*")',call)
        sites.append((f,lineno,m.group(1),params,(mid.group(1) if mid else '(composed)')))
print(len(sites))
json.dump(sites,open('/tmp/t311s-sites.json','w'))
