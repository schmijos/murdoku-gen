require_relative "test_helper"

class LayoutTest < Minitest::Test
  include LayoutHelper

  def setup
    @layout = layout_from(<<~GRID)
      0S 0P 1. 1.
      0. 0. 1X 1.
      2. 2. 2. 2B
      2T 2. 2. 2.
    GRID
  end

  def test_cells_are_numbered_row_by_row
    assert_equal 6, @layout.cell(1, 2)
    assert_equal 1, @layout.row(6)
    assert_equal 2, @layout.col(6)
  end

  def test_furniture_you_can_stand_on_is_walkable
    assert @layout.walkable?(@layout.cell(0, 0))
    assert @layout.walkable?(@layout.cell(2, 3))
    assert @layout.walkable?(@layout.cell(3, 0))
    assert @layout.walkable?(@layout.cell(1, 0))
  end

  def test_tables_plants_and_shelves_block_the_cell
    refute @layout.walkable?(@layout.cell(0, 1))
    refute @layout.walkable?(@layout.cell(1, 2))
  end

  def test_beside_means_orthogonally_adjacent
    assert @layout.beside?(@layout.cell(1, 1), :pflanze)
    refute @layout.beside?(@layout.cell(1, 0), :pflanze)
  end

  def test_beside_stops_at_room_walls
    refute @layout.beside?(@layout.cell(0, 2), :pflanze)
    refute @layout.beside?(@layout.cell(2, 2), :tisch)
  end

  def test_rooms_are_contiguous
    assert(@layout.rooms.each_index.all? { |r| @layout.contiguous_room?(r) })
  end

  def test_a_split_room_is_not_contiguous
    layout = layout_from(<<~GRID)
      0. 1. 0. 0.
      0. 1. 0. 0.
      0. 1. 0. 0.
      0. 1. 0. 0.
    GRID

    refute layout.contiguous_room?(0)
  end

  def test_rejects_unknown_objects
    assert_raises(ArgumentError) do
      Murdoku::Layout.new(size: 4, rooms: [Murdoku::Room.furnished("Bad", "im Bad")], room_of: [0] * 16, objects: [:sofa] + [nil] * 15)
    end
  end
end
