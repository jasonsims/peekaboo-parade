-- headless pico-8 api, runs inside z8lua (lupaz8)
-- implements enough of the drawing/input api to run and
-- screenshot a cart. not cycle- or pixel-perfect for circles.
-- lint: shrinko8 --lint --no-lint-unused-global --lint-global table
--$lint: __pyprint

__fb={} __gfx={} __map={} __flg={} __font={}
__dpal={} __spal={} __ptr={}
__btn={} __pbtn={} __hold={}
__frame=0 __fps=60
__log={}
local camx,camy=0,0
local cx0,cy0,cx1,cy1=0,0,127,127
local pen=6
local fpat,ftrans=0,false
local curx,cury=0,0

local function reset_pal()
 for i=0,15 do __dpal[i]=i __ptr[i]=(i==0) end
end
local function reset_spal()
 for i=0,15 do __spal[i]=i end
end
reset_pal() reset_spal()
for i=0,16383 do __fb[i]=0 end

function __load(gfx,mapd,flg)
 for i=0,16383 do __gfx[i]=tonum("0x"..sub(gfx,i+1,i+1)) end
 for i=0,8191 do __map[i]=tonum("0x"..sub(mapd,i*2+1,i*2+2)) end
 for i=0,255 do __flg[i]=tonum("0x"..sub(flg,i*2+1,i*2+2)) end
end

-- copy rom bytes (hex string) into memory, so peek() sees
-- e.g. the sfx headers the cart reads
function __loadmem(addr,hex)
 for i=0,#hex\2-1 do poke(addr+i,tonum("0x"..sub(hex,i*2+1,i*2+2))) end
end

function __fbstr()
 local rows={}
 for y=0,127 do
  local r={}
  for x=0,127 do r[x+1]=sub("0123456789abcdef",__fb[y*128+x]+1,__fb[y*128+x]+1) end
  rows[y+1]=table.concat(r)
 end
 return table.concat(rows)
end

-- raw pixel write, screen coords, honours clip
local function rawpix(x,y,c)
 if x>=cx0 and x<=cx1 and y>=cy0 and y<=cy1 then
  __fb[y*128+x]=c
 end
end

-- shape pixel: camera, fill pattern, draw palette
local function spix(x,y,col)
 x=flr(x-camx) y=flr(y-camy)
 local c=col&15
 if fpat~=0 then
  local bit=(fpat>>(15-((y&3)*4+(x&3))))&1
  if bit==1 then
   if ftrans then return end
   c=(col>>4)&15
  end
 end
 rawpix(x,y,__dpal[c]&15)
end

function color(c) pen=c or 6 end
local function col_or_pen(c) if c then pen=c end return pen end

function cls(c)
 c=flr(c or 0)&15
 for i=0,16383 do __fb[i]=c end
 curx,cury=0,0
end

function camera(x,y) camx=flr(x or 0) camy=flr(y or 0) end

function clip(x,y,w,h)
 if not x then cx0,cy0,cx1,cy1=0,0,127,127 return end
 x=flr(x) y=flr(y)
 cx0=max(0,x) cy0=max(0,y)
 cx1=min(127,x+flr(w)-1) cy1=min(127,y+flr(h)-1)
end

function fillp(p)
 p=p or 0
 fpat=flr(p)&0xffff
 ftrans=(p&0x0.8)~=0
end

function pal(a,b,p)
 if a==nil then reset_pal() reset_spal() return end
 if type(a)=="table" then
  for k,v in pairs(a) do pal(k,v,b) end
  return
 end
 if b==nil then
  if a==0 then reset_pal() elseif a==1 then reset_spal() end
  return
 end
 a=flr(a)&15
 if p==1 then __spal[a]=b else __dpal[a]=flr(b)&15 end
end

function palt(c,on)
 if c==nil then for i=0,15 do __ptr[i]=(i==0) end return end
 if on==nil then
  for i=0,15 do __ptr[i]=((c>>(15-i))&1)==1 end
  return
 end
 __ptr[flr(c)&15]=on
end

function pset(x,y,c) spix(x,y,col_or_pen(c)) end
function pget(x,y)
 x=flr(x-camx) y=flr(y-camy)
 if x<0 or x>127 or y<0 or y>127 then return 0 end
 return __fb[y*128+x]
end

function rectfill(x0,y0,x1,y1,c)
 c=col_or_pen(c)
 x0=flr(x0) y0=flr(y0) x1=flr(x1) y1=flr(y1)
 if x0>x1 then x0,x1=x1,x0 end
 if y0>y1 then y0,y1=y1,y0 end
 for y=y0,y1 do for x=x0,x1 do spix(x,y,c) end end
