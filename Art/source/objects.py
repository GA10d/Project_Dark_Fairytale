"""Small-scale story props for the existing solid cells. One mesh per object."""
from rig_base import *
from math import tau,cos,sin
names=['laundry','bottles','duck','stool','towels','atlas','orrery','telescope','chess','castle']
def object_for(name):
    p=Part('StillLife',jit=.0015)
    old=mat('Oak','5D3A3B')
    edge=mat('Cedar','946143')
    copper=mat('Copper','BA7849',rough=.35)
    metal=mat('Inlay','DEAD64',rough=.31)
    linen=mat('Linen','CDBFA8')
    foam=mat('Lather','D8F4EF',.075,rough=.3)
    deep=mat('Ink','202034')
    blue=mat('Glaze','397286',rough=.29)
    mint=mat('Celadon','70B4AB',rough=.31)
    wine=mat('OldVelvet','913941')
    orange=mat('Marigold','ED9936')
    light=mat('Aurora','73BFFF',1.24)
    purple=mat('Wine','5E4D83')
    def stool():
        for s in [-1,1]:
            for t in [-1,1]:
                p.loft([(.31*s,.235*t,0),(.27*s,.2*t,.36)],[.043,.061],old,5)
                p.bar((.29*s,-.22,.163),(.29*s,.22,.163),.017,copper)
            p.box((0,.224*s,.315),(.59,.05,.087),old)
        for i in range(3):p.box((0,(i-1)*.19,.39),(.75,.182,.072),edge)
    def flask(x,y,z,h,m):
        p.lathe([(z,.075),(z+.025,.084),(z+.13,.085),(z+.165,.042),(z+.21,.042)],m,8,center=(x,y,z))
        p.lathe([(z+.077,.088),(z+.107,.088)],linen,8,center=(x,y,z))
        p.lathe([(z+.193,.047),(z+.206,.048),(h+z,.031)],metal,8,center=(x,y,z))
    def bird(x,y,z,s):
        a=V(x,y,z)
        p.ico(a,(.262*s,.19*s,.143*s),orange,2)
        p.ico(a+V(.136,-.01,.166)*s,.14*s,orange,2)
        p.ico(a+V(.264,-.019,.137)*s,(.116*s,.095*s,.042*s),wine)
        for k in [-1,1]:
            p.ico(a+V(.2,.112*k,.187)*s,.021*s,deep)
            p.ico(a+V(-.012,.162*k,.012)*s,(.138*s,.044*s,.079*s),metal)
        p.cone(a-V(.18,0,0)*s,a-V(.31,0,-.164)*s,.086*s,orange)
    if name in ['laundry','duck']:
        height=.58 if name=='laundry' else .31
        for k in range(14):
            a=k*tau/14
            p.box((.337*cos(a),.337*sin(a),height/2),(.046,.146,height),edge if k%3 else old,rot=(0,.093,a))
        for z in [.06,height*.76,height]:
            p.torus((0,0,z),.373+.092*(z-height*.5),.017,copper,segs=14)
        p.disc((0,0,height-.048),(0,0,1),.36,blue,16)
        if name=='duck':
            bird(.041,-.012,height+.012,.87)
            for i in range(11):
                a=i*.74
                p.ico((.28*cos(a),.28*sin(a),height-.04),.03+.051*abs(sin(a*2)),foam)
        else:
            for j in range(3):
                p.ico((.071*cos(j*3),.026,height-.01+.065*j),(.258,.255,.132),[wine,mint,linen][j],2)
            p.rings([[V(x,y,z+.025*cos(25*x)) for x in [-.16,-.1,-.03,.027,.077,.142,.184]] for y,z in [(.1,.908),(-.21,.767),(-.396,.61),(-.42,.248)]],blue,closed=False,tri=True)
    elif name in ['towels','bottles','stool']:
        stool()
        if name=='bottles':
            for i,c in enumerate([blue,mint,wine]):flask(-.241+.173*i,.078,.428,.256+.035*i,c)
            p.ico((.137,-.104,.459),(.159,.087,.046),linen,2)
            p.ico((.137,-.104,.501),(.107,.064,.032),mint,2)
        if name=='towels':
            for j in range(3):
                for x in [-.136,.136]:
                    z=.521+j*.173
                    a=V(x if j<2 else 0,-.176,z)
                    p.bar(a,a+V(0,.36,0),.114,[mint,linen,blue][j],10)
                    p.torus(a-V(0,.008,0),.067,.008,linen if j!=1 else copper,'Y',10)
        if name=='stool':bird(-.1,0,.551,.86)
    elif name=='atlas':
        for i in range(6):
            z=.013+i*.097
            a=.53*sin(i*5.8)
            x=.048*cos(i*1.9)
            c=[wine,blue,old,purple,blue,old][i]
            for dz in [0,.084]:p.box((x,0,z+dz),(.54,.416,.014),c,rot=(0,0,a))
            p.box((x,0,z+.04),(.524,.39,.071),linen,rot=(0,0,a))
            p.box((x+.202*sin(a),-.202*cos(a),z+.044),(.54,.027,.096),c,rot=(0,0,a))
            for sx in [-.207,.207,0.]:
                p.box((x+.22*sin(a)+sx*cos(a),-.22*cos(a)+sx*sin(a),z+.044),(.024 if sx else .107,.01,.068 if sx else .026),metal,rot=(0,0,a))
        p.torus((0,0,.6),.121,.012,metal,segs=12)
        p.ico((0,0,.61),(.037,.088,.019),metal)
        p.box((.13,.2,.054),(.513,.331,.103),wine,rot=(0,0,.71))
    elif name=='orrery':
        p.lathe([(0,.311),(.09,.317),(.132,.236),(.167,.202),(.316,.095),(.42,.081)],deep,10)
        for z,r in [(.09,.31),(.17,.202),(.39,.095)]:p.torus((0,0,z),r,.017,metal,segs=10)
        p.bar((0,0,.289),(0,0,1.161),.029,copper)
        p.ico((0,0,.751),.136,light,2)
        for i in range(3):
            a=i*1.67
            q=[V(.382*cos(j*tau/32),.382*sin(j*tau/32)*cos(a),.751+.382*sin(j*tau/32)*sin(a)) for j in range(33)]
            p.loft(q,[.013]*len(q),metal,4)
            p.ico(q[3+i*9],.058,[copper,mint,wine][i],2)
        p.ico((0,0,1.177),.047,metal)
    elif name=='telescope':
        for i in range(3):
            a=i*tau/3
            v=V(cos(a),sin(a),0)
            p.loft([v*.382,v*.117+V(0,0,.578),V(0,0,.714)],[.026,.051,.047],old,5)
            p.bar(v*.277+V(0,0,.243),V(0,0,.192),.016,metal)
        p.ico((0,0,.712),.109,metal)
        b=V(0,0,.787)
        v=V(.77,.11,.53).normalized()
        for a,t,r,c in [(-.48,-.33,.049,deep),(-.33,-.08,.081,metal),(-.08,.31,.113,blue),(.31,.371,.138,copper),(.371,.379,.11,light)]:
            p.bar(b+v*a,b+v*t,r,c,10)
        for t in [-.092,.001,.26]:p.bar(b+v*t,b+v*(t+.017),.124,metal,10)
    elif name=='chess':
        for x,y,s,m in [(-.137,.092,1,linen),(.197,-.093,.686,deep)]:
            p.lathe([(s*z,s*r) for z,r in [(0,.186),(.07,.192),(.12,.137),(.168,.156),(.21,.124),(.39,.066),(.46,.125),(.5,.107),(.59,.078),(.677,.144)]],m,10,center=(x,y,0))
            for z,r in [(.145,.148),(.445,.109),(.66,.137)]:p.torus((x,y,z*s),s*r,.014,metal,segs=10)
            if s==1:
                p.box((x,y,.766),(.048,.048,.207),metal)
                p.box((x,y,.79),(.143,.041,.05),metal)
            else:p.ico((x,y,.48),.072,metal)
    elif name=='castle':
        for i,xy in enumerate([(-.229,.108),(.227,.047),(.075,-.256)]):
            x,y=xy
            z=.443-i*.103
            p.box((x,y,z/2),(.238,.229,z),[linen,wine,blue][i])
            p.cone((x,y,z),(x,y,z+.202),.192,[wine,orange,old][i],4)
            p.box((x,y-.12,.061),(.066,.013,.121),deep)
            p.ico((x,y-.12,.125),(.033,.009,.03),deep)
        p.box((.02,.115,.126),(.266,.13,.25),orange)
        p.ico((-.222,-.236,.116),.116,wine,2)

