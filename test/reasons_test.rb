require_relative "test_helper"

class ReasonsTest < Minitest::Test
  include LayoutHelper
  include Murdoku::Clues

  Reasons = Murdoku::Reasons

  def setup
    @layout = layout_from(<<~GRID)
      0S 0P 1. 1.
      0. 0. 1X 1.
      2. 2. 2. 2B
      2T 2. 2. 2.
    GRID
    @people = [
      Murdoku::Person.new("Anna", "Köchin", true),
      Murdoku::Person.new("Beat", "Gärtner", false),
      Murdoku::Person.new("Viktor", "Hausherr", false)
    ]
  end

  def sentence(person, cell, *reasons) = Murdoku::Step.new(person, cell, reasons).sentence(@people, @layout)

  def test_a_clue_becomes_a_because_clause_about_the_subject
    assert_equal "Anna war in A1 (Salon), weil sie in einem Sessel sass.",
      sentence(0, 0, Reasons::Clue.new(OnObject.new(0, :sessel)))
  end

  def test_a_repeated_pronoun_is_left_out
    assert_equal "Beat war in B2 (Salon), weil er im Salon war und neben einer Pflanze war.",
      sentence(1, 5, Reasons::Clue.new(InRoom.new(1, 0)), Reasons::Clue.new(Beside.new(1, :pflanze)))
  end

  def test_clues_about_others_keep_their_names
    assert_equal "Beat war in D2 (Keller), weil Anna genau eine Reihe nördlich von Beat war.",
      sentence(1, 7, Reasons::Clue.new(OneRowNorth.new(0, 1)))
  end

  def test_occupied_rows_and_columns
    assert_equal "Viktor war in C4 (Estrich), weil die Reihen und Spalten von Anna und Beat schon besetzt sind.",
      sentence(2, 14, Reasons::Blocked.new([0, 1]))
  end

  def test_assumptions_name_what_would_go_wrong
    assert_equal "Anna war in A1 (Salon), weil sie in keinem der Felder B3 und C4 sein kann, da sonst für Beat kein Feld mehr bliebe; " \
      "und sonst niemand mehr in Spalte A passt.",
      sentence(0, 0, Reasons::Assumption.new([9, 14], Reasons::NoCell.new(1)), Reasons::OnlyFit.new(:col, 0))
  end

  def test_rules_about_the_victim
    assert_equal "Viktor war in A1 (Salon), weil beim Opfer jemand gewesen sein muss.", sentence(2, 0, Reasons::NeedsCompany.new)
    assert_equal "Beat war in B2 (Salon), weil nur noch er zum Opfer gelangen kann.", sentence(1, 5, Reasons::OnlyCompanion.new)
  end
end
