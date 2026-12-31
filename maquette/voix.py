#!/usr/bin/env python3
"""Prépare les enregistrements : python3 voix.py DOSSIER  -> voix.json
Fichiers attendus : P01.m4a, J01.mp3, C0.wav... (tout format lu par ffmpeg). Coupe les silences, égalise le volume, vérifie la durée (moins de 8 s)."""
import sys,json,base64,subprocess,tempfile,pathlib,re
from voix_messages import IDS
src=pathlib.Path(sys.argv[1]); out={}; err=[]
with tempfile.TemporaryDirectory() as t:
    for f in sorted(src.iterdir()):
        k=f.stem.strip().upper()
        if k not in IDS: err.append(f"{f.name} : numéro inconnu, ignoré"); continue
        if k in out: err.append(f"{f.name} : {k} existe déjà, ignoré"); continue
        m=pathlib.Path(t)/(k+'.mp3'); sil="silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.03"
        w=pathlib.Path(t)/(k+'.wav'); o=dict(capture_output=True,text=True,stdin=subprocess.DEVNULL,timeout=60)
        p=subprocess.run(['ffmpeg','-v','error','-y','-i',str(f),'-vn','-ac','1','-ar','24000','-af',f"{sil},areverse",str(w)],**o) # deux passes : ffmpeg se bloque si tout est enchaîné
        if p.returncode==0: p=subprocess.run(['ffmpeg','-v','error','-y','-i',str(w),'-af',f"{sil},areverse",str(w)+'2.wav'],**o)
        if p.returncode==0: p=subprocess.run(['ffmpeg','-v','error','-y','-i',str(w)+'2.wav','-af','loudnorm=I=-18:TP=-2','-ar','24000','-b:a','48k',str(m)],**o)
        d=subprocess.run(['ffmpeg','-i',str(m),'-f','null','-'],**o).stderr if p.returncode==0 else ''
        x=re.findall(r'time=(\d+):(\d+):([\d.]+)',d); s=int(x[-1][1])*60+float(x[-1][2]) if x else 0
        if s<.15: err.append(f"{f.name} : vide ou illisible"); continue
        if s>8.05: err.append(f"{k} : {s:.1f} s, trop long (8 s au plus)")
        out[k]=base64.b64encode(m.read_bytes()).decode()
json.dump(out,open('voix.json','w'))
print(len(out),'enregistrements sur',len(IDS)); print('\n'.join(err)); print('Manquent :',' '.join(k for k in IDS if k not in out) or 'aucun')
