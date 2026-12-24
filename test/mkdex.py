"""시험용 최소 dex: 난독화된 Iap2Service 꼴. codes: opcode 단위 목록"""
import struct,sys
def uleb(n):
    o=b''
    while True:
        b=n&127; n>>=7
        o+=bytes([b|(128 if n else 0)])
        if not n: return o
def build(classes):
    S,T,P,F,M=set(),set(),set(),set(),set()
    for n,sup,fs,ms in classes:
        T|={n,sup}
        for x,t,st in fs: F.add((n,t,x)); T.add(t); S.add(x)
        for x,ps,r,st,code,strs in ms:
            M.add((n,(r,ps),x)); P.add((r,ps)); T|={r,*ps}; S|={x,*strs,*[v[1] for v in code if isinstance(v,tuple) and v[0]=='s']}
    sh=lambda t:'L' if t[0] in'L[' else t
    for r,ps in P: S.add(sh(r)+''.join(map(sh,ps)))
    S|=T; S=sorted(S); si=S.index; T=sorted(T,key=si); ti=T.index
    P=sorted(P,key=lambda p:(ti(p[0]),[ti(x) for x in p[1]])); pi=P.index
    F=sorted(F,key=lambda f:(ti(f[0]),si(f[2]),ti(f[1]))); M=sorted(M,key=lambda m:(ti(m[0]),si(m[2]),pi(m[1])))
    o=0x70; so=o;o+=4*len(S);to=o;o+=4*len(T);po=o;o+=12*len(P);fo=o;o+=8*len(F);mo=o;o+=8*len(M);co=o;o+=32*len(classes)
    data=bytearray(); D=o
    def put(b,al=1):
        while (D+len(data))%al: data.append(0)
        a=D+len(data); data.extend(b); return a
    sa=[put(uleb(len(s))+s.encode()+b'\0') for s in S]
    pl=[put(struct.pack('<I',len(p[1]))+b''.join(struct.pack('<H',ti(t)) for t in p[1]),4) if p[1] else 0 for p in P]
    cd=[]
    for n,sup,fs,ms in classes:
        fl=sorted((F.index((n,t,x)),st) for x,t,st in fs)
        groups=[[f for f in fl if f[1]],[f for f in fl if not f[1]]]
        ml=[]
        for x,ps,r,st,code,strs in ms:
            u=[]
            for s in strs: u+=[0x001a,si(s)]
            for v in code:
                if not isinstance(v,tuple): u.append(v)
                elif v[0]=='s': u+=[0x001a,si(v[1])]
                else: u+=[0x0060 if v[0]=='get' else 0x0067,F.index((v[1],'I',v[2]))]
            a=put(struct.pack('<HHHHII',8,1,0,0,0,len(u))+b''.join(struct.pack('<H',v) for v in u),4)
            ml.append((M.index((n,(r,ps),x)),(8 if st else 0)|(2 if x in'BCD' else 0),a))
        dm=sorted(m for m in ml if m[1]); vm=sorted(m for m in ml if not m[1])
        b=uleb(len(groups[0]))+uleb(len(groups[1]))+uleb(len(dm))+uleb(len(vm))
        for g in groups:
            l=0
            for i,st in g: b+=uleb(i-l)+uleb(8 if st else 1); l=i
        for g in(dm,vm):
            l=0
            for i,ac,a in g: b+=uleb(i-l)+uleb(ac)+uleb(a); l=i
        cd.append(put(b))
    h=bytearray(0x70); h[:8]=b'dex\n035\0'
    struct.pack_into('<II',h,0x20,D+len(data),0x70); struct.pack_into('<I',h,0x28,0x12345678)
    for i,(c,a) in enumerate([(len(S),so),(len(T),to),(len(P),po),(len(F),fo),(len(M),mo),(len(classes),co),(len(data),D)]): struct.pack_into('<II',h,0x38+8*i,c,a)
    b=bytes(h)+b''.join(struct.pack('<I',a) for a in sa)+b''.join(struct.pack('<I',si(t)) for t in T)
    b+=b''.join(struct.pack('<III',si(sh(p[0])+''.join(map(sh,p[1]))),ti(p[0]),a) for p,a in zip(P,pl))
    b+=b''.join(struct.pack('<HHI',ti(f[0]),ti(f[1]),si(f[2])) for f in F)+b''.join(struct.pack('<HHI',ti(m[0]),pi(m[1]),si(m[2])) for m in M)
    b+=b''.join(struct.pack('<8I',ti(c[0]),1,ti(c[1]),0,0xffffffff,0,a,0) for c,a in zip(classes,cd))
    return b+bytes(data)
