import sys
from copy import deepcopy
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from xiangqi import Game


def empty_game():
    game = Game()
    game.board = [[None] * 9 for _ in range(10)]
    return game


def test_red_moves_first_and_black_cannot_move_out_of_turn():
    game = Game()

    assert game.turn == "r"
    assert game.moves((0, 6)) == [[0, 5]]
    assert game.moves((0, 3)) == []


def test_horse_cannot_jump_over_its_leg():
    game = empty_game()
    game.board[4][4] = "rH"

    assert game.pseudo((4, 4), (6, 3))
    game.board[4][5] = "rP"
    assert not game.pseudo((4, 4), (6, 3))


def test_elephant_eye_and_river_rules():
    game = empty_game()
    game.board[9][2] = "rE"

    assert game.pseudo((2, 9), (4, 7))
    game.board[8][3] = "rP"
    assert not game.pseudo((2, 9), (4, 7))

    game.board[8][3] = None
    game.board[9][2] = None
    game.board[5][2] = "rE"
    assert not game.pseudo((2, 5), (4, 3))


def test_cannon_requires_one_screen_to_capture():
    game = empty_game()
    game.board[4][0] = "rC"
    game.board[4][4] = "bP"

    assert not game.pseudo((0, 4), (4, 4))
    game.board[4][2] = "rP"
    assert game.pseudo((0, 4), (4, 4))
    game.board[4][3] = "bP"
    assert not game.pseudo((0, 4), (4, 4))


def test_generals_cannot_face_and_a_blocking_piece_cannot_expose_them():
    game = empty_game()
    game.board[9][4] = "rK"
    game.board[0][4] = "bK"

    assert game.checked("r")
    assert game.checked("b")

    game.board[5][4] = "rR"
    assert not game.checked("r")
    assert not game.legal((4, 5), (3, 5))


def test_king_cannot_move_into_a_rook_attack():
    game = empty_game()
    game.board[9][4] = "rK"
    game.board[0][3] = "bK"
    game.board[5][3] = "bR"

    assert not game.checked("r")
    assert not game.legal((4, 9), (3, 9))
    assert game.legal((4, 9), (4, 8))


def test_general_is_checked_but_cannot_be_captured_as_a_move():
    game = empty_game()
    game.board[9][4] = "rK"
    game.board[0][4] = "bK"
    game.board[5][4] = "rP"
    game.board[0][0] = "rR"

    assert game.pseudo((0, 0), (4, 0))
    assert not game.legal((0, 0), (4, 0))


def test_undo_restores_board_and_turn():
    game = Game()
    original_board = deepcopy(game.board)

    game.move((0, 6), (0, 5))
    assert game.turn == "b"
    game.undo()

    assert game.board == original_board
    assert game.turn == "r"
    assert game.history == []


def test_finished_game_has_no_move_hints():
    game = Game()
    game.winner = "r"

    assert game.moves((0, 6)) == []
