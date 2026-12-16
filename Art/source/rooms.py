"""Blender set pieces. Local -Y faces the playable cells. Origin at the sill centre on the floor."""
from rig_base import *
from math import sin,cos,tau,sqrt
def scenery(n):
    # Four walls are independent meshes so a turn never leaves a wall between camera and board.
    stone=mat('Plaster',['35505A','305453','443C62'][n])
    alt=mat('Flute',['3A5661','457172','514674'][n])
    oak=mat('Oxford','49313A' if n!=1 else '263B3F')
    trim=mat('Inlay','815545' if n!=1 else '4A6262')
    shadow=mat('Caulk','1B1C2A')
    gold=mat('Brass','C18C45',rough=.35)
    light=mat('GoldLeaf','EBB365',.14)
    twill=mat('Indigo','373550' if n==0 else '533957')
    fold=mat('IndigoEdge','6D7194')
    ivory=mat('Porcelain','A6ABAA',rough=.42)
    bone=mat('Ivory','C2B5A0')
    rug=mat('Russet','984B3D')
    glass=mat('NightSky','902734',.42)
    halo=mat('Moonlight','A6D6FF',1.8)
    flame=mat('Nightlight','FFAD54',.96)
    bark=mat('Sycamore','100F20')
    w=5.22+n*.5
    h=3.72+n*.15
    def plaque(p,x,d,z,b,t,a,m,angle=0):
        p.box((x,-d,z),(b,t,a),m,rot=(0,angle,0),j=0)
    def star(p,x,d,z,r,m):
        for k in range(4):
            a=pi*k*.5
            p.cone((x,-d,z),(x+cos(a)*r*.72,-d,z+sin(a)*r),r*.21,m,4,j=0)
    def rod(p,x,z,u,v,r,m,d=.23):
        p.bar((x,-d,z),(u,-d,v),r,m,sides=7,j=0)
    def panel(p,x,z,a,b,d,m,back):
        plaque(p,x,d,z,a,.032,b,back)
        for s in [-1,1]:
            plaque(p,x+s*a*.5,d+.02,z,.042,.06,b+.038,m)
            plaque(p,x,d+.02,z+s*b*.5,a,.06,.045,m)
    def curtain(p,x,s):
        q=[]
        for k,(z,b,offset) in enumerate([(.05,.63,.03),(.48,.52,.03),(1.38,.29,.18),(1.55,.3,.18),(2.72,.8,0),(3.53,.94,-.07)]):
            q.append([V(x+s*(b*(i/14-.5)+offset),-.38+.088*cos(i*pi*.71)-(.12 if k==0 else 0),z+(.07*sin(i*.9) if k==0 else 0)) for i in range(15)])
        p.rings(q,twill,closed=False,tri=True,j=.006)
        for k in range(4):
            for i in [2,7,12]:
                a=q[k+1][i].lerp(q[k+2][i],.6)
                star(p,a.x,-a.y+.025,a.z,.033+i*.0015,light)
        p.box((x+.18*s,-.4,1.46),(.38,.24,.09),gold,j=.002)
        p.bar((x+.04*s,-.54,1.46),(x+.02*s,-.58,1.12),.013,light)
        p.cone((x+.02*s,-.58,1.04),(x+.02*s,-.58,1.18),.042,gold)
    def window(p,x):
        width=3.32
        panel(p,x,1.96,width,2.97,.13,oak,glass)
        # branches are actual tapered mesh silhouettes across the glowing sky
        for s in [-1,1]:
            for i in range(3):
                a=x+s*(1.47-i*.247)
                pts=[(a,-.17,.47),(a+s*.1,-.17,1.2),(a-s*.28,-.17,1.74+i*.22),(a-s*.18,-.17,2.48+i*.19),(a-s*.59,-.17,3.43)]
                p.loft(pts,[.09,.068,.046,.027,0],bark,5,j=.005)
                for k in range(2):
                    b=Vector(pts[k+2])
                    p.loft([b,b+V(s*.23,-.01,.28),b+V(s*.33,0,.62)],[.038,.023,0],bark,4)
                    p.cone(b+V(.23*s,0,.28),b+V(.47*s,-.01,.41),.02,bark)
        for k in range(38):
            star(p,x+random.uniform(-1.6,1.6),.16,random.uniform(.54,3.4),random.uniform(.009,.036),halo)
        if n==2:
            pass
            for side in [-1,1]:
                p.loft([(x+side*1.6*cos(k*pi/28),-.26,1.85+1.6*sin(k*pi/28)) for k in range(15)],[.09]*15,gold,6)
                p.lathe([(0,.24),(.25,.24),(.36,.16),(2.73,.16),(2.87,.24),(3,.26),(3.38,.2)],alt,8,center=(x+side*1.79,-.29,0))
                p.torus((x+side*1.79,-.29,2.78),.215,.035,gold,segs=8)
        for i in range(-2,3):plaque(p,x+.823*i,.22,1.95,.085 if i%2==0 else .045,.102,3,oak)
        for i in range(4):plaque(p,x,.225,.5+.98*i,3.33,.105,.064,oak)
        plaque(p,x,.24,.44,3.66,.49,.1,trim)
        rod(p,x-2.3,3.55,x+2.3,3.55,.048,gold,.36)
        if n!=1:
            curtain(p,x-1.68,-1);curtain(p,x+1.68,1)
    def door(p,x):
        panel(p,x,1.54,1.86,3.09,.13,trim,flame)
        for s in [-1,1]:
            plaque(p,x+s*.97,.2,1.54,.16,.23,3.14,oak)
            plaque(p,x+s*1.03,.315,1.54,.04,.035,3.14,trim)
        plaque(p,x,.2,3.15,2.24,.32,.18,trim)
        plaque(p,x+.154,.26,1.53,1.52,.12,3.025,oak)
        for v,z in [(1.12,.75),(1.27,2.23)]:
            panel(p,x+.15,z,1.24,v,.34,trim,shadow)
            plaque(p,x+.15,.375,z,1.15,.025,v-.11,oak)
        plaque(p,x-.47,.42,1.36,.1,.035,.31,shadow)
        p.ico((x-.47,-.506,1.39),.091,gold,2)
        star(p,x+.18,.414,2.22,.18,gold)
    def drawing(p,x,z,s,i):
        p.box((x,-.122,z),(.62*s,.015,.79*s),bone,rot=(0,.1*(i-1),0))
        for j in [-1,1]:plaque(p,x+.24*j*s,.148,z+.38*s,.08,.02,.16,trim,.62*j)
        if i%2==0:
            for u,v,a,b in [(-.19,-.21,-.19,.02),(-.19,.02,0,.19),(0,.19,.19,.02),(.19,.02,.19,-.21),(.19,-.21,-.19,-.21),(-.19,.02,.19,.02),(-.04,-.21,-.04,-.09),(-.04,-.09,.04,-.09),(.04,-.09,.04,-.21)]:
                rod(p,x+u*s,z+v*s,x+a*s,z+b*s,.011,rug,.146)
            p.disc((x+.16*s,-.154,z+.23*s),(0,-1,0),.065*s,gold)
        else:
            for j in [-1,1]:
                p.ico((x+.098*j*s,-.164,z),(.112*s,.015,.168*s),twill,1,rot=(0,-.43*j,0))
                p.disc((x+.112*j*s,-.19,z-.01),(0,-1,0),.047*s,light)
                rod(p,x,z,x+j*.09*s,z+.22*s,.009,shadow,.202)
    def basin(p,x,tub):
        # rolled porcelain rim and inset bowl
        z=.0 if tub else .67
        size=.98 if tub else .55
        y=-.69 if tub else -.49
        if not tub:
            p.lathe([(0,.32),(.08,.28),(.22,.18),(.89,.19)],ivory,10,center=(x,y,0))
            panel(p,x,2.15,1.15,1.43,.13,gold,mat('Mirror','779BA5',.14,rough=.14))
            rod(p,x-.5,2.12,x+.08,2.77,.025,bone,.174)
            rod(p,x-.5,1.92,x+.13,2.63,.009,bone,.174)
        else:
            for s in [-1,1]:
                for t in [-1,1]:p.ico((x+.8*s,y+.33*t,.165),(.091,.081,.16),gold,1)
        p.lathe([(z+.19,size*.77,.28),(z+.26,size,.37),(z+.77*size+.13,size*1.23,.49),(z+.81*size+.11,size*1.27,.54),(z+.86*size+.11,size*1.21,.51),(z+.86*size+.1,size*1.14,.44),(z+.42*size+.1,size*.74,.22)],bone,16,center=(x,y,0),cap_mat=mat("BasinWater","447DA3",.24))
        X=x+.72 if tub else x
        zz=1.21 if tub else 1.47
        p.loft([(X,-.17,.1),(X,-.17,zz),(X,-.22,zz+.06),(X,-.46,zz+.06),(X,-.5,zz)],[.04]*5,gold)
        for u in [-1,1]:rod(p,X+.18*u,zz-.17,X,zz-.17,.034,gold,.18)
    for side in range(4):
        random.seed(793+n*13+side)
        p=Part(['West','North','East','South'][side],jit=.002)
        plaque(p,0,0,h/2,w*2+.15,.162,h,stone if n!=2 else shadow)
        for k in range(-int(2*w),int(2*w)+1):
            x=k*.5
            if n==2:
                if k%5==0:
                    p.lathe([(0,.22),(.23,.22),(.31,.14),(3.2,.14),(3.34,.23),(4,.23)],alt,8,center=(x,-.17,0))
                    p.torus((x,-.17,3.34),.23,.033,gold)
                else:
                    for i in range(7):star(p,x+random.uniform(-.19,.19),.1,random.uniform(.2,3.96),random.uniform(.016,.06),light if i%4==0 else halo)
            elif n==1:
                for j in range(3):
                    plaque(p,x,.104,.25+.5*j,.49,.05,.49,alt if (k+j)%2 else mat('Slate','517578'))
                plaque(p,x,.14,1.3,.138,.03,.138,stone,.785)
            else:
                plaque(p,x,.087,2.22,.034,.012,2.89,alt)
                plaque(p,x,.121,.37,.454,.088,.7,oak)
                if k%2:star(p,x,.107,2.92,.068,trim)
                # torn edges of wallpaper, old layer exposed below
                if abs(k)>3 and k%3:
                    z0=random.uniform(1.2,3.3)
                    length=random.uniform(.17,.86)
                    peel=[]
                    for j in range(9):
                        u=j/8
                        b=.11*(1-u)+random.uniform(.008,.063)
                        z=z0+length*(.5-u)
                        peel.append([V(x+.054-b,-.105,z),V(x+b+.05,-.105,z+.07)])
                    p.rings(peel,mat('Undercoat','576263'),closed=False,tri=True,j=.014)
                    p.rings([peel[1], [v+V(.008,-.024,-.094) for v in peel[2]]],mat('Torn','736C66'),closed=False,tri=True)
        for z,b,t,m in [(.092,.18,.31,oak),(.18,.032,.27,trim),(h-.09,.23,.28,oak),(h-.24,.043,.29,gold if n==2 else trim),((1.52 if n==1 else .735),.086,.24,gold if n!=0 else trim)]:
            plaque(p,0,.043,z,2*w,t,b,m)
        if side%2==0:window(p,.12)
        elif n!=2:door(p,2.4 if side==1 else -.84)
        else:
            window(p,2.4)
            for j in range(3):
                p.torus((-1.61,-.58,3.21+j*.21),.66+j*.27,.015,light,segs=28)
                for s in [-1,1]:
                    x=-1.61+s*(.5+j*.22)
                    z=2.65+random.uniform(-.43,.3)
                    p.bar((x,-.66,3.3+j*.21),(x,-.66,z),.006,light)
                    p.ico((x,-.66,z),.10+.031*j,gold if s==1 else fold,2)
            p.ico((-1.61,-.66,2.49),.28,flame,1)
        if n==0:
            base=-1.75 if side==1 else (2.52 if side==3 else -3.16)
            for i in range(3):drawing(p,base+i*.67,[1.69,2.25,1.96][i],(.86,1.13,.81)[i],i)
            if side%2==0:panel(p,3.21,2.06,1.02,1.39,.135,trim,twill);star(p,3.21,.18,2.06,.35,light)
        if n==1:
            if side%2==0:basin(p,.18,True)
            else:basin(p,-1.7 if side==1 else 2,False)
            for j in [0,1]:
                x=-3.58+.4*j
                rod(p,x,0,x,2.8+j*.4,.047,gold,.23)
                rod(p,x,2.8+j*.4,x-1.83,2.8+j*.4,.047,gold,.23)
                for i in range(5):p.torus((x,-.23,.31+i*.6),.058,.017,gold)
                p.torus((x,-.33,1.71+.35*j),.15,.02,rug,'Y')
                rod(p,x,1.56+.35*j,x,1.86+.35*j,.016,rug,.33)
                rod(p,x-.15,1.71+.35*j,x+.15,1.71+.35*j,.016,rug,.33)
        # +Y of Blender is -Z in engine. West faces +X, north faces +Z.
        rot=Matrix.Rotation([pi/2,0,-pi/2,pi][side],3,'Z')
        for v in p.bm.verts:v.co=rot@(v.co+V(0,w,0))

