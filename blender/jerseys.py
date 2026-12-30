"""Print club colours and custom athletic numerals into the uniform UV atlas."""
import bpy, shutil
import numpy as np
from mesh_tools import RIG

# Stroke plots for a cut-corner varsity alphabet. No font dependency.
paths={
 '0':[[(1,12),(7,12),(8,11),(8,1),(7,0),(1,0),(0,1),(0,11),(1,12)]],
 '1':[[(0,10),(2,12),(2,0)]],
 '2':[[(0,10),(0,11),(1,12),(7,12),(8,11),(8,7),(0,3),(0,0),(8,0)]],
 '3':[[(0,12),(7,12),(8,11),(8,7),(7,6),(8,5),(8,1),(7,0),(0,0)],[(7,6),(2,6)]],
 '4':[[(5,12),(0,4),(9,4)],[(7,10),(7,0)]],
 '5':[[(8,12),(0,12),(0,7),(7,7),(8,6),(8,1),(7,0),(0,0)]],
 '6':[[(8,12),(1,12),(0,11),(0,1),(1,0),(7,0),(8,1),(8,5),(7,6),(0,6)]],
 '7':[[(0,12),(8,12),(2,0)]],
 '8':[[(1,6),(0,7),(0,11),(1,12),(7,12),(8,11),(8,7),(7,6),(1,6),(0,5),(0,1),(1,0),(7,0),(8,1),(8,5),(7,6)]],
 '9':[[(0,0),(7,0),(8,1),(8,11),(7,12),(1,12),(0,11),(0,7),(1,6),(8,6)]]
}
def print_number(out,number,mid,base,height,ink,shadow):
    unit=height/14
    width=sum(6 if n=='1' else 12 for n in str(number))-4
    start=mid-unit*width/2
    x0=int(start-2*unit);x1=int(mid+unit*(width/2+2))
    y0=int(base-2*unit);y1=int(base+height+unit*2)
    yy,xx=np.mgrid[y0:y1,x0:x1]
    xx=(xx-start)/unit;yy=(yy-base)/unit
    distance=np.zeros_like(xx)+200
    for n in str(number):
        for path in paths[n]:
            for (x,y),(x2,y2) in zip(path,path[1:]):
                dx=x2-x;dy=y2-y
                f=np.clip(((xx-x)*dx+(yy-y)*dy)/(dx*dx+dy*dy),0,1)
                distance=np.minimum(distance,np.maximum(abs(xx-x-dx*f),abs(yy-y-dy*f)))
        xx-=6 if n=='1' else 12
    target=out[y0:y1,x0:x1]
    target[distance<1.42]=shadow
    target[distance<1.15]=ink

def make_shirts(root,nums):
    y,x=np.mgrid[0:512,0:1024]
    w=abs(x%512-256)
    for i,number in enumerate(nums):
        dst=root/('kit%02d.png'%i)
        # The complete home roster is baked by Godot's qa/home_kit.gd.
        if i<6 or i==12:
            shutil.copyfile(RIG/('kit-%d.png'%number),dst)
            continue
        base,side,flash=([215,42,50],[112,18,38],[255,166,51])
        if i==13:base,side=[43,40,65],[115,24,49]
        ink=[255,251,247]
        out=np.array(base)[None,None,:]*(.78+.36*y[...,None]/511)
        out[(w>164+.13*y)|(w>213-.12*y)]=side
        out[(abs(w-.12*y-147)<4)&(y<338)]=flash
        out[(abs(w-.12*y-147)<1.4)&(y<338)]=ink
        out[(w>48+.93*(512-y))&(y>324)]=side
        out[(abs(w-(46+.93*(512-y)))<5)&(y>354)]=flash
        out[(np.abs(y-25)<2)]=side
        out[(np.abs(y-31)<1)]=flash
        out[(y>343)&(y<392)&(abs(x-840)<(y-332)*.45)]=ink
        out[(y>351)&(y<382)&(abs(x-840)<(y-340)*.36)]=side
        out[(y>365)&(y<377)&(abs(x+y*1.3-1178)<16)]=flash
        out[(y>365)&(y<377)&(abs(x+y*1.3-1214)<16)]=ink
        print_number(out,number,256,177,174,ink,side)
        print_number(out,number,768,193,127,ink,side)
        image=bpy.data.images.new('Print',width=1024,height=512)
        rgba=np.ones((512,1024,4),dtype=np.float32)
        rgba[:,:,:3]=np.clip(out/255,0,1)**2.2
        image.pixels.foreach_set(rgba.ravel())
        image.filepath_raw=str(dst);image.file_format='PNG'
        image.save()
        bpy.data.images.remove(image)
