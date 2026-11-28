require_relative "test_helper"

class SolverTest < Minitest::Test
  include LayoutHelper
  include Murdoku::Clues

  ANNA, BEAT, CLARA, VIKTOR = 0, 1, 2, 3

  def setup
    @layout = layout_from(<<~GRID)
      0. 0. 1. 1.
      0. 0. 1. 1.
      1. 1. 1. 1.
      1. 1. 1. 1.
    GRID
  end

  def solve(clues, limit: 1000)
    Murdoku::Solver.new(layout: @layout, people_count: 4, victim: VIKTOR, clues: clues).solutions(limit: limit)
  end

  def test_without_clues_there_are_many_solutions
    assert_operator solve([]).length, :>, 1
  end

  def test_everyone_gets_their_own_row_and_column
    solve([]).each do |positions|
      assert_equal 4, positions.map { |c| @layout.row(c) }.uniq.length
      assert_equal 4, positions.map { |c| @layout.col(c) }.uniq.length
    end
  end

  def test_exactly_one_person_shares_the_victims_room
    solutions = solve([InRoom.new(VIKTOR, 0)])

    refute_empty solutions
    solutions.each do |positions|
      assert_equal 2, positions.count { |c| @layout.room_of[c] == 0 }
    end
  end

  def test_pinning_three_people_leaves_one_solution
    clues = [
      InRow.new(ANNA, 0), InColumn.new(ANNA, 0),
      InRow.new(BEAT, 1), InColumn.new(BEAT, 1),
      InRow.new(VIKTOR, 2), InColumn.new(VIKTOR, 2)
    ]

    assert_equal [[0, 5, 15, 10]], solve(clues)
  end

  def test_contradicting_clues_have_no_solution
    assert_empty solve([Alone.new(ANNA), AloneWith.new(ANNA, BEAT)])
  end

  def test_nobody_stands_on_a_table
    layout = layout_from(<<~GRID)
      0X 0. 1. 1.
      0. 0. 1. 1.
      1. 1. 1. 1.
      1. 1. 1. 1.
    GRID
    solutions = Murdoku::Solver.new(layout: layout, people_count: 4, victim: VIKTOR, clues: []).solutions(limit: 1000)

    refute(solutions.flatten.include?(0))
  end

  def test_rejects_a_cast_that_does_not_fill_the_grid
    assert_raises(ArgumentError) { Murdoku::Solver.new(layout: @layout, people_count: 3, victim: 0, clues: []) }
  end

  def test_rejects_clues_about_strangers
    assert_raises(ArgumentError) { Murdoku::Solver.new(layout: @layout, people_count: 4, victim: 3, clues: [Alone.new(7)]) }
  end
end
