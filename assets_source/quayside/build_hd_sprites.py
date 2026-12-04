# Optional offline art reproduction: Python + Pillow + NumPy + OpenCV.
# Not a Flutter runtime dependency.
from PIL import Image,ImageDraw,ImageFilter,ImageEnhance
from pathlib import Path
import numpy as np, cv2, json
cv2.setNumThreads(1)
root=Path(__file__).resolve().parents[2]; out=root/'apps/mobile/assets/art'; src=Image.open(Path(__file__).with_name('hd_sprite_source.png')).convert('RGBA')
# Each rectangle encloses one independent generated prop. Trim sub-5 alpha fringe.
rects={'long_x':(0,85,620,480),'long_y':(650,0,1000,470),'small_y':(1110,70,1480,475),'boat':(0,510,612,1000),'crane':(610,480,1030,1000),'props':(1040,570,1536,970)}
boxes={}; parts={}
for k,r in rects.items():
 im=src.crop(r);a=np.array(im);a[:,:,3]=np.clip((a[:,:,3].astype(float)-4)*255/247,0,255).astype('uint8');im=Image.fromarray(a);box=im.getbbox();boxes[k]=[r[0]+box[0],r[1]+box[1],r[0]+box[2],r[1]+box[3]];parts[k]=im.crop(box)
print(boxes)
# Short lateral container from long lateral source, retain edge hardware and a subset of corrugations.
im=parts['long_x']; w,h=im.size; edge=round(w*.27); mid=round(w*.61); target=round(w*.63)
short=Image.new('RGBA',(target,h));short.paste(im.crop((0,0,edge,h)),(0,0));short.paste(im.crop((w-edge,0,w,h)),(target-edge,0));short.paste(im.crop((mid-(target-2*edge)//2,0,mid+(target-2*edge)-(target-2*edge)//2,h)),(edge,0));parts['small_x']=short
# Chroma-only recoloring: keep steel latches, safety stripes, white cabin and wood.
colors={'blue':(218,1,1),'coral':(5,.88,1.04),'gold':(45,.94,1.25),'green':(101,.75,1.03),'teal':(172,.83,1.05),'cream':(42,.14,1.26),'neutral':(211,.12,1.05)}
def recolor(im,k):
 if k=='blue': return im.copy()
 arr=np.array(im);rgb=arr[:,:,:3];hsv=cv2.cvtColor(rgb,cv2.COLOR_RGB2HSV).astype('float32');h,s,v=hsv.transpose(2,0,1); blend=np.clip((h-87)/9,0,1)*np.clip((135-h)/13,0,1)*np.clip((s-35)/70,0,1); hue,sat,val=colors[k]; new=hsv.copy(); new[:,:,0]=hue/2;new[:,:,1]=np.clip(s*sat,0,255);new[:,:,2]=np.clip(v*val,0,255); changed=cv2.cvtColor(new.astype('uint8'),cv2.COLOR_HSV2RGB); arr[:,:,:3]=(rgb*(1-blend[:,:,None])+changed*blend[:,:,None]).astype('uint8');return Image.fromarray(arr)
def save(im,name,maxside=512):
 im.thumbnail((maxside,maxside),Image.Resampling.LANCZOS);im.save(out/('quayside_hd_'+name+'.webp'),quality=92,method=1)
for k in colors:
 for variant in ('long_x','long_y','small_x','small_y'):save(recolor(parts[variant],k),f'cargo_{k}_{variant}',384)
 # ship foreground is alpha-masked only below the gunwale so load sprites remain visible inside hold
 boat=recolor(parts['boat'],k); bx,by,_,_=boxes['boat']; mask=Image.new('L',boat.size,0);d=ImageDraw.Draw(mask)
 d.polygon([(x-bx,y-by) for x,y in [(0,770),(73,804),(167,824),(270,829),(368,827),(462,815),(545,792),(615,755),(615,1005),(0,1005)]],fill=255)
 front=boat.copy();front.putalpha(Image.fromarray(np.minimum(np.array(boat.getchannel('A')),np.array(mask))))
 save(boat,f'boat_{k}',640);save(front,f'boat_{k}_front',640)
for k in ['crane','props']:save(parts[k],k,512)
# Refine actual project stone material into subdued gray, varied masonry. Use
# the existing texture, not any full reference screen or fake cargo.
stone=Image.open(out/'pro04_ref_stone.webp').convert('RGB').resize((512,154),Image.Resampling.LANCZOS)
a=np.array(stone).astype('float32'); lum=a.mean(2); a=a*.28+lum[:,:,None]*.72; a+=np.array([-7,-4,1]);a=np.clip(a,0,255).astype('uint8'); Image.fromarray(a).save(out/'quayside_hd_stone.webp',quality=93,method=1)
print('Generated', len(list(out.glob('quayside_hd_*'))), 'runtime assets')
