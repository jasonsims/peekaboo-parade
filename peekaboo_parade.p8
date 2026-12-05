pico-8 cartridge // http://www.pico-8.com
version 41
__lua__
-- peekaboo parade
-- find all your hiding friends!

-- sprite and sfx names in this
-- source are swapped for numbers
-- by tools/build.py

-- game state lives in globals that are
-- (re)set by new_game() and enter_room();
-- the --$lint hints tell the shrinko8
-- linter that this is on purpose.
--$lint: spot_hit

-- animals, in hud order:
-- body,step,face,voice,hop,speed,waddle
adat=split("42,44,5,1,2,10,0|46,64,16,2,5,14,0|66,68,21,3,2,8,0|70,72,32,4,1,8,1|74,76,37,5,1,8,1|78,96,48,6,2,12,0|98,100,53,7,1,8,0|102,104,196,8,1,16,0|106,108,197,9,3,20,0","|")
-- rooms 0-8: ground colour,ambient fx,animal
rdat=split("3,6,3;11,1,2;7,2,4;11,3,5;11,0,1;11,6,6;15,4,8;11,0,7;3,5,9",";")
-- outline offsets
odirs={{-1,0},{1,0},{0,-1},{0,1}}
-- shadow colour for each ground colour
shade={[11]=3,[3]=1,[7]=6,[15]=9}
-- woods at dusk: colour 1-15 -> tint
night=split("1,1,1,5,1,13,6,13,4,9,3,13,1,13,4")
fw_cols=split("8,9,10,11,12,14,7")

function _init()
 -- secret palette: softer greens
 pal({[11]=139,[3]=131},1)
 idpal,blk,sil={},{},{}
 for i=0,15 do
  idpal[i]=i blk[i]=0 sil[i]=13
 end
 for i=1,9 do
  adat[i]=split(adat[i])
  rdat[i]=split(rdat[i])
 end
 music_on=true
 -- onesie colours (blue, green, pink,
 -- red, purple): the mirror in the
 -- house picks one, and it's saved
 cartdata("peekaboo_parade")
 kcol,kpals=dget(0),{}
 for s in all(split("12,1|11,3|14,2|8,2|13,1","|")) do
  local v=split(s)
  add(kpals,{[12]=v[1],[1]=v[2]})
 end
 menuitem(1,"music on/off",function()
  music_on=not music_on
  music(music_on and 0 or -1,0,3)
 end)
 mode,fr,tt=0,0,0
 music(0,0,3)
end

-- ===================================== game setup
--$lint: func::_init
function new_game()
 mode=1
 parts,hist,anims,spots,parade,amb,fx_star={},{},{},{},{},{},{}
 found,score,shown=0,0,0
 idle_t,hint_t,call_t,party,bump_cd,armed=0,0,0,nil,0
 inside,door_t,mir_on=false,0
 ball={x=88,y=84,vx=0,vy=0,z=0,vz=0}
 for s in all(split("0,2,2,130,6;0,6,2,132,4;0,5,5,110,1;1,2,2,128,1;1,6,2,128,1;1,4,5,128,1;2,2,2,134,6;2,5,2,136,1;2,3,5,134,6;3,6,2,138,1;3,6,5,110,1;3,1,6,138,1;4,5,3,110,1;4,3,5,110,1;4,6,6,140,3;5,3,2,140,3;5,6,3,142,2;5,3,5,110,1;6,4,2,162,0;6,4,4,162,0;6,5,6,128,1;7,6,2,142,2;7,3,4,160,7;7,2,6,110,1;8,5,1,164,2;8,5,4,166,5;8,2,5,164,2",";")) do
  local v=split(s)
  local ri=v[1]
  add(spots,{
   x=ri%3*128+v[2]*16,
   y=ri\3*128+v[3]*16,
   n=v[4],top=v[5],ri=ri,
   wig=0,cd=0,peek=0,tt=60+rnd(60),
   gl=rnd(200)})
 end
 for ri=0,8 do
  local id=rdat[ri+1][3]
  local c={}
  for s in all(spots) do
   if (s.ri==ri) add(c,s)
  end
  -- tutorial: until the puppy has been
  -- found 3 times, it's in the bush next
  -- to the start (home's first spot in
  -- row-by-row order, see rooms.txt)
  local s=ri==4 and dget(1)<3 and c[1] or rnd(c)
  local d=adat[id]
  local a={id=id,n=d[1],n2=d[2],face=d[3],
   voice=d[4],hop=d[5],spd=d[6],wad=d[7],
   -- voice length in frames, from the
   -- sfx header: speed*len/2
   vlen=max(8,peek(0x3241+68*d[4])*peek(0x3242+68*d[4])\2),
   st=0,t=0,x=s.x+8,y=s.y+15,z=0,
   wt=0,fx=false,hb=0,jump=0,spot=s}
  s.ani=a
  anims[id]=a
 end
 p={x=160,y=190,d=3,wt=0}
 rx,ry,camx,camy=1,1,128,128
 trans=nil
 enter_room()
end

-- ===================================== helpers
function dist(ax,ay,bx,by)
 local dx,dy=(ax-bx)/16,(ay-by)/16
 return sqrt(dx*dx+dy*dy)*16
end

function room_of(x,y)
 return flr(y/128)*3+flr(x/128)
end

function tile(x,y)
 local i=y\128*3+x\128
 return mget(i%8*16+x%128\8,i\8*16+y%128\8)
end

function solid(x,y)
 -- in the house: walls all round, and
 -- the doorway in the middle at the bottom
 if (inside) return x<7 or x>120 or y<53 or y>125 and abs(x-64)>10
 if (x<0 or y<0 or x>=384 or y>=384) return true
 -- rooms only connect through the
 -- openings in the middle of each edge
 local lx,ly=x%128,y%128
 if ((lx<2 or lx>125) and (ly<48 or ly>79)) return true
 if ((ly<2 or ly>125) and (lx<48 or lx>79)) return true
 return fget(tile(x,y),0)
end

function spot_at(x,y)
 for s in all(spots) do
  if x+4>=s.x+1 and x-5<=s.x+14
  and y-1>=s.y+6 and y-5<=s.y+14 then
   return s
  end
 end
end

function hit(x,y)
 for px=x-5,x+4,4.5 do
  if (solid(px,y-5) or solid(px,y-1)) return true
 end
 return not inside and spot_at(x,y)
end

function try(dx,dy)
 local nx,ny=p.x+dx,p.y+dy
 local h=hit(nx,ny)
 if not h then
  p.x,p.y=nx,ny
  return true
 end
 if (type(h)=="table") search(h)
end

-- walk with corner sliding, so
-- small kids never snag on trees
function walk(dx,dy)
 if dx~=0 and not try(dx,0) and dy==0 then
  for k=1,7 do
   if not hit(p.x+dx,p.y-k) then try(0,-1) break end
   if not hit(p.x+dx,p.y+k) then try(0,1) break end
  end
 end
 if dy~=0 and not try(0,dy) and dx==0 then
  for k=1,7 do
   if not hit(p.x-k,p.y+dy) then try(-1,0) break end
   if not hit(p.x+k,p.y+dy) then try(1,0) break end
  end
 end
end

function part(x,y,dx,dy,life,k,c,g)
 return add(parts,{x=x,y=y,dx=dx,dy=dy,
  t=0,life=life,k=k,c=c,g=g or 0})
end

function burst(x,y,n,k,c,spd,up)
 for _=1,n do
  local a=rnd()
  local s=(spd or 1)*(0.5+rnd())
  part(x,y,cos(a)*s,sin(a)*s-(up or 0),
   20+rnd(20),k,c and rnd(c) or 7,0.05)
 end
end

-- star that flies to the counter
function give_stars(x,y,n)
 for i=1,n do
  local a=rnd()
  add(fx_star,{x=x-camx,y=y-camy,
   dx=cos(a)*2,dy=sin(a)*2-1,t=-i*3})
 end
end

function hidden_here()
 for a in all(anims) do
  if (a.st==0 and not inside and a.spot.ri==room_of(p.x,p.y-3)) return a
 end
end

-- nearest room with a friend still hiding
function hint_dir()
 local best,bd=nil,99
 for a in all(anims) do
  if a.st==0 then
   local ri=a.spot.ri
   local d=abs(ri%3-rx)+abs(ri\3-ry)
   if (d<bd) best,bd=ri,d
  end
 end
 if (not best or bd==0) return
 local tx,ty=best%3,best\3
 if (tx~=rx) return sgn(tx-rx),0
 return 0,sgn(ty-ry)
end

-- ===================================== actions
function search(s)
 spot_hit=true
 if (s.cd>0) return
 s.cd,s.wig=30,16
 local cx,cy=s.x+8,s.y+8
 burst(cx,cy,6,1,{3,11,9})
 local a=s.ani
 if not s.done and a then
  s.done=true
  find(a)
  return
 end
 sfx(10)
 if (s.done) return
 s.done=true
 -- empty spot: still a surprise!
 sfx(11)
 local r=rnd()
 if r<0.4 then
  add(amb,{k=1,x=cx,y=cy-4,t=0,flee=true,ph=rnd(),col=rnd({10,14,12,7})})
 elseif r<0.7 then
  add(amb,{k=2,x=cx,y=cy-4,t=0,flee=true,dx=rnd({-1,1})})
 else
  burst(cx,cy-4,14,2,{8,14,10,7},1.5,1)
 end
 give_stars(cx,cy-4,2)
end

function find(a)
 a.st,a.t,a.sx,a.sy=1,0,a.x,a.y
 a.answer=nil
 if (a.id==1 and dget(1)<3) dset(1,dget(1)+1)
 found+=1
 idle_t,hint_t=0,0
 -- music has channels 0-1: voices
 -- always get 3, jingles/calls 2
 sfx(a.voice,3)
 sfx(12,2)
 burst(a.x,a.y-8,10,3,{8,14},1.2,1)
 give_stars(a.x,a.y-8,10)
end

function do_call()
 if (call_t>0) return
 call_t=40
 sfx(13,2)
 for i=0,2 do
  part(p.x-4+i*4,p.y-16,(i-1)*0.3,-0.6,40+i*6,4,rnd({8,12,14,10}))
 end
 local a=hidden_here()
 if a then
  -- the hiding friend answers!
  a.answer=24
 else
  -- everyone in the parade sings, one
  -- after another so each voice is heard
  local d=8
  for b in all(parade) do
   b.sing=d
   d+=b.vlen+4
  end
  hint_t=150
 end
end

-- ===================================== update
function _update60()
 fr=(fr+1)%0x7080
 if mode==0 then
  tt=(tt+1)%0x7080
  if (tt>20 and btnp()>0) new_game() sfx(14)
  return
 end
 if (door_t>0) door_t-=1
 if trans then upd_trans() else upd_player() end
 upd_anims()
 if inside then upd_house() else upd_spots() end
 upd_parts()
 upd_amb()
 -- patience hint
 -- counters wrap: pico-8 numbers overflow
 -- at 32767. 0x7080 (28800) divides by
 -- every period we use, so no hiccups.
 idle_t=(idle_t+1)%4800
 if idle_t%2400==0 and found<9 then
  hint_t=180
  local a=hidden_here()
  if (a) a.answer=1
 end
 if (hint_t>0) hint_t-=1
 -- the party
 if found==9 and not party then
  local ok=true
  for a in all(anims) do
   if (a.st<3) ok=false
  end
  if ok then
   party=0
   if (music_on) music(8,0,3)
  end
 end
 if party then
  party+=1
  if (party>=1200) party=400
  if party%18==0 and party<400 then
   add(amb,{k=3,x=camx+16+rnd(96),y=camy+128,
    ty=camy+20+rnd(50),t=0})
  end
  if party%40==0 then
   -- everyone hops (quietly, the fanfare is playing)
   for i,b in ipairs(parade) do b.sing,b.quiet=i*4,true end
  end
  if (party<420 and party%4==0) part(camx+rnd(128),camy+8,rnd(0.6)-0.3,0.5+rnd(0.3),260,12,rnd(fw_cols))
  if (party==330 and music_on) music(0,0,3)
  -- play again: only after the card is
  -- up and the button was let go, so a
  -- held or mashed button can't skip it
  if (party>200 and not (btn(4) or btn(5))) armed=true
  if armed and (btnp(4) or btnp(5)) then
   new_game()
   if (music_on) music(0,0,3)
  end
 end
