"""Costume meshes and painted furniture. Keep original rigid nodes, in metres, Z up."""
from rig_base import *
from math import tau,cos,sin,sqrt
def rep(name,color,strength=None,metal=None):
    m=bpy.data.materials.get(name)
    if not m:raise KeyError(name)
    a=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED').inputs
    a['Base Color'].default_value=srgb(color)+(1,)
    if strength!=None:
        a['Emission Color'].default_value=srgb(color)+(1,)
        a['Emission Strength'].default_value=strength
    if metal!=None:
        a['Roughness'].default_value=.38
        a['Metallic'].default_value=metal
    return m

def clear(p):
    p.bm.clear()
    p.jl=p.bm.verts.layers.float.get('jit') or p.bm.verts.layers.float.new('jit')
    p.mats=[]
    p.jit=.0007
    return p
def dress(name):
    P={part.name:part for part in PARTS}
    gold=mat('Antique','CE9852',rough=.43)
    rep('Antique','CE9852',metal=.48)
    bone=mat('Tusk','EDDBBA')
    slate=mat('Lampblack','252130')
    coal=mat('Nose','100F1B')
    ember=mat('Nectar','FF8737',1.75)
    wine=mat('Wine','8A3440')
    leaf=mat('Olive','738168')
    ice=mat('Raindrop','90D4FF',.92)
    def seam(p,path,width,m=gold):
        p.loft(path,[width]*len(path),m,4,j=0)
    def flounce(p,z1,z2,r1,r2,m,x=0,y=0,a=.55,b=2*pi+.55,pleats=14,rag=.029,slant=.0):
        steps=pleats*2
        rows=[]
        for i in range(4):
            row=[]
            t=i/3
            for k in range(steps+1):
                u=lerp(a,b,k/steps)
                r=lerp(r1,r2,t)*(1+.045*cos(4*u))-(k%2)*(.005+.02*t)
                row.append(V(x+r*cos(u),y+r*sin(u)*.89,lerp(z1,z2,t)+t*t*(slant*sin(u)+rag*(sin(5*u)+(k%2)*1.21))))
            rows.append(row)
        p.rings(rows,m,closed=False,tri=True,j=.002)
        return rows
    def rosette(p,c,r,m):
        for k in range(4):
            u=pi*k/2
            p.cone(c,Vector(c)+V(r*cos(u)*.74,-.002,r*sin(u)),r*.32,m,j=0)
    if name=='fire01':
        p=clear(P['Cloak'])
        # Paired pleated wings, with separate pointed tails, chevrons and an inlaid, angular ocellus.
        russet=mat('Garnet','994431')
        ochre=mat('Hearth','D4743D')
        ven=mat('Bark','563036')
        sable=mat('Velvet','372635')
        for side in [-1,1]:
            def at(u,t,offset=0):
                width=interp([(0,.088),(.18,.187),(.65,.368),(1,.343)],t)
                z=1.105-t*.915-.125*(t**5)*(1-abs(u-.68)*2)
                return V(side*(.021+.039*t+(u-.11)*width),.057+.307*t+width*(.35*sin(pi*u)-.405*u)+offset,z)
            for k in range(8):
                a=k/8;b=(k+1)/8
                rows=[]
                for i,t in enumerate([0,.16,.38,.54,.7,.785,.82,.88,.92,1]):
                    line=[]
                    for j,u in enumerate([a,(a+b)/2,b]):
                        v=at(u,t+(.042 if j==1 else -.018)*t**5+.043*sin(pi*u)*sin(pi*t))
                        if j==1:v.y+=.009
                        line.append(v)
                    rows.append(line)
                p.rings(rows,sable,closed=False,fm=lambda i,j:[sable,sable,ven if k%2 else sable,ven,sable,russet,ochre,russet,ochre if k%3 else russet][i],tri=True)
                seam(p,[row[0] for row in rows],.002,ven)
            for r,m,depth in [(1.15,russet,.021),(.94,mat('Ocellus','DCA869'),.028),(.68,sable,.035)]:
                border=[]
                for u,t in [(0,-.185),(.358,-.018),(.231,.087),(0,.137),(-.26,.07),(-.32,-.017)]:
                    border.append(at(.48+u*r,.579+t*r,depth))
                p.rings([border,[at(.48,.58,depth+.005)]],m,j=0)
            # Serrated antenna comb and layered neck feathers
            h=P['Head']
            for i in range(10):
                a=i/10
                x=side*(.033+.095*a)
                h.cone((x,.043*a,1.27+.185*a),(x+side*.049,.048*a+.014,1.326+.147*a),.012,sable,4,j=0)
            seam(h,[V(.033*side,0,1.27),V(.133*side,.044,1.459)],.006)
            for k in range(6):
                u=k*.44
                v=V(side*cos(u),sin(u),0)
                P['Collar'].loft([v*.071+V(0,0,1.135),v*.143+V(0,0,1.101),v*.215+V(0,0,.973-.02*cos(u*5))],[.04,.045,0],bone,4)
        rep('MothBlack','242032');rep('FurCream','AB9177')
    elif name=='poison01':
        moss=mat('Reed','525A46')
        linen=mat('Linen','6C827F')
        lace=mat('Lace','B1B6A6')
        rep('PlumCloth','505747');rep('PlumDark','333542')
        rep('MouthLipPlum','37353B');rep('MouthRibYellowGreen','BED334',.48)
        s=clear(P['Skirt'])
        s.lathe([(.03,.278),(.17,.322),(.68,.145),(.78,.104)],slate,14)
        for i,(a,b,c,d) in enumerate([(.59,.028,.245,.44),(.72,.218,.186,.426),(.78,.412,.13,.35),(.79,.6,.115,.283)]):
            flounce(s,a,b,c,d,[slate,moss,leaf,moss][i],rag=.018,slant=.023)
        for i in range(5):
            mo=P['Mouth_'+str(i+1)]
            for v in mo.bm.verts:
                v.co.z=mo.pivot.z+(v.co.z-mo.pivot.z)*.32
                v.co.x*=.974
                v.co.y*=.946
            # Pointed layers draped over the five apertures.
            a=math.atan2(mo.pivot.y,mo.pivot.x)
            axis=V(cos(a),sin(a),0)
            tangent=V(-sin(a),cos(a),0)
            origin=mo.pivot
            patch=[]
            for z,d,w in [(.137,-.086,.101),(.074,.007,.122),(.038,.049,.124)]:
                patch.append([origin+tangent*t*w+axis*(d-.042*t*t)+V(0,0,z-.041*t*t) for t in [-1,-.6,0,.6,1]])
            s.rings(patch,moss,closed=False,tri=True)
            seam(s,patch[-1],.004,leaf)
        h=P['Head']
        # stooped veil: pointed crown removed, lace follows the front opening
        for v in h.bm.verts:
            if v.co.z>1.074:
                v.co.y-=.51*(v.co.z-1.074)
                v.co.z=1.074+.418*(v.co.z-1.074)
        q=[]
        for k,(z,r,y) in enumerate([(1.181,.053,-.03),(1.142,.134,-.03),(1.044,.176,.017),(.883,.241,.047),(.641,.302,.068)]):
            row=[]
            for j in range(27):
                a=-1+ (pi+2)*j/26
                row.append(V(r*cos(a),y+r*sin(a)+k*.006*(j%2),z+.029*sin(j*2.9)*k/4-(.116*sin(a) if k==4 else 0)))
            q.append(row)
        q.insert(0,[V(0,-.1,1.194)])
        h.rings(q,linen,closed=False,tri=True,j=.002)
        rim=[row[0] for row in reversed(q)]+[row[-1] for row in q[1:]]
        seam(h,rim,.009,lace)
        seam(h,q[-1],.009,lace)
        for j in range(1,26,2):
            c=q[-1][j]
            h.loft([c,c-V(0,0,.024),c-V(0,0,.071 if j%4==1 else .046)],[.013,.018,.0],lace,4)
            if j in [5,13,21]:seam(h,[r[j] for r in q[2:]],.004,lace)
        for j in [8,13,18]:
            a=q[4][j]
            rosette(h,a+V(0,.014,.0),.053,lace)
        for i in range(35):
            v,t=poly_at(rim,(i+.5)/35)
            h.torus(v,.013,.003,lace,'Y',6,3,j=0)
        for arm in [P['ArmL'],P['ArmR']]:
            sign=1 if arm.name=='ArmL' else -1
            arm.loft([(.117*sign,-.04,.89),(.185*sign,-.166,.774),(.162*sign,-.18,.809)],[.059,.065,.049],moss,7)
        rep('PaleSkin','C3BEAA')
    elif name=='water01':
        navy=mat('Oilskin','25476B')
        lapel=mat('Cape','437699')
        rep('DrownedTeal','284E70')
        rep('DrownedTealDark','162B49');rep('TentacleBlue','6EA7D6',.23)
        rep('JellyBell','67AFDF',.19)
        rep('PaleFace','172234')
        body=P['Body']
        flounce(body,.875,.17,.129,.251,navy,a=-1.28,b=4.54,rag=.058)
        flounce(body,.91,.674,.083,.227,lapel,a=-1.37,b=4.45,rag=.029)
        for j in range(5):body.ico((.037,-.124-.015*j,.68-.088*j),.011,gold)
        h=P['Head']
        h.lathe([(.878,.104,.117),(.94,.132,.128), (1.063,.134,.13),(1.147,.018,.067,.029)],navy,8,tri=True)
        h.ico((0,-.119,.99),(.093,.056,.089),coal,1)
        for i in [-1,1]:
            seam(h,[V(i*.094,-.105,.907),V(i*.093,-.13,1.039),V(0,-.158,1.108)],.011,lapel)
        bell=P['Bell']
        for k in range(9):
            a=k*tau/9
            end=V(.207*cos(a),.207*sin(a),.978-.049*sin(a))
            seam(bell,[V(0,.055,1.215),V(.143*cos(a),.14*sin(a)+.034,1.151-.031*sin(a)),end],.0034,ice)
            b=end-V(0,0,.075+.125*(.5+.5*sin(k*8)))
            seam(bell,[end,b],.0025,ice)
            bell.ico(b,(.009,.009,.023),ice)
    elif name=='elec01':
        rep('TinBlueSilver','718FAC',metal=.45);rep('TinDark','36536A',metal=.57)
        rep('FilamentBulb','9CEDFF',2.0);rep('CopperCoil','DF9A4C',metal=.51)
        rep('NosePink','45302A')
        body=P['Body']
        flounce(body,.37,.175,.116,.197,mat('Oxford','273A50'),a=-1.05,b=4.19,rag=.011)
        for sign in [-1,1]:
            seam(body,[(.125*sign,-.078,.472),(.042*sign,-.147,.312),(.114*sign,-.144,.186)],.009)
            e=P['EarL' if sign==1 else 'EarR']
            pt=max((v.co for v in e.bm.verts),key=lambda x:x.z)
            e.loft([pt,pt+V(sign*.02,0,.062),pt+V(sign*.078,.02,.098)],[.024,.047,0],bone,5)
            P['Head'].loft([V(sign*.028,-.134,.51),V(sign*.098,-.112,.58),V(sign*.091,-.1,.699)],[.014,.03,.015],bone,5)
            a=P['ArmL' if sign==1 else 'ArmR']
            a.ico((sign*.153,-.001,.427),(.062,.072,.062),gold,2)
        steel=rep('TinBlueSilver','536C8B',metal=.35)
        iron=rep('TinDark','26384B',metal=.47)
        ivory=mat('Faience','CED2D1')
        light=rep('FilamentBulb','79BEFF',1.58)
        head=clear(P['Head'])
        head.lathe([(.477,.057,.052),(.547,.063,.069),(.598,.05,.052)],iron,7)
        head.torus((0,0,.519),.068,.006,gold,segs=8)
        head.lathe([(.549,.018,.019,-.153),(.592,.055,.071,-.086),(.643,.106,.105,-.022),(.706,.116,.11,-.002),(.753,.066,.07,.001)],steel,7,tri=True)
        head.lathe([(.536,.013,.016,-.172),(.603,.061,.04,-.137),(.674,.11,.048,-.087),(.728,.084,.039,-.049),(.764,.025,.021,-.032)],ivory,6,tri=True)
        head.ico((0,-.182,.558),(.017,.012,.011),iron)
        for k in [-1,1]:
            head.ico((k*.063,-.131,.662),(.036,.013,.019),iron,2,rot=(0,-k*.64,0))
            head.ico((k*.058,-.143,.66),(.026,.006,.011),light,1,rot=(0,-k*.64,0))
            head.ico((k*.067,-.011,.746),(.044,.049,.032),gold,1)
            head.bar((k*.064,-.005,.731),(k*.064,-.005,.792),.029,iron,7)
            ear=P['EarL' if k>0 else 'EarR']
            for v in ear.bm.verts:
                v.co.z=.77+(v.co.z-.735)*1.16
                v.co.x+=k*(v.co.z-.77)*.19
            a=P['ArmL' if k>0 else 'ArmR']
            a.loft([(k*.23,-.064,.268),(k*.232,-.094,.205),(k*.225,-.11,.138)],[.023,.036,.019],iron,6)
            a.bar((k*.218,-.118,.137),(k*.218,-.119,.16),.029,gold,7)
            for j in range(3):
                a.loft([(k*(.208+.013*j),-.108,.142),(k*(.208+.017*j),-.147,.113),(k*(.205+.016*j),-.165,.093+.006*j)],[.007,.006,0],ivory,5)
            leg=P['LegL' if k>0 else 'LegR']
            leg.ico((k*.099,-.026,.13),(.046,.043,.047),gold,1)
            leg.box((k*.098,-.109,.047),(.093,.095,.049),iron)
            a.torus((k*.194,-.005,.427),.05,.009,iron,'X',10)
        for part in PARTS:
            if part.name in ['Head','EarL','EarR']:continue
            for v in part.bm.verts:
                v.co.x*=.883
                if part.name!='Key':v.co.y*=.844
                else:v.co.x*=1.63;v.co.z=.34+(v.co.z-.34)*1.42
        body.bar((0,.079,.34),(0,.163,.34),.029,iron,8)
        rosette(body,V(0,-.134,.409),.047,ice)
    elif name in ['crawler','spitter','roller']:
        rep('InkBlack','2C2232')
        h=P['Head']
        for i,p in enumerate([p for p in PARTS if p.name.startswith('Leg_')]):
            knee=max((v.co for v in p.bm.verts),key=lambda v:v.z).copy()
            p.ico(knee,.024,gold,1)
            p.loft([p.pivot,p.pivot.lerp(knee,.72),knee],[.023,.039,.012],wine if name=='crawler' else slate,5)
        if name=='crawler':
            rep('DullRedStripe','E05333')
            rep('InkPlate','602731')
            b=P['Body']
            for j in range(3):
                y=-.1+.115*j
                b.ico((0,y,.303-.015*j),(.151-.017*j,.11,.064),wine,1)
                seam(b,[(-.114,y,.314),(0,y+.055,.364-.015*j),(.114,y,.314)],.007)
            b.loft([(0,.245,.248),(0,.36,.389),(0,.335,.515),(0,.27,.54)],[.055,.042,.022,0],wine,5)
            for s in [-1,1]:
                P['Jaw'].loft([(.059*s,-.324,.2),(.104*s,-.386,.164),(.04*s,-.475,.097)],[.023,.034,0],bone,4)
        elif name=='spitter':
            rep('SicklyGreenMark','ADCE48',.34)
            a=P['Abdomen']
            a.ico((0,.216,.412),(.187,.205,.188),mat('Ichor','85B637',.23),2)
            for k in range(8):
                w=k*tau/8
                v=V(cos(w),sin(w),0)
                a.loft([V(0,.21,.595),V(0,.21,.555)+v*.132,V(0,.21,.446)+v*.202,V(0,.21,.385)+v*.189],[.046,.057,.036,0],bone,5)
        else:
            rep('ShellDarkBronze','90603A',metal=.45)
            rep('ShellBronzeEdge','CA8F58',metal=.56)
            for s in [-1,1]:
                sh=P['Shell']
                sh.torus((.274*s,0,.3),.094,.013,gold,'X',12)
                sh.ico((.274*s,0,.3),(.031,.077,.077),slate,2)
                for j in range(8):
                    w=tau*j/8
                    sh.ico((.214*s,.192*cos(w),.3+.192*sin(w)),.023,gold,1)
        origin={'roller':V(0,-.291,.154),'crawler':V(0,-.277,.249),'spitter':V(0,-.259,.336)}[name]
        h.loft([origin+V(0,-.065,-.082),origin+V(0,-.029,0),origin+V(0,.045,.064)],[.013,.079,.093],bone,6)
        for s in [-1,1]:
            for j in range(2 if name=='crawler' else 1):
                x=origin+V(.043*s,-.086+.021*j,.007+.039*j)
                h.ico(x,(.024,.014,.028),coal,1)
                h.ico(x+V(0,-.013,.003),.014,ember if name!='spitter' else mat('Pear','BDFF4D',2))
    elif name=='lamplighter':
        rep('CoatInk','69253A');rep('CoatPatch','923B44')
        rep('HatBlack','30222F')
        h=P['Head']
        h.lathe([(1.012,.007,.02,-.272),(1.115,.069,.049,-.206),(1.165,.088,.047,-.18)],bone,7,tri=True)
        for s in [-1,1]:
            h.ico((.034*s,-.245,1.116),(.019,.01,.03),coal,1,rot=(0,.53*s,0))
            h.ico((.035*s,-.253,1.116),.006,ember)
            t=V(s*.049,-.107,1.266)
            h.loft([t,t+V(s*.05,.023,.13),t+V(s*.114,.049,.208),t+V(s*.15,.072,.251 if s>0 else .16)],[.022,.041,.033,0],bone,5)
            seam(h,[t,t+V(s*.057,0,.14),t+V(s*.106,.034,.196)],.012,wine)
            seam(P['Body'],[(s*.121,-.116,1.02),(s*.072,-.144,.939),(s*.094,-.132,.9),(.005*s,-.13,.762)],.008)
        rosette(P['Body'],(.094,-.147,.938),.036,gold)
        for k in range(4):P['Body'].ico((.009,-.127,.62+.045*k),.01,gold)
    elif name=='globe':
        rep('BlanketPaleBlue','D9893A',.26)
        for k in range(12):
            a=k*tau/12
            P['Base'].ico((.246*cos(a),.246*sin(a),.117),(.015,.015,.036),gold)
        P['Base'].torus((0,0,.226),.252,.006,ember,segs=28)
        for j in range(22):
            a=j*2.4
            P['Glass'].ico((.156*cos(a),.156*sin(a),.51+.183*sin(2*a)),.0055,ice)
    else:
        p=PARTS[0]
        if name=='prop_bed':
            rep('BlanketDullBlue','B97739');rep('SheetGrey','777893')
            # hand sewn stuffed hare
            o=V(.013,.19,.43)
            p.ico(o,(.085,.074,.122),bone,2)
            p.ico(o+V(0,-.015,.131),(.093,.08,.086),bone,2)
            for s in [-1,1]:
                p.ico(o+V(.04*s,-.084,.143),.009,coal)
                p.loft([o+V(.05*s,0,.19),o+V(.099*s,.01,.215),o+V(.134*s,0,.109)],[.018,.026,.015],bone)
                p.ico(o+V(.058*s,-.069,-.049),(.033,.055,.03),bone)
        if name=='prop_wardrobe':
            rep('WardrobeWood','65404A');rep('WardrobePanel','75505A')
            for s in [-1,1]:
                seam(p,[(0,-.289,1.577),(.389*s,-.29,1.448)],.011)
                for t in [-1,1]:
                    p.bar((s*.398,.197*t,.165),(s*.398,.197*t,1.314),.011,gold)
            rosette(p,(0,-.297,1.489),.05,gold)
        if name=='prop_desk':
            rep('LampShadeGreen','426C61',.16)
            p.ico((.181,.061,.828),.04,ember,2)
            p.box((.009,-.144,.77),(.238,.143,.005),bone,rot=(0,0,.28),j=0)
            p.bar((-.132,-.147,.781),(.122,-.184,.781),.009,wine)
        if name=='prop_toybox':
            rep('FadedPaintBlue','32516C')
            for i in range(5):rosette(p,(-.245+i*.126,-.272,.269),.035 if i%2==0 else .069,gold)
            for s in [-1,1]:p.box((0,-.272,.258+s*.143),(.626,.016,.012),gold,j=0)
        if name=='prop_blocks':
            rep('BlockMustard','D6A149');rep('BlockRed','AC4747')
            p.box((.27,.286,.091),(.19,.18,.18),wine)
            p.cone((.27,.286,.18),(.27,.286,.39),.152,gold,4)
        if name=='prop_rocking_horse':
            rep('HorsePaintDirtyCream','B49A7E')
            for s in [-1,1]:
                seam(p,[(.093*s,-.186,.601),(.12*s,.061,.466),(.089*s,.184,.575)],.012,wine)
                p.ico((s*.113,.025,.477),.018,gold)
                p.bar((.078*s,-.213,.698),(.106*s,-.152,.58),.01,wine)

