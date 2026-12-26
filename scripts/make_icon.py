from PIL import Image, ImageDraw, ImageFilter, ImageFont
import os, math

def lerp(a,b,t): return a+(b-a)*t
def clamp(x,lo=0,hi=255): return max(lo,min(hi,int(x)))

def rounded_rect_mask(size, rect, radius):
    m = Image.new('L', size, 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle(rect, radius=radius, fill=255)
    return m

def make_icon(size):
    s=size
    img = Image.new('RGBA',(s,s),(0,0,0,0))
    # background squircle
    pad=int(s*0.08)
    r=int(s*0.22)
    bg = Image.new('RGBA',(s,s),(0,0,0,0))
    bd = ImageDraw.Draw(bg)
    # base dark obsidian purple
    for y in range(s):
        t=y/s
        rr=int(lerp(18,10,t))
        gg=int(lerp(14,9,t))
        bb=int(lerp(40,28,t))
        bd.line([(0,y),(s,y)], fill=(rr,gg,bb,255))
    # aurora glow layers
    glow = Image.new('RGBA',(s,s),(0,0,0,0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([int(s*-0.05), int(s*-0.1), int(s*0.75), int(s*0.7)], fill=(120,70,255,150))
    gd.ellipse([int(s*0.35), int(s*0.25), int(s*1.05), int(s*1.0)], fill=(50,170,255,110))
    gd.ellipse([int(s*0.2), int(s*0.6), int(s*0.85), int(s*1.05)], fill=(255,150,90,70))
    glow = glow.filter(ImageFilter.GaussianBlur(radius=int(s*0.10)))
    bg = Image.alpha_composite(bg, glow)
    # subtle stars/noise sparkle
    gd2 = ImageDraw.Draw(bg)
    for (px,py,pr,a) in [(0.78,0.22,0.012,180),(0.72,0.28,0.006,120),(0.25,0.75,0.008,90)]:
        x,y,rr=int(px*s),int(py*s),max(1,int(pr*s))
        gd2.ellipse([x-rr,y-rr,x+rr,y+rr], fill=(255,230,200,a))
    # clip to squircle
    mask = rounded_rect_mask((s,s), [pad,pad,s-pad,s-pad], r)
    img.paste(bg,(0,0),mask)

    d = ImageDraw.Draw(img)
    # border
    d.rounded_rectangle([pad,pad,s-pad,s-pad], radius=r, outline=(170,150,255,90), width=max(1,int(s*0.008)))
    # inner rim highlight
    inset=pad+int(s*0.012)
    d.rounded_rectangle([inset,inset,s-inset,s-inset], radius=max(1,r-int(s*0.012)), outline=(255,255,255,28), width=max(1,int(s*0.005)))

    # keycap body (3D)
    cx,cy = s*0.5, s*0.53
    cap_w, cap_h = s*0.52, s*0.44
    top_w, top_h = s*0.40, s*0.30
    depth = s*0.07

    # shadow under keycap
    shadow = Image.new('RGBA',(s,s),(0,0,0,0))
    sd = ImageDraw.Draw(shadow)
    sd.ellipse([cx-cap_w*0.55, cy+cap_h*0.15, cx+cap_w*0.55, cy+cap_h*0.75], fill=(0,0,0,120))
    shadow = shadow.filter(ImageFilter.GaussianBlur(radius=int(s*0.04)))
    img = Image.alpha_composite(img, shadow)
    d = ImageDraw.Draw(img)

    # bottom/base of keycap (darker)
    base_poly = [
        (cx-cap_w/2, cy-top_h/2+depth),
        (cx+cap_w/2, cy-top_h/2+depth),
        (cx+cap_w/2- s*0.03, cy+cap_h/2+depth),
        (cx-cap_w/2+ s*0.03, cy+cap_h/2+depth),
    ]
    d.polygon(base_poly, fill=(45,30,85,240))
    # side faces
    # left
    d.polygon([(cx-cap_w/2, cy-top_h/2), (cx-top_w/2, cy-top_h/2-depth*0.2), (cx-top_w/2+ s*0.02, cy+top_h/2-depth*0.2), (cx-cap_w/2+s*0.03, cy+cap_h/2)], fill=(70,45,130,235))
    # right
    d.polygon([(cx+cap_w/2, cy-top_h/2), (cx+top_w/2, cy-top_h/2-depth*0.2), (cx+top_w/2-s*0.02, cy+top_h/2-depth*0.2), (cx+cap_w/2-s*0.03, cy+cap_h/2)], fill=(40,28,90,235))
    # front
    d.polygon([(cx-cap_w/2+s*0.03, cy+cap_h/2), (cx-top_w/2+s*0.02, cy+top_h/2-depth*0.2), (cx+top_w/2-s*0.02, cy+top_h/2-depth*0.2), (cx+cap_w/2-s*0.03, cy+cap_h/2)], fill=(55,38,105,240))
    # top face (concave look via gradient)
    top_poly = [(cx-top_w/2, cy-top_h/2-depth*0.2), (cx+top_w/2, cy-top_h/2-depth*0.2), (cx+top_w/2-s*0.02, cy+top_h/2-depth*0.2), (cx-top_w/2+s*0.02, cy+top_h/2-depth*0.2)]
    # draw top as rounded rect for nicer look
    top_rect = [cx-top_w/2, cy-top_h/2-depth*0.2, cx+top_w/2, cy+top_h/2-depth*0.2]
    # gradient top
    top_layer = Image.new('RGBA',(s,s),(0,0,0,0))
    td = ImageDraw.Draw(top_layer)
    # base top
    td.rounded_rectangle(top_rect, radius=int(s*0.05), fill=(95,70,180,255))
    # gradient overlay
    grad = Image.new('RGBA',(s,s),(0,0,0,0))
    gdd = ImageDraw.Draw(grad)
    gdd.ellipse([cx-top_w*0.6, cy-top_h*0.9, cx+top_w*0.1, cy+top_h*0.2], fill=(140,110,255,160))
    gdd.ellipse([cx-top_w*0.1, cy-top_h*0.5, cx+top_w*0.8, cy+top_h*0.8], fill=(80,170,255,90))
    grad = grad.filter(ImageFilter.GaussianBlur(radius=int(s*0.05)))
    top_mask = rounded_rect_mask((s,s), top_rect, int(s*0.05))
    top_layer = Image.alpha_composite(top_layer, grad)
    img.paste(top_layer,(0,0),top_mask)
    d = ImageDraw.Draw(img)
    # top border highlight (cyan rim)
    d.rounded_rectangle(top_rect, radius=int(s*0.05), outline=(140,220,255,140), width=max(1,int(s*0.007)))
    # inner concave shadow
    inner = [top_rect[0]+int(s*0.025), top_rect[1]+int(s*0.025), top_rect[2]-int(s*0.025), top_rect[3]-int(s*0.025)]
    d.rounded_rectangle(inner, radius=int(s*0.035), outline=(40,25,80,70), width=max(1,int(s*0.006)))

    # embossed K
    k_color = (235,240,255,230)
    k_shadow = (30,15,60,120)
    kx = cx - s*0.07
    ky = cy - s*0.06
    kw = s*0.035
    kh = s*0.16
    # shadow
    off = max(1,int(s*0.006))
    for color,(ox,oy) in [(k_shadow,(off,off)), (k_color,(0,0))]:
        # vertical stroke
        d.rounded_rectangle([kx+ox, ky-kh/2+oy, kx+kw+ox, ky+kh/2+oy], radius=max(1,int(kw*0.3)), fill=color)
        # upper arm
        arm_y = ky - s*0.005
        d.line([(kx+kw+ox, arm_y+oy), (kx+kw+s*0.08+ox, ky-kh/2+oy+s*0.01)], fill=color, width=max(2,int(s*0.032)))
        # lower arm
        d.line([(kx+kw+ox, arm_y+oy), (kx+kw+s*0.09+ox, ky+kh/2+oy-s*0.01)], fill=color, width=max(2,int(s*0.032)))

    # waveform accent to right of K
    wx = cx + s*0.11
    wy = cy - s*0.02
    for i,amp in enumerate([0.025,0.05,0.07,0.05,0.025]):
        bx = wx + i*s*0.028
        bh = s*amp*2
        d.rounded_rectangle([bx, wy-bh/2, bx+s*0.016, wy+bh/2], radius=max(1,int(s*0.008)), fill=(125,220,255,200))

    # bottom warm reflection on keycap base
    warm = Image.new('RGBA',(s,s),(0,0,0,0))
    wd = ImageDraw.Draw(warm)
    wd.ellipse([cx-cap_w*0.4, cy+cap_h*0.05, cx+cap_w*0.4, cy+cap_h*0.6], fill=(255,160,100,45))
    warm = warm.filter(ImageFilter.GaussianBlur(radius=int(s*0.04)))
    img = Image.alpha_composite(img, warm)

    # top specular
    spec = Image.new('RGBA',(s,s),(0,0,0,0))
    spd = ImageDraw.Draw(spec)
    spd.ellipse([cx-top_w*0.35, cy-top_h*0.75, cx+top_w*0.15, cy-top_h*0.05], fill=(255,255,255,55))
    spec = spec.filter(ImageFilter.GaussianBlur(radius=int(s*0.025)))
    img = Image.alpha_composite(img, spec)

    return img

out = os.environ.get('OUT','Resources/AppIcon.iconset')
os.makedirs(out, exist_ok=True)
sizes=[16,32,64,128,256,512,1024]
for sz in sizes:
    im=make_icon(sz)
    im.save(os.path.join(out,f'icon_{sz}x{sz}.png'))
    if sz!=1024:
        im2=make_icon(sz*2)
        im2.save(os.path.join(out,f'icon_{sz}x{sz}@2x.png'))
make_icon(1024).save(os.path.join(out,'icon_512x512@2x.png'))
# master
master_dir=os.path.join(os.path.dirname(out),'IconSources')
os.makedirs(master_dir, exist_ok=True)
make_icon(1024).save(os.path.join(master_dir,'keycap-master-1024.png'))
print('ok')