end

function upd_player()
 -- never get stuck inside anything
 if hit(p.x,p.y) then
  for r=1,24 do
   for a=0,7 do
    local nx,ny=p.x+cos(a/8)*r,p.y+sin(a/8)*r
    if (not hit(nx,ny)) p.x,p.y=nx,ny return
   end
  end
 end
 local dx,dy=0,0
 if (btn(0)) dx=-1
 if (btn(1)) dx=1
 if (btn(2)) dy=-1
 if (btn(3)) dy=1
 if (call_t>0) call_t-=1
 if (bump_cd>0) bump_cd-=1
 if ((btnp(4) or btnp(5)) and not party) do_call()
 if dx==0 and dy==0 then
  p.wt=0
  return
 end
 if dx~=0 then
  p.d=dx<0 and 0 or 1
 else
  p.d=dy<0 and 2 or 3
 end
 if dx~=0 and dy~=0 then
  dx*=0.75 dy*=0.75
 end
 local ox,oy=p.x,p.y
 spot_hit=false
 walk(dx,dy)
 if p.x~=ox or p.y~=oy then
  p.wt=(p.wt+1)%0x7080
  -- (the parade waits outside the house)
  if not inside then
   add(hist,{p.x,p.y},1)
   if (#hist>140) deli(hist)
   step_fx()
  end
 elseif bump_cd==0 and not spot_hit and not inside then
  bump_cd=24
  local bx,by=p.x+dx*7,p.y-3+dy*5
  local f=fget(tile(bx,by))
  if f&4>0 then
   burst(bx,by,5,5,{12,7},0.8,1)
   sfx(15)
  else
   burst(bx,by,3,1,{3,11})
   sfx(16)
  end
 end
 if inside then
  if (p.y>126) go_house(false)
  return
 end
 -- walk up into the front door, only
 -- from the doorstep (not at the end:
 -- the party is outside)
 if (dy<0 and abs(p.x-160)<6 and abs(p.y-180)<4 and found<9) go_house(true) return
 local ri=room_of(p.x,p.y-3)
 -- go up before the face bar can cover
 -- more than ~2/3 of the kid in a top exit
 if (ry>0 and p.y-camy<18 and abs(p.x-camx-64)<16) ri-=3
 if (ri~=ry*3+rx) start_trans(ri%3,ri\3)
end

function step_fx()
 if (p.wt%10~=0) return
 local f,ri=fget(tile(p.x,p.y-1)),room_of(p.x,p.y)
 -- footprints in sand, snow, path
 -- (not in the dusk woods: particles skip the tint)
 if f&16>0 and ri~=8 then
  part(p.x-2+(p.wt\10%2)*3,p.y-1,0,0,90,6,
   (f&32==0 and rdat[ri+1][1]==7) and 6 or 9)
 elseif f&8>0 then
  -- flowers puff petals
  burst(p.x,p.y-2,3,2,{14,7,10},0.6,0.6)
 else
  part(p.x+rnd(4)-2,p.y-1,0,-0.2,12,7,6)
 end
end

-- in or out of the house at home
function go_house(i)
 inside,door_t,parts,mir_on=i,12,{},true
 sfx(22,2)
 if i then
  p.x,p.y,p.d=64,121,2
 else
  p.x,p.y,p.d=160,186,3
 end
end

function upd_house()
 -- walk up to the mirror (or call in
 -- front of it) for a new onesie colour
 local at=p.y<61 and abs(p.x-96)<9
 if at and (not mir_on or btnp(4) or btnp(5)) then
  kcol=(kcol+1)%#kpals
  dset(0,kcol)
  sfx(24,2)
  burst(96,28,12,2,{7,12,14,10},1)
 end
 mir_on=at
 -- walk into the ball to kick it
 local b=ball
 local d=dist(b.x,b.y,p.x,p.y)
 if d<9 then
  d=max(d,1)
  b.vx,b.vy=(b.x-p.x)/d*2.2,(b.y-p.y)/d*2.2
  if (b.z<1) b.vz=1.6 sfx(23,2)
 end
 b.x+=b.vx b.y+=b.vy
 if b.x<11 or b.x>117 then
  b.vx*=-0.8 b.x=mid(11,b.x,117)
 end
 if b.y<56 or b.y>122 then
  b.vy*=-0.8 b.y=mid(56,b.y,122)
 end
 b.vx*=0.98 b.vy*=0.98
 b.vz-=0.12 b.z+=b.vz
 if b.z<0 then
  -- bounce, smaller each time
  b.z,b.vz=0,b.vz<-0.6 and -b.vz*0.55 or 0
 end
end

function start_trans(nx,ny)
 trans={t=0,fx=camx,fy=camy,dx=nx-rx,dy=ny-ry}
 rx,ry=nx,ny
 sfx(17)
end

function upd_trans()
 local tr=trans
 tr.t+=1
 local k=tr.t/30
 k=k*k*(3-2*k)
 camx=tr.fx+tr.dx*128*k
 camy=tr.fy+tr.dy*128*k
 -- up from y 18 to the bottom of the room
 -- above; down to y 40, clear of the bar
 local nx,ny=p.x+tr.dx*0.6,p.y+tr.dy*(tr.dy<0 and 1.3 or 1.2)
 if (not hit(nx,ny)) p.x,p.y=nx,ny
 p.wt=(p.wt+1)%0x7080
 add(hist,{p.x,p.y},1)
 if (#hist>140) deli(hist)
 if tr.t>=30 then
  trans=nil
  camx,camy=rx*128,ry*128
  enter_room()
 end
end

--$lint: func::_init
function enter_room()
 local ri=ry*3+rx
 local fx=rdat[ri+1][2]
 -- keep creatures that are fleeing a spot
 for c in all(amb) do
  if (not c.flee and c.k~=3) del(amb,c)
 end
 local ox,oy=rx*128,ry*128
 if fx==1 then
  for _=1,4 do
   add(amb,{k=1,x=ox+20+rnd(88),y=oy+24+rnd(80),t=0,ph=rnd(),col=rnd({10,14,12,7})})
  end
 end
 -- water tiles for ripples and waves
 water,shore={},{}
 for ty=0,15 do
  for tx=0,15 do
   local x,y=ox+tx*8,oy+ty*8
   if fget(tile(x,y))&4>0 then
    add(water,{x,y})
    -- land to the right or above: foam
    if (fget(tile(x+8,y))&4==0 and tx<15) add(shore,{x+7,y,0})
    if (fget(tile(x,y-8))&4==0 and ty>0) add(shore,{x,y+3,1})
   end
  end
 end
 if fx==2 or fx==5 then
  for _=1,fx==2 and 40 or 14 do
   add(amb,{k=fx==2 and 4 or 5,x=ox+rnd(128),y=oy+rnd(128),t=rnd(100),ph=rnd()})
  end
 end
end

function upd_anims()
 local px,py=p.x,p.y
 for a in all(anims) do
  a.t+=1
  if (a.hb>0) a.hb-=1
  if a.st==1 then
   -- pop out of the hiding spot
   local k=min(a.t/40,1)
   a.y=a.sy+k*10
   a.z=-sin(k/2)*22
   if a.t>=50 then
    a.st,a.z=2,0
    add(parade,a)
    a.slot=#parade
    a.hb=20
   end
  elseif a.st>=2 then
   local h=hist[min(a.slot*14,#hist)]
   local tx,ty=px,py
   if (h) tx,ty=h[1],h[2]
   if (#hist<a.slot*14) tx-=(a.slot*14-#hist)*(p.d==1 and 1 or p.d==0 and -1 or 0)
   local dx,dy=tx-a.x,ty-a.y
   local d=dist(tx,ty,a.x,a.y)
   if a.st==2 then
    -- run to its place in the parade
    if d<2 then
     a.st=3
    else
     local s=min(2,d)/d
     a.x+=dx*s a.y+=dy*s
    end
    a.wt=(a.wt+1)%0x7080
   else
    a.x,a.y=tx,ty
    if (d>0.1) a.wt=(a.wt+1)%0x7080
   end
   if (abs(dx)>0.2) a.fx=dx<0
  end
  -- hops: walking, singing, partying
  if a.st>=2 then
   local z=0
   if (a.wt>0 and (p.wt>0 or a.st==2)) z=abs(sin(a.wt/a.spd/2))*a.hop
   if a.sing then
    a.sing-=1
    if a.sing==0 then
     if (not a.quiet) sfx(a.voice,3)
     a.jump=16
     part(a.x,a.y-16,0,-0.5,40,4,a.id%2==0 and 14 or 12)
     a.sing=nil
    end
   end
   if (a.st==3 and p.wt==0 and a.jump==0 and rnd()<0.003) a.jump=16
   if a.jump>0 then
    a.jump-=1
    z=-sin(a.jump/32)*8
   end
   a.z=z
  end
  if a.answer and a.st==0 then
   a.answer-=1
   if a.answer==0 then
    a.answer=nil
    local s=a.spot
    sfx(a.voice,3)
    s.wig,s.peek=30,60
    part(s.x+8,s.y,0,-0.5,50,4,8)
   end
  end
 end
end

function upd_spots()
 local here=ry*3+rx
 for s in all(spots) do
  if (s.wig>0) s.wig-=1
  if (s.cd>0) s.cd-=1
  if (s.peek>0) s.peek-=1
  s.gl-=1
  if (s.gl<0) s.gl=150+rnd(150)
  local a=s.ani
  if a and a.st==0 and s.ri==here and not trans then
   s.tt-=1
   if s.tt<=0 then
    -- tell: wiggle more often when you're close
    local d=dist(p.x,p.y,s.x+8,s.y+8)
    s.wig=20
    s.tt=40+min(d,120)*1.5+rnd(40)
    if (rnd()<0.35 or hint_t>0) s.peek=56
    if (d<70) sfx(10)
    burst(s.x+8,s.y+4,2,1,{3,11})
   end
  end
 end
end

function upd_parts()
 for q in all(parts) do
  q.t+=1
  q.x+=q.dx q.y+=q.dy q.dy+=q.g
  if (q.k==4 or q.k==12) q.x+=sin(q.t/30)*0.3
  if (q.t>q.life) del(parts,q)
 end
 for s in all(fx_star) do
  s.t+=1
  if s.t>0 then
   if s.t>14 then
    -- home in on the counter
    local dx,dy=104-s.x,4-s.y
    local d=max(1,sqrt(dx*dx+dy*dy))
    s.dx+=dx/d*0.6 s.dy+=dy/d*0.6
    s.dx*=0.9 s.dy*=0.9
    if d<5 then
     del(fx_star,s)
     score+=1
     shown=8
     sfx(18,-1,min(score%16,15),1)
    end
   else
    s.dx*=0.92 s.dy*=0.92
   end
   s.x+=s.dx s.y+=s.dy
  end
 end
 if (shown>0) shown-=1
 -- ambient spawns (not mid-scroll: the
 -- water list still belongs to the old room)
 if (trans) return
 local ri=ry*3+rx
 local fx=rdat[ri+1][2]
 local ox,oy=rx*128,ry*128
 if fx==6 and fr%40==0 then
  part(ox+rnd(128),oy+8,rnd(0.4)-0.2,0.3,300,8,rnd({9,4,10}))
 end
 if (fx==3 or fx==4) and #water>0 and fr%(fx==3 and 50 or 12)==0 then
  local w=rnd(water)
  part(w[1]+4,w[2]+4,0,0,40,9,fx==3 and 7 or 7)
 end
end

function upd_amb()
 for c in all(amb) do
  c.t+=1
  if c.k==1 then
   -- butterfly
   c.x+=sin(c.t/90+c.ph)*0.5
   c.y+=cos(c.t/70+c.ph)*0.3-(c.flee and 0.4 or 0)
  elseif c.k==2 then
   -- bird flies off
   c.x+=c.dx*1.5 c.y-=1
  elseif c.k==3 then
   -- firework rocket
   c.y-=2.5
   if c.y<c.ty then
    del(amb,c)
    local col=rnd(fw_cols)
    part(c.x,c.y,0,0,7,11,7)
    for i=1,28 do
     local a=i/28
     local v=1.2+rnd(0.5)
     part(c.x,c.y,cos(a)*v,sin(a)*v,40+rnd(20),10,col,0.03)
    end
    sfx(19)
   end
  elseif c.k==4 then
   -- snow
   c.y+=0.3 c.x+=sin(c.t/120+c.ph)*0.2
   if (c.y>ry*128+128) c.y=ry*128
  elseif c.k==5 then
   -- firefly
   c.x+=cos(c.t/200+c.ph)*0.3
   c.y+=sin(c.t/150+c.ph)*0.2
  end
  if (c.flee and c.t>200) del(amb,c)
 end
end

-- ===================================== draw
function _draw()
 if mode==0 then
  draw_title()
  return
 end
 if inside then
  draw_house()
 else
  draw_world()
 end
 camera()
 clip()
 if door_t>0 then
  -- doorway: black, then fade in
  fillp(door_t>8 and 0 or door_t>4 and 0x5a5a.8 or 0x7d7d.8)
  rectfill(0,0,127,127,0)
  fillp()
 end
 draw_hud()
end

function draw_world()
 -- clearing to the ground colour is much
 -- cheaper than filling it (cpu at 60fps)
 local ri=ry*3+rx
 local g=rdat[ri+1][1]
 cls(trans and 0 or ri==8 and night[g] or g)
 camera(camx,camy)
 draw_rooms(false)
 -- waves lap at the shore
 if rdat[ry*3+rx+1][2]==4 and not trans then
  for w in all(shore) do
   local o=(sin(t()/3+w[1]/97+w[2]/61)+1)*1.6
   if w[3]==0 then
    line(w[1]-o,w[2],w[1]-o,w[2]+7,7)
   else
    line(w[1],w[2]+o,w[1]+7,w[2]+o,7)
   end
  end
 end
 -- footprints under everyone
 for q in all(parts) do
  if (q.k==6) pset(q.x,q.y,q.c) pset(q.x+1,q.y,q.c)
 end
 draw_actors()
 draw_rooms(true)
 draw_air()
end

-- the room is drawn from a list of shapes
-- (r rect, o oval, c circle, l line, f fill
-- pattern): far fewer tokens than calls
dr={r=rectfill,o=ovalfill,c=circfill,l=line,f=fillp}
function draw_house()
 -- wood floor
 cls(9)
 for i=0,9 do
  local y=46+i*8
  line(0,y,127,y,4)
  for x=i%2*24,127,48 do line(x,y,x,y+7,4) end
 end
 -- striped wallpaper and skirting, window,
 -- rug, side walls, the doorway out, mirror
 for s in all(split("f,0x7777|r,0,0,127,43,0xfe|f,0|r,0,43,127,45,4|l,0,46,127,46,2|r,14,17,40,37,4|r,16,19,38,35,12|c,22,24,3,7|c,26,23,3,7|l,27,19,27,35,4|l,16,27,38,27,4|o,28,66,100,104,8|o,34,70,94,100,14|r,0,46,5,127,2|r,122,46,127,127,2|r,0,124,127,127,2|r,54,120,74,127,8|r,83,13,109,45,4|r,85,15,107,43,9|r,87,17,105,41,6","|")) do
  local v=split(s)
  dr[v[1]](unpack(v,2))
 end
 -- the kid in the mirror
 clip(87,17,19,25)
 ospr(p.d==3 and 10 or 6,p.x-8,22,p.d==0,kpals[kcol+1])
 line(89,34,98,25,7)
 clip()
 -- ball and kid, back to front
 local b=ball
 if (b.y<p.y) draw_ball()
 draw_player()
 if (b.y>=p.y) draw_ball()
 draw_air()
end

function draw_ball()
 local b=ball
 local x,y=b.x,b.y-5-b.z
 fillp(0b1010010110100101.1)
 ovalfill(b.x-4,b.y-1,b.x+3,b.y+1,2)
 fillp()
 circfill(x,y,5,0)
 circfill(x,y,4,8)
 rectfill(x-4,y,x+4,y,7)
 pset(x-2,y-2,7)
end

function room_tint(ri,on)
 if (ri==8) pal(on and night or idpal)
end

function draw_rooms(canopy)
 for ri=0,8 do
  local wx,wy=ri%3*128,ri\3*128
  if abs(wx-camx)<128 and abs(wy-camy)<128 then
   local mx,my=ri%8*16,ri\8*16
   clp(wx-camx,wy-camy,128,128)
   room_tint(ri,true)
   if canopy then
    map(mx,my,wx,wy,16,16,2)
   else
    if (trans) rectfill(wx,wy,wx+127,wy+127,rdat[ri+1][1])
    map(mx,my,wx,wy,16,16)
    -- water sparkle (only rooms with water)
    local fx=rdat[ri+1][2]
    if fx==3 or fx==4 then
     if (fr%60<30) pal(7,12)
     map(mx,my,wx,wy,16,16,4)
     pal(7,7)
    end
   end
   room_tint(ri,false)
  end
 end
 clip()
end

-- clip, clamped to the screen
function clp(x,y,w,h)
 local x2,y2=min(x+w,128),min(y+h,128)
 x,y=max(x,0),max(y,0)
 clip(x,y,max(x2-x,0),max(y2-y,0))
end

function ospr(n,x,y,fx,c)
 pal(blk)
 spr(n,x-1,y,2,2,fx)
 spr(n,x+1,y,2,2,fx)
 spr(n,x,y-1,2,2,fx)
 spr(n,x,y+1,2,2,fx)
 pal(idpal)
 pal(c or idpal)
 spr(n,x,y,2,2,fx)
 pal(idpal)
end

function shadow(x,y,w)
 fillp(0b1010010110100101.1)
 -- flag 32: path tiles
 ovalfill(x-w,y-2,x+w-1,y+1,inside and 2 or shade[fget(tile(x,y-2))&32>0 and 15 or rdat[room_of(x,y-2)+1][1]] or 1)
 fillp()
end

function draw_actors()
 local l={}
 for s in all(spots) do
  if (abs(s.x-camx-56)<74 and abs(s.y-camy-56)<74) add(l,{s.y+15,s,1})
 end
 for a in all(anims) do
  if (a.st>0 and abs(a.x-camx-64)<76 and abs(a.y-camy-64)<84) add(l,{a.y,a,2})
 end
 add(l,{p.y,p,3})
 for c in all(amb) do
  if (c.k<=2 and abs(c.x-camx-64)<72) add(l,{c.y+16,c,4})
 end
 -- insertion sort by y
 for i=2,#l do
  local j=i
  while j>1 and l[j-1][1]>l[j][1] do
   l[j],l[j-1]=l[j-1],l[j]
   j-=1
  end
 end
 for e in all(l) do
  local o,k=e[2],e[3]
  if k==1 then draw_spot(o)
  elseif k==2 then draw_anim(o)
  elseif k==3 then draw_player()
  else draw_critter(o) end
 end
end

function draw_spot(s)
 local a=s.ani
 local wx=s.wig>0 and sin(s.wig/8)*1.5 or 0
 -- a hiding friend peeks out
 if a and a.st==0 then
  local up=0
  if (s.peek>0) up=min(min(s.peek,56-s.peek),8)
  if a.id==1 then
   -- the puppy's tail always sticks out
   clp(s.x-camx-8,s.y-camy,10,16)
   ospr(fr%30<15 and a.n or a.n2,s.x-7,s.y+1,false)
   clip()
  end
  if up>0 then
   clp(s.x-camx,0,16,s.y-camy+s.top+2)
   ospr(a.n,s.x,s.y+s.top+4-up,s.x+8<p.x)
   clip()
  end
 end
 ospr(s.n,s.x+wx,s.y,false)
 -- glint marks spots you haven't checked
 if not s.done and s.gl<12 then
  spr(245,s.x+4+(s.ri*5)%8,s.y+s.top-3)
 end
end

function draw_anim(a)
 local fr2=a.wt%a.spd<a.spd/2
 local x,y=a.x-8,a.y-15-a.z
 if (a.wad==1 and a.wt>0 and p.wt>0) x+=sin(a.wt/a.spd)*0.8
 if (a.st==3 or a.st==2) shadow(a.x,a.y,4)
 ospr(fr2 and a.n or a.n2,x,y,a.fx)
 if a.st==1 then
  -- "!" when found
  spr(242,a.x-4,y-10+sin(a.t/20))
 end
end

function draw_player()
 local n,fx=6,false
 local ph=p.wt\8%4
 if p.d==2 then
  n=10
  if (ph==1 or ph==3) n=12 fx=ph==3
 elseif p.d==3 then
  if (ph==1 or ph==3) n=8 fx=ph==3
 else
  n=ph%2==1 and 38 or 14
  fx=p.d==0
 end
 if (call_t>10 or (party and party%40<20)) n,fx=40,false
 local bob=(ph%2==1) and 1 or 0
 shadow(p.x,p.y,5)
 ospr(n,p.x-8,p.y-16-bob,fx,kpals[kcol+1])
end

function draw_critter(c)
 if c.k==1 then
  ospr1((c.t\5)%2==0 and 246 or 247,c.x-4,c.y-4,false,false,c.col)
 else
  spr((c.t\4)%2==0 and 248 or 249,c.x-4,c.y-4,1,1,c.dx<0)
 end
end

function draw_air()
 -- fireflies and snow
 for c in all(amb) do
  if c.k==3 then
   pset(c.x,c.y,7) pset(c.x,c.y+1,10) pset(c.x,c.y+2,9) pset(c.x,c.y+4,8)
  elseif c.k==4 then
   pset(c.x,c.y,7)
  elseif c.k==5 then
   local on=sin(c.t/80+c.ph)>-0.2
   if on then
    circfill(c.x,c.y,1,(c.t\10)%2==0 and 10 or 11)
    pset(c.x,c.y,7)
   end
  end
 end
 for q in all(parts) do
  local k,x,y,c=q.k,q.x,q.y,q.c
  if k==1 or k==2 then
   pset(x,y,c)
   if (k==2) pset(x+1,y,c)
  elseif k==10 then
   -- firework spark: white hot, then colour
   local cc=q.t<5 and 7 or c
   if (q.t<24) rectfill(x,y,x+1,y+1,cc) else pset(x,y,cc)
  elseif k==11 then
   circfill(x,y,q.t+1,q.t<4 and 7 or 10)
  elseif k==12 then
   -- confetti flips as it falls
   rectfill(x,y,x+(q.t\6)%2,y+1-(q.t\6)%2,c)
  elseif k==3 then
   spr(241,x-4,y-4)
  elseif k==4 then
   print("♪",x-3,y-2,0)
   print("♪",x-4,y-3,c)
  elseif k==5 then
   circfill(x,y,1,c)
  elseif k==7 then
   if (q.t<8) pset(x,y,c)
  elseif k==8 then
   -- falling leaf
   pset(x+sin(q.t/40)*2,y,c)
   pset(x+sin(q.t/40)*2+1,y,c)
  elseif k==9 then
   -- ripple / wave foam
   local r=q.t/8
   if (q.t<30) circ(x,y,r,q.t<15 and 7 or 6)
  end
 end
end

function draw_hud()
 -- faces of friends to find
 rectfill(0,0,127,10,1)
 line(0,11,127,11,0)
 for i=1,9 do
  local a=anims[i]
  local x=2+(i-1)*10
  if a.st>0 then
   local b=a.hb>0 and -sin(a.hb/40)*3 or 0
   spr(a.face,x,1-b)
  else
   pal(sil)
   spr(a.face,x,1)
   pal(idpal)
  end
 end
 -- star counter
 local s=shown>0 and 1 or 0
 spr(240,96,1-s)
 local str=tostr(score)
 print(str,106,3,0)
 print(str,105,2,shown>0 and 10 or 7)
 -- flying stars
 for f in all(fx_star) do
  if (f.t>0) spr(240,f.x-4,f.y-4)
 end
 -- which way to go?
 if (hint_t>0 and (hint_t\15)%2==0 or hint_t>60) and not inside then
  local dx,dy=hint_dir()
  if dx then
   local b=sin(fr/30)*2
   local x,y=60+dx*54,64+dy*50
   if dx~=0 then
    ospr1(243,x+b*dx,y-4,dx<0,false)
   else
    ospr1(244,x,y+b*dy,false,dy<0)
   end
  end
 end
 if (party and party>120) draw_card()
end

function ospr1(n,x,y,fx,fy,c)
 pal(blk)
 for d in all(odirs) do
  spr(n,x+d[1],y+d[2],1,1,fx,fy)
 end
 pal(idpal)
 pal(10,c or 10)
 spr(n,x,y,1,1,fx,fy)
 pal(10,10)
end

function bigtext(s,x,y,c,wave)
 for i=1,#s do
  local ch="\^w\^t"..sub(s,i,i)
  local cx=x+(i-1)*9
  local cy=y+(wave and sin(t()/1.5+i/9)*2 or 0)
  for d in all(odirs) do
   print(ch,cx+d[1],cy+d[2],0)
  end
  print(ch,cx,cy,c[i%#c+1])
 end
end

function draw_card()
 local y=28+max(0,160-party)*2
 panel(8,y,115,y+72)
 print("you found",46,y+6,1)
 for i=1,9 do
  local a=anims[i]
  spr(a.face,15+(i-1)*11,y+15+sin(t()+i/9)*1.5)
 end
 -- one string per pass (5 prints, not 45)
 local w,cw="\^w\^teveryone!","\^w\^t"
 for i=1,9 do
  local k=fw_cols[i%6+1]+1
  cw..="\f"..sub("0123456789abcdef",k,k)..sub("everyone!",i,i)
 end
 local by=y+28+sin(t())*1.5
 for d in all(odirs) do print(w,26+d[1],by+d[2],0) end
 print(cw,26,by)
 spr(240,46,y+46)
 print(score,56,y+48,1)
 if (armed and fr%60<40) print("❎ play again",38,y+60,8)
end

-- ===================================== title
function draw_title()
 cls()
 camera(128,128)
 rectfill(128,128,255,255,11)
 map(64,0,128,128,16,16)
 camera()
 panel(14,6,113,52)
 bigtext("peekaboo",28,14,split("8,9,10,11,12,14,15"),true)
 bigtext("parade",37,31,split("12,14,8,9,10,11"),true)
 -- the parade marches along the road
 local x0=(tt*0.5)%270-30
 for i=9,0,-1 do
  local x=x0-i*15
  local wt=tt+i*5
  shadow2(x+8,78)
  if i==0 then
   ospr((tt\8)%2==0 and 14 or 38,x,62,false,kpals[kcol+1])
  else
   local a=adat[i]
   local z=abs(sin(wt/a[6]/2))*a[5]
   ospr((wt\8)%2==0 and a[1] or a[2],x,63-z,false)
  end
 end
 if tt%60<40 then
  rectfill(26,107,101,119,0)
  rect(26,107,101,119,7)
  print("press ❎ to play",32,111,7)
 end
end

function panel(x0,y0,x1,y1)
 rectfill(x1+1,y0+2,x1+2,y1+2,0)
 rectfill(x0+2,y1+1,x1,y1+2,0)
 rectfill(x0,y0,x1,y1,7)
 rect(x0,y0,x1,y1,0)
 rect(x0+2,y0+2,x1-2,y1-2,12)
end

function shadow2(x,y)
 fillp(0b1010010110100101.1)
 ovalfill(x-5,y-2,x+4,y+1,0)
 fillp()
end
__gfx__
000000000000000000000000000000000000000000ffff00000000a0a0a00000000000a0a0a00000000000a0a0a00000000000a0a0a0000000000a0a00000000
000000000000000000000000000000000000000004ffff4000000cacacac000000000cacacac000000000cacacac000000000cacacac00000000aacacc000000
000000000000000000000000000000000000000044f0f0440000cccccccc00000000cccccccc00000000cccaaccc00000000cccaaccc0000000acccccccc0000
000000000000000000000000000000000000000044ffff44000cccccccccc000000cccccccccc000000cccccccccc000000cccccccccc00000acccccccccc000
000000000000000000000000000000000000000004f00f40000cc111111cc000000cc111111cc000000ccccaacccc000000ccccaacccc000000ccccccc111000
000000000000000000000000000000000000000000feef00000c1ffffff1c000000c1ffffff1c000000cccccccccc000000cccccccccc00000accccccc1ff000
000000000000000000000000000000044000000000ffff00000c1f0ff0f1c000000c1f0ff0f1c000000ccccaacccc000000ccccaacccc000000cccccc1ff0f00
000000000000000000000000000000444400000000000000000c1f0ff0f1c000000c1f0ff0f1c000000cccccccccc000000cccccccccc000000cccccc1ff0f00
07e00e700000000888888888888888455400000090000009000c1effffe1c000000c1effffe1c0000001cccaaccc10000001cccaaccc1000000cccccc1feff00
07e00e700000008888888888888888845540000099000099000cc1f88f1cc000000cc1f88f1cc0000000cccccccc00000000cccccccc00000000ccccc1f88000
07e77e700000088e88e88e88e88e88e888800000999999990000cccccccc00000000cccccccc00000000cccaaccc00000000cccaaccc000000000ccccccc0000
077777700000888888888888888888888888800090999909000fcaaaaaacf000000fcaaaaaacf000000fccccccccf000000fccccccccf00000000ccaaacf0000
07077070000888e88e88e88e88e88e88e88e8800099779900000caaaaaac00000000caaaaaac00000000cccaaccc00000000cccaaccc000000a0cccaaac00000
077ee77000888888888888888888888888888880077777700000ccaaaacc00000000ccaaaacc00000000cccccccc00000000cccccccc00000cccccccaac00000
007777000888e88e88e88e88e88e88e88e88e888007007000000ccc00ccc00000000ccc00cc700000000ccc00ccc00000000ccc00ccc0000000000cc0cc00000
000000008888888888888888888888888888888800000000000cc700007cc000000cc70000000000000ccc0000ccc000000ccc000000000000000cc70cc70000
001111004444444444444444444444444444444400aaaa0000000a0a00000000000000a0a0a00000000000000000000000000000000000000000000000000000
01111110044444444444444444444444444444400aaaaaa00000aacacc00000000000cacacac0000000000000000000000000000000000000000000000770000
1177771100ffffffffffffffffffffffffffff00aa0aa0aa000acccccccc00000000cccccccc0000000000000000000000000000000000000000000007e70770
1707707100f444444ffffffffffff444444ffff0aaaaaaaa00acccccccccc000000cccccccccc000000000000000000000000000000000000000000007e77e70
1779977100f4cccc4ffffffffffff4cccc4ffff0aa9999aa000ccccccc111000000cc111111cc000000000000ffff000000000000ffff0000000000007e7e700
1177771100f4c7cc4ffff4444ffff4c7cc4ffff00aa99aa000accccccc1ff000000c1ffffff1c00000000000ffffff0000000000ffffff00000000000777e700
0177771000f4cccc4fff444444fff4cccc4ffff000aaaa00000cccccc1ff0f00ff0c1f0ff0f1c0ff000000044ff0ff00000000044ff0ff000000000077777700
0000000000f444444fff4499444ff444444ffff000000000000cccccc1ff0f00ff0c1f0ff0f1c0ff0000000444fffff00000000444fffff00000000777707700
6000000600f8e8e8ffff4444444fff8e8e8ffff0e000000e000cccccc1feff00cc0c1effffe1c0cc0000000444ffffff0000000444ffffff0000000777777770
6600006600fb3b3bffff4444444fffb3b3bffff0ee0000ee0000ccccc1f880000cccc1f00f1cccc00000000044fffe000000000044fffe000000000777777e00
6666666600ffffffffff44444a4ffffffffffff0eeeeeeee00000ccccccc000000cccccccccccc000f000000888ff000ff000000888ff0000006007777777700
6066660600ffffffffff4444444ffffffffffff0e0eeee0e00000ccaaacf00000000caaaaaac00000ff0ffffffffff000f00ffffffffff000066777777777700
6667766600ffffffffff4444444ffffffffffff0ee8888ee00a0cccaaac000000000caaaaaac000000ffffffffffff0000ffffffffffff000067777777777700
067ee76000ffffffffff4444444ffffffffffff0ee8e8e8e0cccccccaac000000000ccaaaacc0000000ffffffffff000000ffffffffff0000007777777777000
00677600005555555555444444455555555555000eeeeee000000cc000cc00000000ccc00ccc0000000ff0ff00ff0ff000ff00ff0ff00ff00000770770077000
0000000000111111111114444441111111111110000000000000cc7000cc7000000cc700007cc000000440440044044000440044044004400000ee0ee00ee000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000007700000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
0000000007e707700000000009000900000000000900090000000011110000000000001111000000000000000000000000000000000000000000000060006000
0000000007e77e700000000009909900000000000990990000000111111000000000011111100000000000000aaaa000000000000aaaa0000000000066066000
0000000007e7e700000000000999990000000000099999000000111717110000000011171711000000000000aaaaaa0000000000aaaaaa000000000066666000
0000000077777700000000009999999000000000999999900000117070119900000011707011990000000000aaa0aa0000000000aaa0aa000000000666666600
0000000777707700000000009990999000000000999099900000117777119990000011777711999000000000aaaaa99000000000aaaaa9900000000660660600
0000000777777770000000000997777700000000099777770001177777711000000117777771100000000000aaaa999000000000aaaa99900000000666677660
0000000777777e000077000000777770077000000077777000011777777110000011177777711000000000000aaaa000000000000aaaa00000500006667e7600
00060077777777000799900009997700799900000999770000017777777710000010777777771000000a0000aaaaa00000aa0000aaaaa0000060000066777600
00667777777777000999999999999900999999999999900000117777777710000000777777771000000aaaaaaaaaaa00000aaaaaaaaaaa000060666666666660
00677777777777000099999999999000099999999999000000017777777710000001777777771000000aaaaa9aaaaa00000aaaa99aaaaa000006656565656600
000777777777700000099999999900000009999999990000000117777771100000011777777110000000aaaa99aaa0000000aaaaaaaaa0000006666666666000
0007700770770000000440440044044000440044044004400000177777710000000017777771000000000aaaaaaa000000000aaaaaaa00000006606600660660
000ee00ee0ee00000004404400440440004400440440044000009900009900000000099009900000000000090090000000000090000900000007707700770770
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000033333000000
0000000000000000000000000000000000000000000000000000000000000000000000000000000000000d0000d00000000000000000000000033bbbbb330000
0000000060006000000000000000000000000000000000000000000000000000000000000000000000000dd00dd0000000000d0000d00000003bbbbbbbbb3000
0000000066066000000000000e000e00000000000e000e000000000000000000000000000000000000000dddddd0000000000dd00dd00000003bbbbb8bbbb330
000000006666600000000000eeeeeee000000000eeeeeee0000000000000000000000000000000000000dddddddd000000000dddddd0000003bbbbbbbbbbbbb3
000000066666660000000000eeeeeee000000000eeeeeee0000003333330000000000333333000000000d6aad6aad0000000dddddddd000003bb8bbbbbbb8bb3
000000066066060000000000ee0ee0e000000000ee0ee0e000003b3bb3b3000000003b3bb3b3000000006a0a66a0a0000000d6aad6aad0003bbbbbbbbbbbbbb3
00000006666776600000000eeeeeeeee0000000eeeeeeeee0003bb3bb3bb3bb00003bb3bb3bb3bb00000d6aa9aa6d00000006a0a66a0a0003bbbbbbbbb8bbbb3
05000006667e760000e0000eeeee8e8e00e0000eeeee8e8e003b3bb3bb3b3bbb003b3bb3bb3b3bbb0000dd6699dd00000000d6aa9aa6d0003b3bbbbbbbbbbb33
06000000667776000e0e000eeeeeeeee0e0e000eeeeeeeee0033333333333b0b0033333333333b0b000ddd666666d000000ddd6699dd000033b3bbbbbbbbb3b3
006666666666660000eeeeeeeeeeeee000eeeeeeeeeeeee0003b3bb3bb3b3bbb003b3bb3bb3b3bbb000dd66d66d6d00000dddd666666d0003333b3bbbbb3b333
000665656565660000eeeeeeeeeeeee000eeeeeeeeeeeee0000bbbbbbbbbbbb0000bbbbbbbbbbbb0000ddd6d66d6d000000dd66d66d6dd000333333333333330
0006666666666000000eeeeeeeeeee00000eeeeeeeeeee00000bb0000000bb000000bb00000bb0000000dd66666600000000dd6d66d6d0000033333333333300
0066006606600660000ee0ee00ee0ee000ee00ee0ee00ee000bbb0000000bbb0000bbb00000bbb0000000dddddd0000000000dddddd000000000000000000000
0077007707700770000ee0ee00ee0ee000ee00ee0ee00ee000000000000000000000000000000000000000900900000000000090090000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
0000000b000000000000000000000000000000000000000000000000000000000000011111100000000400000004000000000000000000000000000000000000
00b0000b000b00000000000000000000000000000000000000000000000000000000011111100000004440040004400000000000000000000000000aa0000000
00b0b00bb00b00b000000000000000000000000000000000000000000000000000001111111100000044404440044000000080080080000000000aaaaaa00000
00bb0b0b300bb0b00000000000000000000009999900000000000000000000000000077777700000004440444004404000088888888800000000aa9aaa9a0000
030b0bb0b0b0b0bb000000000000000000009fff9ff900000000000000000000000077077077000000444044400b40400088e888888e8000000aaaaa9aaaa000
03b30b30b3b0b3b000000444444440000009ff999fff900000000007770000000000777799970000000b0b4440b0b440008888888888b00000aa9aaaaaa9aa00
00b3bb3b3b3bb3b000044444444499990009f9fff9ff90000000077777770000000077777777000000b0b00b00b0b0b0044444444444444000aaaa9aaa9aaa00
03b3b33b3b3b33b00044949494499ff900049ff9fff94000000077777777700004000777777000400bb0b00b0b00b0b004949494949494400aa9aaaaa9aaaaa0
03333b33b33b3b300444444444499f0f000444444444b000000777777777770000407777777704000b00bb0bb0b0b00b04444444444444400aaaa9aaaaaa9aa0
033b3333b3333b3004949494944994ff0004949444940000007777777777777000047778777740000b30b00b00b3b30b00494949494944000a9aaaaa9aaaaa9a
0333333b333b333004444444444999ff000444444444000007777777777777770007777777777000033b3b3b3b3b3b3b0044444444444400aaaaa9aaaa9aaaaa
003333333333300000444444444409900004949444940000076777777776777d000777778777700003333333333333330049494949494400a9aa999aaa99aa9a
000000000000000000003b000000000000444444444440000d6677777766666d0006777777776000003333333333333000044444444440000999999999999990
00000000000000000000000000000000040400400040040000dddddddddddd000000667777660000000000000000000000000000000000000000000000000000
000000000000000000000000000000000000000000000000000000000000000000000dddddd00000000000000000000000000000000000000000000000000000
00000000000000000000000800000000000000000000000000000000000000000000033333300000000003333330000000000003000000000000000700000000
000000000000000000000008800000000000000000000000000000000000000000033bbbbbb3300000033bbbbbb330000000003b300000000000007770000000
0000000000000000000000040000000000000888888000000000000000000000003bbbbbbb7bb300003bb8bbbb7bb300000003bbb30000000000037770000000
000000000000000000000099900000000008878888788000000000000000000003bbbbbbbbbbbb3003bbbbbbbbbb8b3000003bbb3b300000000037bb37300000
00000000000000000000009f900000000088877788888800000000000000000003bb3bbbbbbbbb3003bb3bbb8bbbbb30000003b3bb30000000000777bb300000
00000000000000000909099999090900088877788887888000000009000000003bbbb33bbbbb3bb33b8bb33bbbbb3bb300003bbbbbb3000000003bbb77730000
0000000000000000099999fff99999900888888888888880000000989a0000003bbbbbbbbbbbbbb33bbbbbbbbb8bbbb30003bbb3bbbb30000003b77bbbbb3000
000400000004000009fff9fff9fff9008878888778888788000099a9889900003b3bbbbbb3bbbbb33b3bb8bbb3bbbbb3000033bbb3b30000000033bbb7770000
000000000044000009fff99f99fff90088888887778888880009a8999a98900033bbbb3bbbbbbb3333bbbb3bbbbb8b330003bbbbbbbbb3000003bbbbb7bbb300
00004444444400400999999999999900088888888888888000989a98a8999a00133bbbbbbbbb3331133bbbbbbbbb3331003bbb3bbbbbbb30003b777bbbbbbb30
00444f994444400099f9f9fff9f9f9900000ffffffff000009a999a8989a899001333b333b33331001338b333b33331003bb3bbbbb3bbbb3037bbbbbb777bb73
04444444445540009fffff9f9fffff9000000ff7fff000000989a9899a99898000111333333111000011133333311100003333bbbbb33330003333bbbbb33330
04445444444454009ff4ff9f9ff4ff9000000ffffff000009a89899a9899a9890000011441100000000001144110000000001113441110000000111344111000
00444445444444009ff4fffffff4ff9000000ff7fff0000004444444444444400000004444000000000000444400000000000004400000000000000440000000
000044444444000099999999999999900000ffffffff000000000000000000000000044444400000000004444440000000000044440000000000004444000000
000000000000000000000000000000000000000000000000000000000000000000001111111100000000111111110000000001111110000000000dddddd00000
00300000b33b0000000000000000000000000000d000000dbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb33333333333333333333333333333333ffffffffffffffff
03bb300bbbbbb000000000000000000000333000dd0000ddbbbbbbbbbbbbbbbbbb7bbbbbbbbbbbbb33333333333333333339333333333333ffffffffffffffff
3bbbbbbb3300bb00000006666660000003b3b300ddddddddbbbbbbbbbb3bbbbbb7a7bbbbbbbbbebb3333333333b333333394933333333333fffffffffff4ffff
b000b3bbbbbb03b000006777666600003b3b3bbb6aa66aa6bbbbbbbbb3b3bbbbbb7bbbbbbbbbeaeb333333333b3b33333339333333333383ffffffffffffffff
0003b009bbbbbbb300067776666650003b3b3b0ba0a99a0abbbbbbbbbbbbbbbbbb3bbb3bbbbbbebb3333333333333333333333333333338effffffffffffffff
003b00049003b00b006677666666550033333bbb6aa99aa6bbbbbbbbbbbbb3bbbbbbbbbbbb3bb3bb33333333333333b33333338333333377ffffffffffffff9f
00b0000490003b0000676666666655000bb0bb000dd66dd0bbbbbbbbbbbb3b3bbbbbbbbbbbbbbbbb3333333333333b3b3333338333333333ffffffffffffffff
000000049000000006666666666555500000000000000000bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb33333333333333333333333333333333ffffffffffffffff
00000000940000000666666666555550bbbbbbbbffffffffbffffffffffffffb33333333ffffffff3ffffffffffffff377777777ffffffff7ffffffffffffff7
00000000940000000566666665555550fbbfbbbfffffffffbbffffffffffffbbf33f333fffffffff33ffffffffffff33f77f777fffffffff77ffffffffffff77
00000000490000000555666555555510fffffffffffffff9bffffffffffffffbfffffffffffffff93ffffffffffffff3fffffffffffffff97ffffffffffffff7
00000000940000000055555555555100ffffffffffffffffbfffffffffffffbbffffffffffffffff3fffffffffffff33ffffffffffffffff7fffffffffffff77
00000004900000000001111111111000ffffffffffffffffbbfffffffffffffbffffffffffffffff33fffffffffffff3ffffffffffffffff77fffffffffffff7
00000009400000000000000000000000ffff4fffffffffffbffffffffff4fffbffff4fffffffffff3ffffffffff4fff3ffff4fffffffffff7ffffffffff4fff7
00000049990000000000000000000000ffffffffbffbffbfbfffffffffffffbbffffffff3ff3ff3f3fffffffffffff33ffffffff7ff7ff7f7fffffffffffff77
00000dddddd000000000000000000000ffffffffbbbbbbbbbbfffffffffffffbffffffff3333333333fffffffffffff3ffffffff7777777777fffffffffffff7
ffffffffffffffffffffffff7777777777777777cccccccccccccccc333333331cccccccccccccc13333333333333333cccccccc994199410000000033333333
ffffffffffffffffffffffff7777777777777777cccccccccccccccc111111111cccccccccccccc11111111111111111cc3bb3cc94419441040000403b3b3333
ffffffffffffffffffff9fff77777777777d7777cccccccccc777ccc111111111ccccccccc77ccc11111111111111111c3bbbe3c99419941494444943bb33b3b
ffffffffffff7fffff99999f7777777777777777cccccccccccccccccccccccc1cccccccccccccc11cccccccccccccc1c3bbeae39941994144444444339a3bb3
fffffffffff777fffff999ff7777777777777777cccccccccccccccc77cccccc1cccccccccccccc11c77cccc77ccccc1c3bbbebc94419941040000403339a333
ffffffffff7e7e7fff9fff9f77777777777777d7cccccccccccccc77cccccc771ccccc77ccccccc11ccccc77ccccc771cc3bbb3c994194414944449433333333
ffffffffffffffffffffffff777777777d777777cccccccccccccccccccccccc1cccccccccccccc11cccccccccccccc1ccc333cc994199414444444433333333
ffffffffffffffffffffffff7777777777777777cccccccccccccccccccccccc1cccccccccccccc11cccccccccccccc1cccccccc444144410400004033333333
000a00000880880007777770000a000000aaa0000007000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000a00008878888077700777000aa00000aaa00000070000aa000aa0000000000000000000000000000000000000000000000000000000000000000000000000
00aaa0008888888077700777aaaaaa0000aaa00000000000a9a0a9a000a0a0000110011000000000000000000000000000000000000000000000000000000000
aaa7aaa08888888077700777aaaaaaa0aaaaaaa0770a0770aaa1aaa009a1a9000011110000111100000000000000000000000000000000000000000000000000
0aaaaa000888880077777777aaaaaa000aaaaa00000000000aa1aa0000a1a0000001c000011c0110000000000000000000000000000000000000000000000000
0aa0aa000088800077700777000aa00000aaa00000070000a9a1a9a000a1a0000000000010000010000000000000000000000000000000000000000000000000
0a000a000008000007777770000a0000000a000000070000aa000aa0000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000007700000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
__label__
rrrrrjjjjjjrrrrrrrrrrjjjjjjrrrrrrrrrrjjjjjjrrrrrrffffffffffffffffffffffffffffffrrrrrrjjjjjjrrrrrrrrrrjjjjjjrrrrrrrrrrjjjjjjrrrrr
rrrjjrrrrrrjjrrrrrrjjrrrrrrjjrrrrrrjjrrrrrrjjrrrrrffffffffffffffffffffffffffffrrrrrjjrrrrrrjjrrrrrrjjrrrrrrjjrrrrrrjjrrrrrrjjrrr
rrjrrrrrrr7rrjrrrrjrrrrrrr7rrjrrrrjrrrrrrr7rrjrrrffffffffffffffffffffffffffffffrrrjrrrrrrr7rrjrrrrjrrrrrrr7rrjrrrrjrrrrrrr7rrjrr
rjrrrrrrrrrrrrjrrjrrrrrrrrrrrrjrrjrrrrrrrrrrrrjrrfffffffffffffffffffffffffffffrrrjrrrrrrrrrrrrjrrjrrrrrrrrrrrrjrrjrrrrrrrrrrrrjr
rjrrjrrrrrrrrrjrrjrrjrrrrrrrrrjrrjrrjrrrrrrrrrjrrrfffffffffffffffffffffffffffffrrjrrjrrrrrrrrrjrrjrrjrrrrrrrrrjrrjrrjrrrrrrrrrjr
jrrrrjjrrrrrjrrjjrrrrjjrrrrrjrrjjrrrrjjrrrrrjrrjrffffffffffffffffffffffffff4fffrjrrrrjjrrrrrjrrjjrrrrjjrrrrrjrrjjrrrrjjrrrrrjrrj
jrrrrrrrrrrrrr0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000rrrrrrrrrrrrrj
jrjrrrrrrjrrrr0777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777770jrrrrrrjrrrrrj
jjrrrrjrrrrrrr07cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc7000rrjrrrrrrrjj
1jjrrrrrrrrrjj07c7777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777c7000rrrrrrrrjjj1
r1jjjrjjjrjjjj07c7777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777c7000jrjjjrjjjj1r
rr111jjjjjj11107c7777777777777777777700000077700000077700770077777777777777777777777777777777777777777777777777c70001jjjjjj111rr
rrrrr114411rrr07c77777777777777777770aaaaaa070rrrrrr070cc00cc07700000077777777777777777777777777777777777777777c7000r114411rrrrr
rrrrrr4444rrrr07c77777777777000000770aaaaaa070rrrrrr070cc00cc070eeeeee07700000077777777777777777777777777777777c7000rr4444rrrrrr
rrrrr444444rrr07c77777777770999999070aa0000770rr0000770cc00cc070eeeeee070ffffff07777000077777000077777777777777c7000r444444rrrrr
rrrr11111111rr07c77777777770999999070aa0077770rr0077770cc00cc070ee00ee070ffffff07770888807770999907777777777777c700011111111rrrr
rrrrrjjjjjjrrr07c77777777770990099070aaaa07770rrrr07770cccc00770ee00ee070ff00ff07700888807700999907777777777777c7000rjjjjjjrrrrr
rrrjjrrrrrrjjr07c77777777770990099070aaaa07770rrrr07770cccc00770eeeeee070ff00ff07088008807099009907777777777777c7000jrrrrrrjjrrr
rrjrrrrrrr7rrj07c77777777770999999070aa0077770rr0077770cc00cc070eeeeee070ffff0077088008807099009907777777777777c7000rrrrrr7rrjrr
rjrrrrrrrrrrrr07c77777777770999999070aa0000770rr0000770cc00cc070ee00ee070ffff0077088008807099009907777777777777c7000rrrrrrrrrrjr
rjrrjrrrrrrrrr07c77777777770990000770aaaaaa070rrrrrr070cc00cc070ee00ee070ff00ff07088008807099009907777777777777c7000jrrrrrrrrrjr
jrrrrjjrrrrrjr07c77777777770990777770aaaaaa070rrrrrr070cc00cc070ee00ee070ff00ff07088008807099009907777777777777c7000rjjrrrrrjrrj
jrrrrrrrrrrrrr07c77777777770990777777000000777000000777007700770ee00ee070ffffff07088008807099009907777777777777c7000rrrrrrrrrrrj
jrjrrrrrrjrrrr07c77777777770990777777777777777777777777777777777007700770ffffff07088880077099990077777777777777c7000rrrrrjrrrrrj
jjrrrrjrrrrrrr07c7777777777700777777777777777777777777777777777777777777700000077088880777099990777777777777777c7000rrjrrrrrrrjj
1jjrrrrrrrrrjj07c7777777777777777777777777777777777777777777777777777777777777777700007777700007777777777777777c7000rrrrrrrrjjj1
r1jjjrjjjrjjjj07c7777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777c7000jrjjjrjjjj1r
rr111jjjjjj11107c7777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777c70001jjjjjj111rr
rrrrr114411rrr07c7777777777777777777777777777700000077700000077700000077777777777777777777777777777777777777777c7000r114411rrrrr
rrrrrr4444rrrr07c77777777777777777777777777770888888070999999070aaaaaa07700007777777777777777777777777777777777c7000rr4444rrrrrr
rrrrr444444rrr07c77777777777777777777000000770888888070999999070aaaaaa070rrrr0777700000077777777777777777777777c7000r444444rrrrr
rrrr11111111rr07c77777777777777777770eeeeee070880088070990099070aa00aa070rrrr00770cccccc07777777777777777777777c700011111111rrrr
rrrrrjjjjjjrrr07c77777777777777777770eeeeee070880088070990099070aa00aa070rr00rr070cccccc07777777777777777777777c7000rjjjjjjrrrrr
rrrjjrrrrrrjjr07c77777777777777777770ee00ee070888888070999900770aaaaaa070rr00rr070cc000077777777777777777777777c7000jrrrrrrjjrrr
rrjrrrrrrr7rrj07c77777777777777777770ee00ee070888888070999900770aaaaaa070rr00rr070cc007777777777777777777777777c7000rrrrrr7rrjrr
rjrrrrrrrrrrrr07c77777777777777777770eeeeee070880088070990099070aa00aa070rr00rr070cccc0777777777777777777777777c7000rrrrrrrrrrjr
rjrrjrrrrrrrrr07c77777777777777777770eeeeee070880088070990099070aa00aa070rr00rr070cccc0777777777777777777777777c7000jrrrrrrrrrjr
jrrrrjjrrrrrjr07c77777777777777777770ee0000770880088070990099070aa00aa070rr00rr070cc007777777777777777777777777c7000rjjrrrrrjrrj
jrrrrrrrrrrrrr07c77777777777777777770ee0777770880088070990099070aa00aa070rrrrrr070cc000077777777777777777777777c7000rrrrrrrrrrrj
jrjrrrrrrjrrrr07c77777777777777777770ee0777777007700777007700777007700770rrrrrr070cccccc07777777777777777777777c7000rrrrrjrrrrrj
jjrrrrjrrrrrrr07c77777777777777777770ee0777777777777777777777777777777777000000770cccccc07777777777777777777777c7000rrjrrrrrrrjj
1jjrrrrrrrrrjj07c7777777777777777777700777777777777777777777777777777777777777777700000077777777777777777777777c7000rrrrrrrrjjj1
r1jjjrjjjrjjjj07c7777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777c7000jrjjjrjjjj1r
rr111jjjjjj11107c7777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777c70001jjjjjj111rr
rrrrr114411rrr07c7777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777c7000r114411rrrrr
rrrrrr4444rrrr07c7777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777c7000rr4444rrrrrr
rrrrr444444rrr07c7777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777c7000r444444rrrrr
rrrr11111111rr07c7777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777c700011111111rrrr
rrrrrrrrrrrrrr07c7777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777c7000rrrrrrrrrrrr
rrrrrrrrrrrrrr07c7777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777c7000rrrrrrrrrrrr
rrrrrrrrrrrrrr07cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc7000rrrrrrrrrrrr
rrrrrrrrrrrrrr077777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777777000rrrrrrrrrrrr
rrrrrrrrrrrrrr000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000rrrrrrrrrrrr
rrrrrrrrrrrrrrrr0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000rrrrrrrrrrrr
rrrrrrrrrrrrrrrr0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000rrrrrrrrrrrr
rrrrrrrrrrrrrrrrffffffffffffffffffffffffffffffffrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
rrrrrrrrrrrrrrrrrffffffffffffffffffffffffffffffrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
rrrrrrrrrr7rrrrrrrffffffffffffffffffffffffffffrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
rrrrrrrrr7a7rrrrrffffffffff4fffffffffffffffffffrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrerrrrrrrrrrrrjrrrrrrrrrrrrr
rrrrrrrrrr7rrrrrrfffffffffffffffffffffffffffffrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrreaerrrrrrrrrrjrjrrrrrrrrrrrr
rrrrrrrrrrjrrrjrrrfffffffffffffffff00ffffffffffrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrerrrrrrrrrrrrrrrrrrrrrrrrrr
rrrrrrrrrrrrrrrrrfffffffffffff9fff077000fff4fffrrrrrrrrrrrrr0r0rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrjrrjrrrrrrrrrrrrrrrjrrrrrrrrrr
rrrrrrrrrrrrrrrrrffffffffffffffff07e70770fffffrrr0000rrrrrr0a0a00rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrjrjrrrrrrrrr
rrrrrrrrrrrrrrrrrrfffffffffffffff07e77e70ffffffr0ffff0rrrr0aacacc00rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
r0000rrrrrrrrrrrfff0fff0fffffffff07e7e70fffffff0ffffff0rr0acccccccc0rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
011110rffrrfrrrfff090f090ffffffff0777e70ffffff044ff0ff0f0acccccccccc0rrffrrfrrrffrrfrrrffrrfrrrffrrfrrrffrrfrrrffrrfrrrffrrfrrrf
1111110fffffffffff0990990fffffff07777770ffffff0444fffff0f0ccccccc1110fffffffffffffffffffffffffffffffffffffffffffffffffffffffffff
117171100fffffffff0999990ffffff077770770ffffff0444ffffff0accccccc1ff0fffffffffffffffffffffffffffffffffffffffffffffffffffffffffff
1707011990fffffff099999990fffff07777777700fffff044fffe00f0cccccc1ff0f0ffffffffffffffffffffffffffffffffffffffffffffffffffffffffff
17777119990f4ffff099909990ff0ff0777777e0ff0f0000888ff0fff0cccccc1ff0f0ffffff4fffffff4fffffff4fffffff4fffffff4fffffff4fffffff4fff
7777771100f00fffff09977777006007777777700f00ffffffffff0ff0cccccc1feff0ffffffffffffffffffffffffffffffffffffffffffffffffffffffffff
777777110f0770fffff077777006677777777770f0ffffffffffff0fff0ccccc1f880fffffffffffffffffffffffffffffffffffffffffffffffffffffffffff
7777777100799900000999770f06777777777770ff0ffffffffff00ffff0ccccccc0ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff
777777710099999999999990fff077777777770ff0ff00ff0ff00ff0f0f0ccaaacf0ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff
777777710f09999999999909ffff077077007709f0440044044004400a0cccaaac04fffffffffffffffffffffffffffffffffff9fffffff9fffffff9fffffff9
777777110ff00999999999000fff0ee0ee00ee0fff00ff00f00ff000cccccccaac0fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff
77777710fff044004404400440fff00f00ff00ffffffffffffffffff0000cc000cc0ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff
9900990ffff044004404400440ff0f0f0f0f0fffffff0f0f0f0fffffff0cc70f0cc70f9fffffffffffffffffffffffffffffffffffffffffffffffffffffffff
00f000rfrffr00r000f000r00ffrf0r0r0f0ffrfrff0f0r0r0f0ffrfrff000r0f000ffffffffffffffffffffffffffffrffrffrfrffrffrfrffrffrfrffrffrf
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrffffffffffffffffffffffffffffffffrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
rrrrrjjjjjjrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrffffffffffffffffffffffffffffffrrrrrrrrrrrrrrrrrrrrrrjjjjjjrrrrr
rrrjjrrrrrrjjrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrffffffffffffffffffffffffffffrrrrrrrrrrrrrrrrrrrrrjjrrrrrrjjrrr
rrjrrrrrrr7rrjrrrrrrrrrrrrrrrerrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrffffffffffffffffffffffffffffffrrrrrrerrrrjrrrrrrrjrrrrrrr7rrjrr
rjrrrrrrrrrrrrjrrrrrrrrrrrrreaerrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrfffffffffffffffffffffffffffffrrrrrreaerrjrjrrrrrjrrrrrrrrrrrrjr
rjrrjrrrrrrrrrjrrrrrrrrrrrrrrerrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrfffffffffffffffffffffffffffffrrrrrrerrrrrrrrrrrjrrjrrrrrrrrrjr
jrrrrjjrrrrrjrrjrrrrrrrrrrjrrjrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrffffffffffffffffffffffffff4fffrrrjrrjrrrrrrrjrrjrrrrjjrrrrrjrrj
jrrrrrrrrrrrrrrjrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrfffffffffffffffffffffffffffffrrrrrrrrrrrrrrjrjrjrrrrrrrrrrrrrrj
jrjrrrrrrjrrrrrjrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrfffffffffffffffffffffffffffffrrrrrrrrrrrrrrrrrjrjrrrrrrjrrrrrj
jjrrrrjrrrrrrrjjrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrffffffffffffffffffffffffffffffrrrrrrrrrrrrrrrrrjjrrrrjrrrrrrrjj
1jjrrrrrrrrrjjj1rr7rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrffffffffffffffffffffffffffffrrrrrrrrrrrrrrrrrr1jjrrrrrrrrrjjj1
r1jjjrjjjrjjjj1rr7a7rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrffffffffffffffffff4fffffffffffrrrrrrrrrrrrrrrrrr1jjjrjjjrjjjj1r
rr111jjjjjj111rrrr7rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrfffffffffffffffffffffffffffffrrrrrrrrrrrrrrrrrrrr111jjjjjj111rr
rrrrr114411rrrrrrrjrrrjrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrfffffffffffffffffffffffffffffrrrrrrrrrrrrrrrrrrrrrr114411rrrrr
rrrrrr4444rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrfffffffffffffffffffff9ffff4fffrrrrrrrrrrrrrrrrrrrrrrr4444rrrrrr
rrrrr444444rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrfffffffffffffffffffffffffffffrrrrrrrrrrrrrrrrrrrrrrr444444rrrrr
rrrr11111111rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrfffffffffffffffffffffffffffffrrrrrrrrrrrrrrrrrrrrr11111111rrrr
rrrrrjjjjjjrrrrrrrrrrrrrrrrrrrrrrrrrrjjjjjjrrrrrrrrrrrrrrrrrrrrrrffffffffffffffffffffffffffffffrrrrrrrrrrrrrrrrrrrrrrjjjjjjrrrrr
rrrjjrrrrrrjjrrrrrrrrrrrrr7rrrrrrrrjjrrrrrrjjrrrrrrrrrrrrrrrrrrrrrffffffffffffffffffffffffffffrrrrrrrrrrrrrrrrrrrrrjjrrrrrrjjrrr
rrjrrrrrrr7rrjrrrrrrrerrr7a7rrrrrrjrrrrrrr7rrjrrrrrrrrrrrrrrrrrrrffffffffff4fffffffffffffffffffrrrjrrrrrrrrrrrrrrrjrrrrrrr7rrjrr
rjrrrrrrrrrrrrjrrrrreaerrr7rrrrrrjrrrrrrrrrrrrjrrrrrrrrrrrrrrrrrrfffffffffffffffffffffffffffffrrrjrjrrrrrrrrrrrrrjrrrrrrrrrrrrjr
rjrrjrrrrrrrrrjrrrrrrerrrrjrrrjrrjrrjrrrrrrrrrjrrrrrrrrrrrrrrrrrrrfffffffffffffffffffffffffffffrrrrrrrrrrrrrrrrrrjrrjrrrrrrrrrjr
jrrrrjjrrrrrjrrjrrjrrjrrrrrrrrrrjrrrrjjrrrrrjrrjrrrrrrrrrrrrrrrrrfffffffffffff9ffffffffffff4fffrrrrrrjrrrrrrrrrrjrrrrjjrrrrrjrrj
jrrrrrrrrrrrrrrjrrrrrrrrrrrrrrrrjrrrrrrrrrrrrrrjrrrrrrrrrrrrrrrrrfffffffffffffffffffffffffffffrrrrrrjrjrrrrrrrrrjrrrrrrrrrrrrrrj
jrjrrrrrrjrrrrrjrrrrrrrrrrrrrrrrjrjrrrrrrjrrrrrjrrrrrrrrrrrrrrrrrrfffffffffffffffffffffffffffffrrrrrrrrrrrrrrrrrjrjrrrrrrjrrrrrj
jjrrrrjrrrrrrrjjrrrrrrrrrrrrrrrrjjrrrrjrrrrrrrjjrrrrrrrrrrrrrrrrrfffffffffffffffffffffffffffffffrrrrrrrrrrrrrrrrjjrrrrjrrrrrrrjj
1jjrrrrrrrrrjjj1rrrrrrrrrrrrrrrr1jjrrrrrrrrrjjj1rrrrrrrrrrrrrrrrrrffffffffffffffffffffffffffffffrrrrrrrrrrrrrrrr1jjrrrrrrrrrjjj1
r1jjjrjjjrjjjj1rrrrrrrrrrrrrrrrrr1jjjrjjjrjjjj1rrrrrrrrrrrrrrrrrrffffffffffffffffffffff9fffffff9rrrrrrrrrrrrrrrrr1jjjrjjjrjjjj1r
rr111jjjjjj111rrrrrrrrrrrrrrrrrrrr111jjjjjj111rrrrrrrrrrrrrrrrrrrfffffffffffffffffffffffffffffffrrrrrrrrrrrrrrrrrr111jjjjjj111rr
rrrrr114411rrrrrrrrrrrrrrrrrrrrrrrrrr114411rrrrrrrrrrrrrrrrrrrrrrrffffffffffffffffffffffffffffffrrrrrrrrrrrrrrrrrrrrr114411rrrrr
rrrrrr4444rrrrrrrrrrrrrrrrrrrrrrrrrrrr4444rrrrrrrrrrrrrrrrrrrrrrrfffffffffffffffffffffffffffffffrrrrrrrrrrrrrrrrrrrrrr4444rrrrrr
rrrrr444444rrrrrrrrrrrrrrrrrrrrrrrrrr444444rrrrrrrrrrrrrrrrrrrrrrfffffffffffffffrffrffrfrffrffrfrrrrrrrrrrrrrrrrrrrrr444444rrrrr
rrrr11111111rrrrrrrrrrrrrrrrrrrrrrrr11111111rrrrrrrrrrrrrrrrrrrrrrffffffffffffffrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr11111111rrrr
rrrrrjjjjjjrrrrrrrrrrjjjjjjrrrrrrrrrrjjjjjjrrrrrrrrrrrrrrrrrrrrrfffffffffffffffrrrrrrjjjjjjrrrrrrrrrrjjjjjjrrrrrrrrrrjjjjjjrrrrr
rrrjjrrrrrrjjrrrrrrjjrrrrrrjjrrrrrrjjrrrrrrjjrrrfrrfrrrffrrfrrrfffffffffffffffrrrrrjjrrrrrrjjrrrrrrjjrrrrrrjjrrrrrrjjrrrrrrjjrrr
rrjrrrrrrr7rrjrrrrjrrrrrrr7rrjrrrrjrrrrrrr7rrjrrfffffffffffffffffffffffffffffffrrrjrrrrrrr7rrjrrrrjrrrrrrr7rrjrrrrjrrrrrrr7rrjrr
rjrrrrrrrrrrrrjrrjrrrrrrrrrrrrjrrjrrrrrrrrrrrrjrffffffffffffffffffffffffffffffrrrjrrrrrrrrrrrrjrrjrrrrrrrrrrrrjrrjrrrrrrrrrrrrjr
rjrrjrrrrrrrrrjrrjrrjrrrrrrrrrjrrjrrjrrrrrrrrrjrfffffffffffffffffffffffffffffffrrjrrjrrrrrrrrrjrrjrrjrrrrrrrrrjrrjrrjrrrrrrrrrjr
jrrrrjjrrrrrjrrjjrrrrjjrrrrrjrrjjrrrrjjrrrrrjrrjffff4fffffff4ffffffffffffff4fffrjrrrrjjrrrrrjrrjjrrrrjjrrrrrjrrjjrrrrjjrrrrrjrrj
jrrrrrrrrrrrrrrjjrrrrrrrrrrrrrrjjrrrrrrrrrrrrrrjffffffffffffffffffffffffffffffrrjrrrrrrrrrrrrrrjjrrrrrrrrrrrrrrjjrrrrrrrrrrrrrrj
jrjrrrrrrjrrrrrjjrjrrrrrrjrrrrrjjrjrrrrrrjrrrrrjfffffffffffffffffffffffffffffffrjrjrrrrrrjrrrrrjjrjrrrrrrjrrrrrjjrjrrrrrrjrrrrrj
jjrrrrjrrrrrrrjjjjrrrrjrrrrrrrjjjjrrrrjrrrrrrrjjrffffffffffffffffffffffffffffffrjjrrrrjrrrrrrrjjjjrrrrjrrrrrrrjjjjrrrrjrrrrrrrjj
1jjrrrrrrrrrjjj11jjrrrrrrrrrjjj11jjrrrrrrrrrjjj1rrffffffffffffffffffffffffffffrr1jjrrrrrrrrrjjj11jjrrrrrrrrrjjj11jjrrrrrrrrrjjj1
r1jjjrjjjrjjjj1rr1jjjrjjjrjjjj1rr1jjjrjjjrjjjj1rrffffffffffffffffffffffffffffffrr1jjjrjjjrjjjj1rr1jjjrjjjrjjjj1rr1jjjrjjjrjjjj1r
rr111jjjjjj111rrrr111jjjjjj111rrrr111jjjjjj111rrrfffffffffffffffffffffffffffffrrrr111jjjjjj111rrrr111jjjjjj111rrrr111jjjjjj111rr
rrrrr114411rrrrrrrrrr114411rrrrrrrrrr114411rrrrrrrfffffffffffffffffffffffffffffrrrrrr114411rrrrrrrrrr114411rrrrrrrrrr114411rrrrr
rrrrrr4444rrrrrrrrrrrr4444rrrrrrrrrrrr4444rrrrrrrffffffffffffffffffffffffff4fffrrrrrrr4444rrrrrrrrrrrr4444rrrrrrrrrrrr4444rrrrrr
rrrrr444444rrrrrrrrrr444444rrrrrrrrrr444444rrrrrrfffffffffffffffffffffffffffffrrrrrrr444444rrrrrrrrrr444444rrrrrrrrrr444444rrrrr
rrrr11111111rrrrrrrr11111111rrrrrrrr11111111rrrrrrfffffffffffffffffffffffffffffrrrrr11111111rrrrrrrr11111111rrrrrrrr11111111rrrr
__gff__
0002020202000000000000000000000000020202020000000000000000000000000101010100000000000000000000000001010101000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000000000000000000000000000000002020202020202020000000000000000010101010101010102020101000000000808000000003030010101013030303030303030303030301010101010050505050505050500010800000000000000000000000000000000
__map__
acadacadacadacadacadacadacadacada8a9a8a9a8a9a8a9a8a9a8a9a8a9a8a9aeafaeafaeafaeafaeafaeafaeafaeafa8a9a8a9a8a9c6c7d6d7a8a9a8a9a8a9a8a9a8a9a8a9d6ceced7a8a9a8a9a8a9a8a9a8a9a8a9c6c6d6d7a8a9a8a9a8a9c0c1c0c1c0c1ededededc0c1c0c1c0c1a8a9a8a9a8a9d6ceced7a8a9a8a9a8a9
bcbdbcbdbcbdbcbdbcbdbcbdbcbdbcbdb8b9b8b9b8b9b8b9b8b9b8b9b8b9b8b9bebfbebfbebfbebfbebfbebfbebfbebfb8b9b8b9b8b9c6c6d6d7b8b9b8b9b8b9b8b9b8b9b8b9d6ceced7b8b9b8b9b8b9b8b9b8b9b8b9c6c6d6d7b8b9b8b9b8b9d0d1d0d1d0d1ededededd0d1d0d1d0d1b8b9b8b9b8b9d6ceced7b8b9b8b9b8b9
acadcacacacaacadcacacacbacadacada8a9c6c6c8c6c6c6c7c7c6c6c6c9a8a9aeafe3e3e4e4aeafe3e3e3e3e3e3aeafa8a9c6c7c6c7c6c7d6cfd4d4c6c7a8a9a8a901020304d6ceced7c8c9c6c6a8a9a8a9c6c9aaabc6c6d6d7aaabc6c8a8a9e7e7e7ebe2e0edede1e0e2e0e0e0c0c1a8a9efefefefd6ceced7efefefefa8a9
bcbdcacacacabcbdcacacacabcbdbcbdb8b9c6c9c6c6c9c9c6c6c9c6c7c6b8b9bebfe3e3e3e4bebfe4e4e3e3e3e3bebfb8b9c7c6c6c6c7c7d5d5ced7c6c6b8b9b8b911121314d6cecfd7c9c7c6c6b8b9b8b9c6c6babbc7c7d6d7babbc6c6b8b9e5e6e6e9e1e0edede0e0e0e0e0e0d0d1b8b9efefefefd6cfced7efefefefb8b9
acadcacbcbcacacacacacacacccaacada8a9c7c6c9c8c6c8c6c6c9c8c6c7a8a9aeafe3e3e3e3e3e4e3e3e3e4e3e4aeafa8a9c6c6eae7e7e7e7ebd6d7c6c6a8a9a8a921222324d6cecfd7c6c6c6c6a8a9a8a9c6c6c6c6c8c6d6d7c6c6c6c6a8a9e5e5e5e9e0e0edede0e0e0e0e0e0c0c1a8a9efefefefd6ceced7efefc6c6a8a9
bcbdcacacbcacacbcacacacacacabcbdb8b9c7c9c6c6c7c8c8c9c9c8c6c6b8b9bebfe3e3e3e4e3e3e3e3e4e3e3e3bebfb8b9c6c6e8e6e6e5e5e9d6d7c6c6b8b9b8b931323334d5d5d5d5c9c6c6c6b8b9b8b9c6c6c6c6c9c6d6d7c6c8c7c6b8b9e5e6e6e9e0e0edede0e0e0e0e0e0d0d1b8b9efefefefd6ceced7efefc6c6b8b9
acadacadcacacacaacadcccacacccaccc6c6c9c6c9c6c6c6c9c7c6c8c8c7c6c8e3e3e3e4e3e4e3e3e3e3e3e3e3e3aeafa8a9c6c6e8e5e5e6e5e9d6d7c6c6c6c6c6c6d4d4d4d4c6c6c6c7c6c6c6c6c6c6c6c7c6c6aaabc6c7d6d7aaabc6c6a8a9e5e5e5e9e0e0ededededededededededd4d4d4d4d4d4cecececed4d4d4d4d4d4
bcbdbcbdcbcccacbbcbdcbcacacacccac6c8c9c9c6c6c8c9c8c8c9c8c6c8c9c6e3e3e3e4e3e4e3e4e3e3e3e3e3e3bebfb8b9c6c6e8e6ece5e5e9d6d7c7c6c6c6c6c8d6cfced7c6c6c6c6c6c6c9c6c7c6c7c6c8c6babbc6c6d6d7babbc6c7b8b9e5e6e6e9e0e0ededededededededededd5d5d5d5d5d5d5d5d5d5d5d5d5d5d5d5
acadcbcacacacaccd8d8d8d8d8d8d8d8d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4dcdcdcdcdcdcdcdcdcdcc2c3aeafaeafa8a9c6c6e8e5e5e9ededd6ced4d4d4d4d4d4cfcececed4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4ced7c6c6c6c7a8a9e5e5e5e9e0e0e0e0e1e2e0e0e0e0e0e0c6c8c7c8c7c6c7c6c6c6c6c6c6c7c6c6
bcbdcccacbcbcaccdaced9d9d9d9d9d9d5d5d5d5d5d5ceced5d5d5d5d5d5d5d5ddddddddddddddddcedfd2d3bebfbebfb8b9c6c6e8e6e6e9ededd6ced5d5d5d5d5d5d5d5d5d5d5d5cfcececed5d5d5d5d5d5d5d5d5d5d5d5ced7c7c6c6c6b8b9e5e6e6e9e0e2e0e0e0e0e0e1e0e1e0e0c8c6c6c6c7c6c6c8c6c6c6c8c6c7c6c6
acadcacacbcbacaddadbcacacacaacada8a9c6c7c6c9d6d7c6c8c8c7c7c8a8a9aeafe3e4e3e3e3e3dedfe3e3e3e3aeafa8a9c9c8e8e5e5e5e7ebd6d7c6c8a8a9a8a9c6c9c6c6c6c6d6ceced7c9c7a8a9a8a9c6c6aaabc7c9d6d7aaabc6c6a8a9e5e5e5e5e7ebe0e1e0e0e0e1e0e2c0c1a8a9eeeeeeeec6c9c7c6eeeeeeeea8a9
bcbdcacbcacabcbddadbcacacacabcbdb8b9c7c9c7c7d6d7c6c7c6c7c6c7b8b9bebfe3e3e3e3e3e3dedfe3e3e3e4bebfb8b9c6c6e8ece6e5e5e9d6d7c6c6b8b9b8b9c8c6c6c6c6c6d6cecfd7c6c6b8b9b8b9c6c9babbc6c6d6d7babbc6c6b8b9e5e6e6e5e5e9e0e0e0e0e0e0e0e0d0d1b8b9c7c6c6c7c6c6c9c6c6c7c6c6b8b9
acadacadcacacacadadbacadcacaacada8a9c6c6c7c8d6d7c6c7c8c9c7c9a8a9aeafe4e3c2c3e3e3dedfe3e3aeafaeafa8a9c6c6c7c6c6c7d4d4ced7c6c6a8a9a8a9c9c8a8a9c6c6d6cfced7c7c6a8a9a8a9c6c7c7c6c6c6d6d7c6c9c7c6a8a9e5e5e5e5e5e5e7ebe2e2e1e0e0e0c0c1a8a9c6c6c6c9c6c6c6c6c6c6c6c6a8a9
bcbdbcbdcbcccccadadbbcbdcacabcbdb8b9c8c7c9c6d6d7c7c9c9c6c9c6b8b9bebfe3e4d2d3e3e3dedfe3e3bebfbebfb8b9c8c6c7c6c6c6d6ced5d5c7c6b8b9b8b9c6c6b8b9c6c6d6ced5d5c6c6b8b9b8b9c6c6c6c6c6c6d6d7c6c6c9c6b8b9e5e6e6e5e5e6e6e9e0e0e1e0e0e0d0d1b8b9c7c6c6c6c6c6c6c7c6c6c6c6b8b9
acadacadacadcacadadbacadacadacada8a9a8a9a8a9d6d7c6c8a8a9a8a9a8a9aeafaeafaeafe3e3dedfaeafaeafaeafa8a9a8a9a8a9c8c6d6d7a8a9a8a9a8a9a8a9a8a9a8a9d4d4ced7a8a9a8a9a8a9a8a9a8a9a8a9c6c7d6d7a8a9a8a9a8a9e5e5e5e5e5e5e5e5e7e7e7e7e7e7e7e7a8a9a8a9a8a9a8a9a8a9a8a9a8a9a8a9
bcbdbcbdbcbdcacadadbbcbdbcbdbcbdb8b9b8b9b8b9d6d7c8c9b8b9b8b9b8b9bebfbebfbebfe3e3dedfbebfbebfbebfb8b9b8b9b8b9c7c6d6d7b8b9b8b9b8b9b8b9b8b9b8b9d6ceced7b8b9b8b9b8b9b8b9b8b9b8b9c7c8d6d7b8b9b8b9b8b9e5e6e6e5e5e6e6e5e5e6e6e5e5e6e6e5b8b9b8b9b8b9b8b9b8b9b8b9b8b9b8b9
acadacadacadcacadadbacadacadacad00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
bcbdbcbdbcbdcacadadbbcbdbcbdbcbd00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
acadcacaa8a9cdcbdadbcacaa8a9acad00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
bcbdcacab8b9cacadadbcdcbb8b9bcbd00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
acadcacdcacad8d8cedba8a9cbcaacad00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
bcbdcacacacbdaced9d9b8b9cacabcbd00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
d8d8d8d8d8d8cedba8a9cbcbcacaacad00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
d9d9d9d9d9d9d9d9b8b9cbcacbcabcbd00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
cacacdcaa8a9cbcdcdcacacbcacbacad00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
cdcacacab8b9cbcacacdcbcdcbcbbcbd00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
acadcacbcacacacacacaa8a9cbcaacad00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
bcbdcacacacdcacdcacab8b9cbcbbcbd00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
acada8a9cacacbcdcdcda8a9cacaacad00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
bcbdb8b9cacbcacbcacab8b9cbcbbcbd00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
acadacadacadacadacadacadacadacad00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
bcbdbcbdbcbdbcbdbcbdbcbdbcbdbcbd00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
__sfx__
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000408001f460244602145300000000001f4602446021453000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00030b0024060280602b06030060340403703500000000002b0603006034045000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000308003725039250352430000000000372503925035243000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
0006040021562215621f5521c54300000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000408002976028760267530000000000297602876026753000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00060600281402d1612d1502b15028141241350000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00040800182601c260182530000000000182601c26018253000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00080600180601f06124050000001c060240510000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000a05001c0621c052000001806218042000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000207003062034630306203763032620346203061000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00020900240502b0503005034050370503c050370403c0303c0250000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00050f0024440284402b4403044000000284402b44030440344403444034440344403443500000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00060700280502d0512d050000002d050280412803500000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
0004070024340283402b3403034030340303403033500000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000305003c6403964035630306202d610000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000302001804315033000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
0002070024610286202b62030620346202b6102461000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000410001f445214452444526445284452b4452d44530445324453444537445394453c4453e4453f4453f44500000000000000000000000000000000000000000000000000000000000000000000000000000000
000307001864024640396303c620396203c6103961000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00090000244400000024440000002444000000284402844028440000002b4402b4402b4400000028440000002b4402b4402b4402b440304403044030440304403044030440304403043030425000000000000000
00090000180401804018040180401c0401c0401c0401c0401f0401f0401f0401f0401804018040180401804013040130401304013040180401804018040180401804018040180401803018025000000000000000
00030500240402b030000002803030035000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00020400180511f050240402b03500000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000308002b0403004034040370403c030370303c0253f015000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000f000028030280302b0302b0302d0302d0302b0302b0302803028030280300000024030240302403000000260302603028030280302b0302b03028030280302603026030260302603000000000000000000000
000f0000240302403028030280302d0302d0302b0302b030280302803028030000002403024030260302603024030240302403000000210302103024030240302603026030260302603000000000000000000000
000f00002d0302d0302b0302b0302903029030280302803026030260302603000000280302803028030000002b0302b0302b03000000260302603028030280302403024030240302403024030240300000000000
000f0000181201812000000000001f1201f1200000000000181201812000000000001f1201f1200000000000131201312000000000001a1201a1200000000000131201312000000000001a1201a1200000000000
000f0000151201512000000000001c1201c1200000000000151201512000000000001c1201c120000000000011120111200000000000181201812000000000001112011120000000000018120181200000000000
000f000011120111200000000000181201812000000000001112011120000000000018120181200000000000131201312000000000001a1201a12000000000001812018120000000000013120131200000000000
__music__
01 20234040
00 21244040
00 20234040
02 22254040
00 40404040
00 40404040
00 40404040
00 40404040
04 14154040
