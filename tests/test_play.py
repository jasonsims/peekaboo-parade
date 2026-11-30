"""Whole-game checks: the world is fully reachable, a bot can finish it, and a
random button-masher can't break it."""

import pytest

import autoplay
import fuzz


def test_every_area_and_hiding_spot_is_reachable():
    assert autoplay.main(["--check"]) == 0


@pytest.mark.parametrize("seed", [1, 2, 3])
def test_bot_finds_everyone_and_plays_again(seed):
    assert autoplay.main(["--seed", str(seed)]) == 0


@pytest.mark.parametrize("seed", [1, 2])
def test_button_mashing_never_breaks_the_game(seed):
    fuzz.run(frames=4000, seed=seed)  # raises on a crash, a stuck player or a leak