end

function rect(x0,y0,x1,y1,c)
 c=col_or_pen(c)
 x0=flr(x0) y0=flr(y0) x1=flr(x1) y1=flr(y1)
 if x0>x1 then x0,x1=x1,x0 end
 if y0>y1 then y0,y1=y1,y0 end
 for x=x0,x1 do spix(x,y0,c) spix(x,y1,c) end
 for y=y0,y1 do spix(x0,y,c) spix(x1,y,c) end
end

function line(x0,y0,x1,y1,c)
 c=col_or_pen(c)
 x0=flr(x0) y0=flr(y0) x1=flr(x1 or x0) y1=flr(y1 or y0)
 local dx=abs(x1-x0) local dy=-abs(y1-y0)
 local sx=x0<x1 and 1 or -1 local sy=y0<y1 and 1 or -1
 local err=dx+dy
 for _=0,400 do
  spix(x0,y0,c)
  if x0==x1 and y0==y1 then break end
  local e2=2*err
  if e2>=dy then err+=dy x0+=sx end
  if e2<=dx then err+=dx y0+=sy end
 end
end

function circfill(x,y,r,c)
 c=col_or_pen(c)
 x=flr(x) y=flr(y) r=flr(r or 4)
 if r<0 then return end
 for dy=-r,r do
  local w=flr(sqrt(r*r-dy*dy)+0.4)
  for dx=-w,w do spix(x+dx,y+dy,c) end
 end
end

function circ(x,y,r,c)
 c=col_or_pen(c)
 x=flr(x) y=flr(y) r=flr(r or 4)
 for i=0,63 do
  local a=i/64
  spix(x+flr(cos(a)*r+0.5),y+flr(sin(a)*r+0.5),c)
 end
end

function ovalfill(x0,y0,x1,y1,c)
 c=col_or_pen(c)
 local cx=(x0+x1)/2 local cy=(y0+y1)/2
 local rx=(x1-x0)/2 local ry=(y1-y0)/2
 for y=flr(y0),flr(y1) do
  local k=ry>0 and (y-cy)/ry or 0
  local w=k*k<=1 and rx*sqrt(1-k*k) or -1
  if w>=0 then
   for x=flr(cx-w+0.5),flr(cx+w) do spix(x,y,c) end
  end
 end
end
function oval(x0,y0,x1,y1,c) ovalfill(x0,y0,x1,y1,c) end

function sget(x,y)
 x=flr(x) y=flr(y)
 if x<0 or x>127 or y<0 or y>127 then return 0 end
 return __gfx[y*128+x]
end
function sset(x,y,c)
 x=flr(x) y=flr(y)
 if x<0 or x>127 or y<0 or y>127 then return end
 __gfx[y*128+x]=flr(c or pen)&15
end

function sspr(sx,sy,sw,sh,dx,dy,dw,dh,fx,fy)
 sx=flr(sx) sy=flr(sy) sw=flr(sw) sh=flr(sh)
 dw=flr(dw or sw) dh=flr(dh or sh)
 dx=flr(dx)-camx dy=flr(dy)-camy
 if dw<=0 or dh<=0 then return end
 for j=0,dh-1 do
  local v=flr(j*sh/dh)
  if fy then v=sh-1-v end
  for i=0,dw-1 do
   local u=flr(i*sw/dw)
   if fx then u=sw-1-u end
   local c=sget(sx+u,sy+v)
   if not __ptr[c] then rawpix(dx+i,dy+j,__dpal[c]&15) end
  end
 end
end

function spr(n,x,y,w,h,fx,fy)
 n=flr(n)
 w=w or 1 h=h or 1
 sspr((n%16)*8,flr(n/16)*8,w*8,h*8,x,y,w*8,h*8,fx,fy)
end

function fget(n,f)
 local v=__flg[flr(n)&255] or 0
 if f==nil then return v end
 return ((v>>f)&1)==1
end
function fset(n,f,v)
 n=flr(n)&255
 if v==nil then __flg[n]=f return end
 local m=1<<f
 if v then __flg[n]=__flg[n]|m else __flg[n]=band(__flg[n],bnot(m)) end
end

function mget(x,y)
 x=flr(x) y=flr(y)
 if x<0 or x>127 or y<0 or y>63 then return 0 end
 return __map[y*128+x]
end
function mset(x,y,v)
 x=flr(x) y=flr(y)
 if x<0 or x>127 or y<0 or y>63 then return end
 __map[y*128+x]=flr(v)&255
