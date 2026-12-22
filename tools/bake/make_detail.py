import numpy as np, cv2
rng=np.random.default_rng(7); S=512
def tn(n,ay=1):
    g=rng.random((max(2,n//ay),n)).astype(np.float32); g=np.pad(g,2,mode='wrap')
    h,w=g.shape; k=S/n; 
    big=cv2.resize(g,(int(round(w*S/n)),int(round(h*S/max(2,n//ay)))),interpolation=cv2.INTER_CUBIC)
    ox=int(round(2*S/n)); oy=int(round(2*S/max(2,n//ay)))
    return big[oy:oy+S,ox:ox+S]
def nz(a): a=a-a.min(); return a/a.max()
def bal(a): # centré à 0.5
    a=a-a.mean(); return np.clip(0.5+a/(a.std()*5),0,1)
# R : coups de pinceau
r=tn(6)*1.0+tn(12,3)*0.8+tn(32,8)*0.5+tn(48,1)*0.18+np.rot90(tn(24,6))*0.35
R=bal(r)
# G : planches verticales (u = le long de la planche)
y=np.arange(S)/S; pl=6
row=np.floor(y*pl).astype(int); f=y*pl-row
shade=np.array([.62,.75,.55,.7,.82,.6])[row][:,None]
grain=np.zeros((S,S),np.float32)
base=cv2.resize(np.pad(rng.random((128,4)),((0,0),(1,1)),mode='wrap').astype(np.float32),(S*6//4,S),interpolation=cv2.INTER_CUBIC)[:,S//4:S//4+S]
grain=bal(base+tn(64,1)*0.0)
G=np.clip(shade+(grain-.5)*0.5,0,1); G*= (1-0.7*np.exp(-(np.minimum(f,1-f)*S/pl/2.2)**2))[:,None]
# B : béton / usure
b=tn(5)*1.0+tn(11)*0.7+tn(23)*0.5+tn(47)*0.35+tn(128)*0.25
B=bal(b)
img=(np.dstack([B,G,R])*255).astype(np.uint8)
cv2.imwrite('assets/bake/detail.png',img); print(R.mean(),G.mean(),B.mean(),np.percentile(B,[5,50,75,90,97]))