def sig(code):
    s=0xcbf29ce484222325
    for u in code: s=((s^(u&255))*0x100000001b3)&(2**64-1)
    return '%016x'%s
CONNECT=[0x0012,0x0112,0x000e]; DISCONNECT=[0x0012,0x000e]   # const/4 …, return-void (한 단위 명령만)
def iap2(variant):
    svc='Lcom/tcc/iap2server/Iap2Service;'; I,V,St='I','V','Ljava/lang/String;'
    con=[0x0012]*5+[0x000e] if variant=='nosig' else CONNECT
    ms=[('onCreate',(),V,0,[0x0e],[]),('onDestroy',(),V,0,[0x0e],[]),('onBind',('Landroid/content/Intent;',),'Landroid/os/IBinder;',0,[0x0012,0x0011],[]),
        ('isConnected',(),'Z',1,[0x0012,0x000f],[]),('aE',(),I,1,[0x0012,0x000f],[]),
        ('f',(St,),V,0,[0x0e],['Something wrong with onStart() mConnectionManager is null']),('g',(St,),V,0,[0x0e],['other']),
        ('B',(I,),V,0,con,[]),('C',(I,),V,0,DISCONNECT,[]),('D',(I,),V,0,[0x0012]*3+[0x0e],[])]
    if variant=='twin': ms.append(('E',(I,),V,0,CONNECT,[]))
    init=[]
    if variant.startswith('tbt'):   # 길안내 스위치: 속성을 넣는 필드와 로그가 출력하는 필드
        mn,rg,lg={'tbt':('j','u','u'),'tbt2':('k','aZ','aZ'),'tbt3':('k','q','q'),'tbtbad':('k','u','q')}[variant]; C='Lcom/tcc/iap2server/c;'
        init=[(C,'Ljava/lang/Object;',[(x,I,1) for x in sorted({rg,'q','u'} if variant!='tbt2' else {rg,'q'})],[(mn,(),V,0,[('s','persist.sys.iap2.eaprotocol'),('s','persist.sys.iap2.vehicleinfo'),('put',C,'q'),
            ('s','persist.sys.iap2.route'),('get',C,rg),('put',C,rg),('s','x iAP2UsedRouteGuidance['),('get',C,lg),0x0e],[]),('w',(),V,0,[0x0e],[])])]
    return build(init+[(svc,'Landroid/app/Service;',[('cS','J',1),('mLock','Ljava/lang/Object;',1)],ms),
      ('Lcom/tcc/iap2server/f;','Landroid/content/BroadcastReceiver;',[('bX',svc,0)],[('onReceive',('Landroid/content/Context;','Landroid/content/Intent;'),V,0,[0x0e],['android.hardware.usb.action.CARPLAY_DEVICE_ATTACHED'])])])
if __name__=='__main__':
    if sys.argv[1]=='sigs': print(sig(CONNECT),sig(DISCONNECT))
    else:
        x=iap2(sys.argv[1])
        if sys.argv[1].startswith('tbt'): x=b'dey\n036\0'+struct.pack('<8I',40,len(x),0,0,0,0,0,0)+x   # 차의 odex처럼
        open(sys.argv[2],'wb').write(x)
