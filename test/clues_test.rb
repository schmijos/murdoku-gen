require_relative "test_helper"

class CluesTest < Minitest::Test
  include LayoutHelper
  include Murdoku::Clues

  def setup
    @layout = layout_from(<<~GRID)
      0S 0P 1. 1.
      0. 0. 1X 1.
      2. 2. 2. 2B
      2T 2. 2. 2.
    GRID
    @people = people("Anna", "Beat", "Clara", "Viktor")
  end

  def at(row, col) = @layout.cell(row, col)

  def test_room_clues
    positions = [at(0, 0), nil, nil, nil]

    assert InRoom.new(0, 0).check(positions, @layout)
    refute InRoom.new(0, 1).check(positions, @layout)
    assert NotInRoom.new(0, 1).check(positions, @layout)
    refute NotInRoom.new(0, 0).check(positions, @layout)
  end

  def test_object_clues
    positions = [at(0, 0), at(1, 1), nil, nil]

    assert OnObject.new(0, :sessel).check(positions, @layout)
    refute OnObject.new(1, :sessel).check(positions, @layout)
    assert OnFloor.new(1).check(positions, @layout)
    assert Beside.new(1, :pflanze).check(positions, @layout)
    refute Beside.new(0, :tisch).check(positions, @layout)
  end

  def test_unplaced_people_satisfy_every_clue
    nobody = [nil] * 4

    assert InRow.new(0, 3).check(nobody, @layout)
    assert SameRoom.new(0, 1).check(nobody, @layout)
    assert Alone.new(2).check(nobody, @layout)
  end

  def test_directions_use_north_as_up
    positions = [at(0, 2), at(1, 3), at(3, 0), nil]

    assert OneRowNorth.new(0, 1).check(positions, @layout)
    refute OneRowNorth.new(1, 0).check(positions, @layout)
    assert OneColumnWest.new(0, 1).check(positions, @layout)
    assert NorthOf.new(0, 2).check(positions, @layout)
    assert WestOf.new(2, 0).check(positions, @layout)
    refute WestOf.new(0, 2).check(positions, @layout)
  end

  def test_alone_fails_as_soon_as_someone_joins
    assert Alone.new(0).check([at(0, 0), at(2, 1), nil, nil], @layout)
    refute Alone.new(0).check([at(0, 0), at(1, 1), nil, nil], @layout)
  end

  def test_alone_with_fails_for_a_third_person_in_the_room
    assert AloneWith.new(0, 1).check([at(2, 0), at(3, 1), nil, nil], @layout)
    refute AloneWith.new(0, 1).check([at(2, 0), at(3, 1), at(2, 3), nil], @layout)
    refute AloneWith.new(0, 1).check([at(2, 0), at(0, 2), nil, nil], @layout)
  end

  def test_texts_are_german_sentences
    assert_equal "Anna sass in einem Sessel.", OnObject.new(0, :sessel).text(@people, @layout)
    assert_equal "Beat war neben einer Pflanze.", Beside.new(1, :pflanze).text(@people, @layout)
    assert_equal "Clara war genau eine Reihe nördlich von Viktor.", OneRowNorth.new(2, 3).text(@people, @layout)
    assert_equal "Anna war in Spalte C.", InColumn.new(0, 2).text(@people, @layout)
    assert_equal "Beat war allein mit Clara.", AloneWith.new(1, 2).text(@people, @layout)
  end
end