end

function map(tx,ty,sx,sy,tw,th,layer)
 tx=flr(tx or 0) ty=flr(ty or 0) sx=sx or 0 sy=sy or 0
 tw=tw or 128 th=th or 32 layer=layer or 0
 for j=0,th-1 do
  for i=0,tw-1 do
   local cell=mget(tx+i,ty+j)
   if cell~=0 and (layer==0 or (fget(cell)&layer)==layer) then
    spr(cell,sx+i*8,sy+j*8)
   end
  end
 end
end
mapdraw=map

-- text -------------------------------------------------
local function glyph(ch,x,y,c,wide,tall)
 local g=__font[ch]
 if not g then return end
 local sw=wide and 2 or 1 local sh=tall and 2 or 1
 for r=1,#g do
  local bits=g[r]
  for b=0,7 do
   if (bits>>b)&1==1 then
    for yy=0,sh-1 do for xx=0,sw-1 do
     rawpix(x+b*sw+xx,y+(r-1)*sh+yy,c)
    end end
   end
  end
 end
end

function print(s,x,y,c)
 s=tostr(s)
 if y==nil and x~=nil then c=x x=nil end
 if x then curx=flr(x) cury=flr(y) end
 c=col_or_pen(c)
 local px=curx-camx local py=cury-camy
 local sx=px
 local wide,tall=false,false
 local col=__dpal[flr(c)&15]&15
 local i=1
 local n=#s
 while i<=n do
  local ch=ord(s,i)
  if ch==10 then
   px=sx py+=tall and 12 or 6
  elseif ch==12 then -- \f set colour
   i+=1 col=__dpal[tonum("0x"..sub(s,i,i))]&15
  elseif ch==6 then -- \^ command
   i+=1
   local cmd=sub(s,i,i)
   if cmd=="w" then wide=true
   elseif cmd=="t" then tall=true
   elseif cmd=="p" then wide=true tall=true
   elseif cmd=="-" then
    i+=1 local cc=sub(s,i,i)
    if cc=="w" then wide=false elseif cc=="t" then tall=false elseif cc=="p" then wide=false tall=false end
   end
  elseif ch>=16 then
   glyph(ch,px,py,col,wide,tall)
   local adv=ch>=128 and 8 or 4
   px+=wide and adv*2 or adv
  end
  i+=1
 end
 if x==nil then cury+=6 end
 return px+camx
end

-- input --------------------------------------------------
function btn(i,p)
 if i==nil then
  local v=0
  for k=0,5 do if __btn[k] then v|=1<<k end end
  return v
 end
 if p and p>0 then return false end
 return __btn[flr(i)]==true
end

function btnp(i,p)
 if i==nil then
  local v=0
  for k=0,5 do if btnp(k) then v|=1<<k end end
  return v
 end
 if p and p>0 then return false end
 i=flr(i)
 local h=__hold[i] or 0
 if not __btn[i] then return false end
 if h==1 then return true end
 return h>15 and (h-15)%4==0
end

function __setbtn(mask)
 for k=0,5 do
  local d=((mask>>k)&1)==1
  __btn[k]=d
  if d then __hold[k]=(__hold[k] or 0)+1 else __hold[k]=0 end
 end
end

-- misc ---------------------------------------------------
local seed=0x1234.5678
function srand(s) seed=(s or 0)+0x9e37.79b9 end
function rnd(x)
 if type(x)=="table" then
  if #x==0 then return nil end
  return x[flr(rnd(#x))+1]
 end
 seed=(seed*0x0.f2a5+0x3.17e1)
 seed=bxor(seed,seed<<5)
 seed=bxor(seed,lshr(seed,3))
 local f=seed&0x0.ffff
 return f*(x or 1)
end

function t() return __frame/__fps end
time=t
function stat(n)
 if n==7 then return __fps end
 return 0
end

-- no audio: sfx/music calls are logged so tests can check them
function sfx(n,ch,off)
 add(__log,"sfx "..tostr(n)..((ch and ch>=0) and (" ch"..tostr(ch)) or "")..(off and (" @"..tostr(off)) or ""))
end
function music(n)
 add(__log,"music "..tostr(n))
end
__menu={}
function menuitem(i,label,fn)
 if label then __menu[i]={label,fn} else __menu[i]=nil end
end
function extcmd() end
function flip() end
function reset() camera() clip() pal() fillp() color(6) end
local cdata={}
function cartdata() end
function dget(i) return cdata[i] or 0 end
function dset(i,v) cdata[i]=v end
function printh(s) __pyprint(tostr(s)) end
