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
adat=split("@puppy,@puppy2,@f_puppy,$v_puppy,2,10,0|@bunny,@bunny2,@f_bunny,$v_bunny,5,14,0|@fox,@fox2,@f_fox,$v_fox,2,8,0|@penguin,@penguin2,@f_penguin,$v_penguin,1,8,1|@duck,@duck2,@f_duck,$v_duck,1,8,1|@kitty,@kitty2,@f_kitty,$v_kitty,2,12,0|@piggy,@piggy2,@f_piggy,$v_piggy,1,8,0|@turtle,@turtle2,@f_turtle,$v_turtle,1,16,0|@owl,@owl2,@f_owl,$v_owl,3,20,0","|")
-- rooms 0-8: ground colour,ambient fx,animal
rdat=split("@@rooms",";")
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
 for s in all(split("@@spots",";")) do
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
 p={x=160,y=190,d=3,wt=0,sc=0}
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
 -- (the world's own edge has no openings)
 if (x<2 or y<2 or x>381 or y>381) return true
 -- rooms only connect through the
 -- openings in the middle of each edge
 local lx,ly=x%128,y%128
 if ((lx<2 or lx>125) and (ly<48 or ly>79)) return true
 if ((ly<2 or ly>125) and (lx<48 or lx>79)) return true
 return fget(tile(x,y),0)
end

-- feet in the water (you can swim);
-- y-5 skips the bank atop water_top
function wet(x,y)
 return not inside and fget(tile(x,y-2))&fget(tile(x,y-5))&4>0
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
 sfx($rustle)
 if (s.done) return
 s.done=true
 -- empty spot: still a surprise!
 sfx($pop)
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
 sfx($found,2)
 burst(a.x,a.y-8,10,3,{8,14},1.2,1)
 give_stars(a.x,a.y-8,10)
end

function do_call()
 if (call_t>0) return
 call_t=40
 sfx($call,2)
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
  if (tt>20 and btnp()>0) new_game() sfx($start)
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
 if (p.sc>0) p.sc-=1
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
 local sw=wet(p.x,p.y)
 local ox,oy=p.x,p.y
 spot_hit=false
 walk(dx,dy)
 if p.x~=ox or p.y~=oy then
  p.wt=(p.wt+1)%0x7080
  -- splash in and out of the water
  if wet(p.x,p.y)~=sw and p.sc==0 then
   p.sc=24
   burst(p.x,p.y-4,6,5,{12,7},0.8,1)
   sfx($splash)
  end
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
   sfx($splash)
  else
   burst(bx,by,3,1,{3,11})
   sfx($bump)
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
 if wet(p.x,p.y) then
  -- swimming: ripples and drops
  part(p.x,p.y-5,0,0,30,9)
  burst(p.x,p.y-5,2,1,{12,7},0.5,0.6)
  return
 end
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
 sfx($door,2)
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
  sfx($shimmer,2)
  burst(96,28,12,2,{7,12,14,10},1)
 end
 mir_on=at
 -- walk into the ball to kick it
 local b=ball
 local d=dist(b.x,b.y,p.x,p.y)
 if d<9 then
  d=max(d,1)
  b.vx,b.vy=(b.x-p.x)/d*2.2,(b.y-p.y)/d*2.2
  if (b.z<1) b.vz=1.6 sfx($boing,2)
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
 sfx($swoosh)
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
    if (d<70) sfx($rustle)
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
     sfx($blip,-1,min(score%16,15),1)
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
    sfx($firework)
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
 ospr(p.d==3 and @kid_u or @kid_d,p.x-8,22,p.d==0,kpals[kcol+1])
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
  spr(@glint,s.x+4+(s.ri*5)%8,s.y+s.top-3)
 end
end

function draw_anim(a)
 local fr2=a.wt%a.spd<a.spd/2
 local x,y=a.x-8,a.y-15-a.z
 if (a.wad==1 and a.wt>0 and p.wt>0) x+=sin(a.wt/a.spd)*0.8
 if (a.st>=2) dunk(a.x,a.y,4)
 ospr(fr2 and a.n or a.n2,x,y,a.fx)
 clip()
 if a.st==1 then
  -- "!" when found
  spr(@bang,a.x-4,y-10+sin(a.t/20))
 end
end

-- a ripple ring instead of a shadow,
-- and the bottom half under the water
-- (clip() after drawing)
function dunk(x,y,w)
 if wet(x,y) then
  oval(x-w-1,y-8,x+w,y-3,fr%30<15 and 7 or 12)
  clp(0,0,128,y-camy-6)
 else
  shadow(x,y,w)
 end
end

function draw_player()
 local n,fx=@kid_d,false
 local ph=p.wt\8%4
 if p.d==2 then
  n=@kid_u
  if (ph==1 or ph==3) n=@kid_u2 fx=ph==3
 elseif p.d==3 then
  if (ph==1 or ph==3) n=@kid_d2 fx=ph==3
 else
  n=ph%2==1 and @kid_s2 or @kid_s
  fx=p.d==0
 end
 if (call_t>10 or (party and party%40<20)) n,fx=@kid_c,false
 local bob=(ph%2==1) and 1 or 0
 dunk(p.x,p.y,5)
 ospr(n,p.x-8,p.y-16-bob,fx,kpals[kcol+1])
 clip()
end

function draw_critter(c)
 if c.k==1 then
  ospr1((c.t\5)%2==0 and @fly or @fly2,c.x-4,c.y-4,false,false,c.col)
 else
  spr((c.t\4)%2==0 and @bird or @bird2,c.x-4,c.y-4,1,1,c.dx<0)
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
   spr(@heart,x-4,y-4)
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
 spr(@star,96,1-s)
 local str=tostr(score)
 print(str,106,3,0)
 print(str,105,2,shown>0 and 10 or 7)
 -- flying stars
 for f in all(fx_star) do
  if (f.t>0) spr(@star,f.x-4,f.y-4)
 end
 -- which way to go?
 if (hint_t>0 and (hint_t\15)%2==0 or hint_t>60) and not inside then
  local dx,dy=hint_dir()
  if dx then
   local b=sin(fr/30)*2
   local x,y=60+dx*54,64+dy*50
   if dx~=0 then
    ospr1(@arrow,x+b*dx,y-4,dx<0,false)
   else
    ospr1(@arrow_d,x,y+b*dy,false,dy<0)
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
 spr(@star,46,y+46)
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
   ospr((tt\8)%2==0 and @kid_s or @kid_s2,x,62,false,kpals[kcol+1])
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
