require_relative "test_helper"

class RaterTest < Minitest::Test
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

  def rate(clues)
    Murdoku::Rater.new(layout: @layout, people_count: 4, victim: VIKTOR, clues: clues).rate
  end

  def test_pinned_people_need_no_assumption
    rating = rate([
      InRow.new(ANNA, 0), InColumn.new(ANNA, 0),
      InRow.new(BEAT, 1), InColumn.new(BEAT, 1),
      InRow.new(VIKTOR, 2), InColumn.new(VIKTOR, 2)
    ])

    assert_equal 0, rating.level
    assert_equal :sehr_leicht, rating.difficulty
  end

  def test_records_where_everyone_ends_up_and_why
    clues = [
      InRow.new(ANNA, 0), InColumn.new(ANNA, 0),
      InRow.new(BEAT, 1), InColumn.new(BEAT, 1),
      InRow.new(CLARA, 3), InColumn.new(CLARA, 3)
    ]
    steps = rate(clues).steps

    assert_equal [ANNA, BEAT, CLARA, VIKTOR], steps.map(&:person)
    assert_equal [0, 5, 15, 10], steps.map(&:cell)
    assert_equal [Murdoku::Reasons::Clue.new(InRow.new(ANNA, 0)), Murdoku::Reasons::Clue.new(InColumn.new(ANNA, 0))], steps.first.reasons
    assert_includes steps.last.reasons, Murdoku::Reasons::Blocked.new([ANNA, BEAT, CLARA])
  end

  def test_the_only_person_who_can_reach_the_victim_is_with_the_victim
    rating = rate([
      InRow.new(VIKTOR, 0), InColumn.new(VIKTOR, 0),
      NotInRoom.new(BEAT, 0), NotInRoom.new(CLARA, 0),
      InRow.new(BEAT, 2), InColumn.new(BEAT, 2)
    ])

    assert_equal 0, rating.level
    assert_includes rating.steps.find { |s| s.person == ANNA }.reasons, Murdoku::Reasons::OnlyCompanion.new
  end

  def test_contradicting_clues_are_rejected
    assert_raises(ArgumentError) { rate([InRoom.new(ANNA, 0), NotInRoom.new(ANNA, 0)]) }
  end

  def test_difficulty_follows_level_and_assumptions
    assert_equal :sehr_leicht, Murdoku::Rater::Rating.new(0, 0).difficulty
    assert_equal :leicht, Murdoku::Rater::Rating.new(1, 1).difficulty
    assert_equal :leicht, Murdoku::Rater::Rating.new(1, 2).difficulty
    assert_equal :mittel, Murdoku::Rater::Rating.new(1, 3).difficulty
    assert_equal :mittel, Murdoku::Rater::Rating.new(1, 5).difficulty
    assert_equal :schwer, Murdoku::Rater::Rating.new(1, 6).difficulty
    assert_equal :schwer, Murdoku::Rater::Rating.new(1, 10).difficulty
    assert_equal :zu_schwer, Murdoku::Rater::Rating.new(1, 11).difficulty
    assert_equal :zu_schwer, Murdoku::Rater::Rating.new(2, 0).difficulty
  end

  def test_ratings_order_by_level_then_assumptions
    assert_operator Murdoku::Rater::Rating.new(0, 0), :<, Murdoku::Rater::Rating.new(1, 1)
    assert_operator Murdoku::Rater::Rating.new(1, 9), :<, Murdoku::Rater::Rating.new(2, 0)
    assert_operator Murdoku::Rater::Rating.new(1, 2), :<, Murdoku::Rater::Rating.new(1, 3)
  end
end
