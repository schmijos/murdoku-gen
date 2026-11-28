require_relative "test_helper"

class GeneratorTest < Minitest::Test
  PUZZLES = [[4, 1], [5, 2], [6, 3], [6, 4], [7, 5]].map do |size, number|
    Murdoku::Generator.new(size: size, number: number).generate
  end

  def test_every_puzzle_has_exactly_one_solution
    PUZZLES.each do |puzzle|
      solver = Murdoku::Solver.new(layout: puzzle.layout, people_count: puzzle.people.length, victim: puzzle.victim, clues: puzzle.clues)

      assert_equal [puzzle.solution], solver.solutions(limit: 2)
    end
  end

  def test_the_murderer_is_alone_with_the_victim
    PUZZLES.each do |puzzle|
      victim_room = puzzle.layout.room_of[puzzle.solution[puzzle.victim]]
      roommates = puzzle.suspects.select { |i| puzzle.layout.room_of[puzzle.solution[i]] == victim_room }

      assert_equal [puzzle.murderer], roommates
    end
  end

  def test_every_clue_is_true
    PUZZLES.each do |puzzle|
      assert(puzzle.clues.all? { |clue| clue.check(puzzle.solution, puzzle.layout) })
    end
  end

  def test_every_suspect_has_a_statement
    PUZZLES.each do |puzzle|
      puzzle.suspects.each { |i| refute_empty puzzle.clues_for(i), "#{puzzle.people[i]} in case #{puzzle.number}" }
    end
  end

  def test_no_clue_mentions_the_victim
    PUZZLES.each do |puzzle|
      assert(puzzle.clues.none? { |clue| clue.persons.include?(puzzle.victim) }, "case #{puzzle.number}")
    end
  end

  def test_furniture_belongs_in_its_room
    PUZZLES.each do |puzzle|
      layout = puzzle.layout
      layout.cells.each do |cell|
        next unless layout.objects[cell]

        assert_includes layout.room_at(cell).furniture, layout.objects[cell], "#{layout.room_at(cell).name} in case #{puzzle.number}"
      end
    end
  end

  def test_beds_stand_only_in_bedrooms
    bedrooms = Murdoku::SETTINGS.flat_map(&:rooms).select { |room| room.furniture.include?(:bett) }.map(&:name).uniq

    assert_equal %w[Gästezimmer Schlafzimmer Suite], bedrooms.sort
  end

  def test_the_explanation_places_everyone_where_the_solution_has_them
    PUZZLES.each do |puzzle|
      steps = puzzle.rating.steps

      assert_equal puzzle.people.each_index.to_a, steps.map(&:person).sort
      steps.each { |step| assert_equal puzzle.solution[step.person], step.cell }
      steps.each { |step| assert_match(/, weil .+\.\z/, step.sentence(puzzle.people, puzzle.layout)) }
    end
  end

  def test_without_a_wish_the_difficulty_is_one_of_the_three
    PUZZLES.each { |puzzle| assert_includes Murdoku::Rater::DIFFICULTIES, puzzle.difficulty }
  end

  def test_the_grid_has_rooms_of_several_cells
    PUZZLES.each do |puzzle|
      assert_equal Murdoku::Generator::ROOMS_BY_SIZE.fetch(puzzle.layout.size), puzzle.layout.rooms.length
      puzzle.layout.rooms.each_index { |r| assert_operator puzzle.layout.cells_of_room(r).length, :>=, 3 }
    end
  end

  def test_the_case_number_reproduces_the_puzzle
    again = Murdoku::Generator.new(size: 6, number: 3).generate

    assert_equal PUZZLES[2].solution, again.solution
    assert_equal PUZZLES[2].clues, again.clues
  end

  def test_hits_every_requested_difficulty
    Murdoku::Rater::DIFFICULTIES.each do |difficulty|
      [1, 2].each do |number|
        puzzle = Murdoku::Generator.new(size: 6, number: number, difficulty: difficulty).generate
        rating = Murdoku::Rater.new(layout: puzzle.layout, people_count: 6, victim: puzzle.victim, clues: puzzle.clues).rate

        assert_equal difficulty, rating.difficulty, "case #{number}"
        assert_equal rating, puzzle.rating
      end
    end
  end

  def test_every_puzzle_can_be_solved_without_guessing
    PUZZLES.each { |puzzle| assert_operator puzzle.rating.level, :<=, 1 }
  end

  def test_the_detective_stars_in_every_case
    Murdoku::Rater::DIFFICULTIES.each do |difficulty|
      puzzle = Murdoku::Generator.new(number: 1, difficulty: difficulty, detective: "Eline").generate

      assert_includes puzzle.intro, "Detektivin Eline", difficulty
    end
  end

  def test_without_a_detective_nobody_is_named
    puzzle = Murdoku::Generator.new(number: 1, difficulty: :sehr_leicht).generate

    refute_includes puzzle.intro, "Detektivin"
  end

  def test_people_go_by_their_first_name_only
    PUZZLES.each do |puzzle|
      puzzle.people.each { |person| refute_includes person.to_s, " " }
      refute_match(/%\{/, puzzle.intro)
    end
  end

  def test_rejects_unknown_difficulties
    assert_raises(ArgumentError) { Murdoku::Generator.new(difficulty: :brutal) }
  end

  def test_rejects_grids_too_small_for_a_murder
    assert_raises(ArgumentError) { Murdoku::Generator.new(size: 3) }
  end
end
