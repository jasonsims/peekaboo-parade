"""Game behaviour, in the headless harness. Each test pins down something a
5-year-old would notice (or a bug we already fixed once)."""

from conftest import SFX, sfx_calls, start_game


def test_finding_a_friend_plays_its_voice_without_clashing_sounds():
    p = start_game()
    for _ in range(120):  # walk right into the puppy's bush
        p.log()
        p.step(1, "r")
        if p.g.found == 1:
            break
    assert p.g.found == 1
    calls = sfx_calls(p.log())
    # voice and jingle get their own channels (music owns 0-1)...
    assert (SFX["v_puppy"], 3) in calls
    assert (SFX["found"], 2) in calls
    # ...and nothing else competes for them on that frame
    assert not [c for c in calls if c[0] in (SFX["rustle"], SFX["bump"])]


def test_pushing_into_a_hiding_spot_is_not_a_wall_bump():
    p = start_game()
    p.step(80, "r")  # find the puppy, then keep pushing into its bush
    p.log()
    p.lua("p.x,p.y=200,190")  # flush against the bush again
    p.step(30, "r")
    assert SFX["bump"] not in [c[0] for c in sfx_calls(p.log())]


def test_holding_the_button_cannot_skip_the_finale():
    p = start_game()
    p.lua("for a in all(anims) do find(a) end")
    p.step(300)  # friends found all over the world run back to the parade
    assert p.g.party is not None
    p.step(400, "x")  # held (with auto-repeat) the whole time
    assert p.g.found == 9 and p.g.party is not None
    p.step(1, "")  # let go...
    p.step(1, "x")  # ...and press again: new game
    assert p.g.found == 0 and p.g.party is None


def test_parade_sings_one_voice_at_a_time():
    p = start_game()
    p.lua("for i=1,8 do find(anims[i]) end")  # home is now empty
    p.step(90)
    p.step(1, "x")  # call with nobody hiding here
    parade = p.g.parade
    sings = [(parade[i]["sing"], parade[i]["vlen"]) for i in range(1, len(parade) + 1)]
    assert len(sings) == 8
    for (t0, vlen), (t1, _) in zip(sings, sings[1:], strict=False):
        assert t1 - t0 == vlen + 4, "each voice should finish before the next starts"
    p.log()
    p.step(400)
    voices = {c[0] for c in sfx_calls(p.log()) if c[1] == 3}
    assert {p.g.anims[i]["voice"] for i in range(1, 9)} <= voices


def test_walk_counters_wrap_instead_of_overflowing():
    p = start_game()
    p.lua("find(anims[1])")
    p.step(80)
    p.lua("anims[1].wt=0x707e p.wt=0x707e")
    p.step(10, "l")
    assert 0 <= p.g.anims[1]["wt"] < 20
    assert 0 <= p.g.p["wt"] < 20


def test_found_friend_does_not_answer_a_call_afterwards():
    p = start_game()
    p.lua("p.x,p.y,rx,ry,camx,camy=184,60,1,0,128,0 enter_room()")  # meadow
    p.step(1, "x")  # the bunny will answer in 24 frames...
    assert p.g.anims[2]["answer"]
    p.lua("find(anims[2])")  # ...but is found first
    assert p.g.anims[2]["answer"] is None
    p.log()
    p.step(40)
    assert SFX["v_bunny"] not in [c[0] for c in sfx_calls(p.log())]


def test_fanfare_follows_the_music_setting():
    for music_on, expect in ((True, True), (False, False)):
        p = start_game()
        p.lua(f"music_on={'true' if music_on else 'false'}")
        p.lua("for a in all(anims) do find(a) end")
        p.log()
        p.step(300)
        assert p.g.party is not None
        assert ("music 8" in p.log()) == expect


def test_no_water_ripples_while_scrolling_between_rooms():
    p = start_game()
    p.lua("p.x,p.y,rx,ry,camx,camy=64,252,0,1,0,128 enter_room()")  # pond, bottom exit
    for _ in range(30):
        p.step(1, "d")
        if p.g.trans is not None:
            break
    assert p.g.trans is not None
    while p.g.trans is not None:
        p.step(1)
        new = p.lua("local n=0 for q in all(parts) do if q.k==9 and q.t<=1 then n+=1 end end return n")
        assert new == 0


def test_footprints_on_paths_are_path_coloured_and_skip_the_dusk_woods():
    def prints(ri, mx, my, way):
        p = start_game()
        x, y = ri % 3 * 128 + mx * 16 + 8, ri // 3 * 128 + my * 16 + 14
        p.lua(f"p.x,p.y,rx,ry={x},{y},{ri % 3},{ri // 3} camx,camy=rx*128,ry*128 enter_room()")
        p.step(30, way)
        return p.lua("local s='' for q in all(parts) do if q.k==6 then s..=q.c..',' end end return s")

    snow = prints(2, 1, 4, "r")  # snowhill's path: brown prints, not grey snow ones
    assert snow and set(snow.rstrip(",").split(",")) == {"9"}
    assert prints(8, 3, 1, "d") == ""  # particles skip the night tint, so none there


def test_the_face_bar_never_hides_the_kid_in_a_top_exit():
    # a playtester stood in a top exit, fully under the face bar, and
    # thought everyone was lost: going up starts while at least a third of
    # the kid still shows below the bar, and coming down lands them clear
    p = start_game()
    p.lua("for i in all({1,2,3}) do find(anims[i]) end")
    p.step(60)
    for ri in range(3, 9):  # every room with a room above it
        for lx in range(53, 76, 3):  # anywhere across the opening
            up = ri - 3  # start at the bottom exit of the room above
            x, y = up % 3 * 128 + lx, up // 3 * 128 + 118
            p.lua(f"p.x,p.y,rx,ry={x},{y},{up % 3},{up // 3} camx,camy=rx*128,ry*128 trans=nil enter_room()")
            if p.lua("return hit(p.x,p.y)"):
                continue
            for way, dest in (("d", ri), ("u", up)):
                for _ in range(120):
                    p.step(1, way)
                    if p.g.trans is None:
                        assert p.g.p["y"] - p.g.camy >= 17, (ri, lx, way)  # 5+ of 16px below the 12px bar
                    if p.g.trans is None and p.g.ry * 3 + p.g.rx == dest and (way == "u" or p.g.p["y"] % 128 < 100):
                        break
                while p.g.trans is not None:
                    p.step(1, "")
                assert p.lua("return room_of(p.x,p.y-3)") == dest, (ri, lx, way)
                assert p.g.p["y"] - p.g.camy >= (28 if way == "d" else 17), (ri, lx, way)
