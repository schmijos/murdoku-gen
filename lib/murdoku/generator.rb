module Murdoku
  Puzzle = Data.define(:number, :setting, :layout, :people, :victim, :solution, :clues, :intro, :rating) do
    def difficulty = rating.difficulty

    def murderer
      room = layout.room_of[solution[victim]]
      people.each_index.find { |i| i != victim && layout.room_of[solution[i]] == room }
    end

    def suspects = people.each_index.reject { |i| i == victim }
    def clues_for(person) = clues.select { |c| c.persons.first == person }
  end

  class Generator
    ROOMS_BY_SIZE = {4 => 3, 5 => 4, 6 => 5, 7 => 6, 8 => 7, 9 => 8}.freeze
    CLUE_WEIGHTS = {
      Clues::InRoom => 4, Clues::NotInRoom => 2, Clues::OnObject => 4, Clues::OnFloor => 1,
      Clues::Beside => 4, Clues::SameRoom => 1.5, Clues::OtherRoom => 1, Clues::AloneWith => 2,
      Clues::Alone => 1.5, Clues::OneRowNorth => 1, Clues::OneColumnWest => 1,
      Clues::NorthOf => 1, Clues::WestOf => 1, Clues::InRow => 0.4, Clues::InColumn => 0.4
    }.freeze

    # detective is the reader's name; every case casts her as the detective.
    def initialize(size: 6, number: 1, setting: nil, difficulty: nil, detective: nil)
      raise ArgumentError, "size must be between 4 and 9" unless ROOMS_BY_SIZE.key?(size)
      raise ArgumentError, "number must be positive" unless number.positive?
      raise ArgumentError, "difficulty must be one of #{Rater::DIFFICULTIES.join(", ")}" unless difficulty.nil? || Rater::DIFFICULTIES.include?(difficulty)

      @difficulty = difficulty
      @detective = detective
      raise ArgumentError, "detective needs a name" if detective && detective.strip.empty?

      @size = size
      @number = number
      @random = Random.new(number * 7919 + size)
      @setting = setting || SETTINGS[(number - 1) % SETTINGS.length]
      raise ArgumentError, "setting has too few suspects" if @setting.suspects.length < size - 1
    end

    MAX_ATTEMPTS = 1000

    def generate
      MAX_ATTEMPTS.times do
        layout = build_layout
        solution = place_people(layout)
        next unless solution

        clues = choose_clues(layout, solution)
        next unless clues

        clues, rating = match_difficulty(layout, clues, solution)
        next unless clues

        puzzle = Puzzle.new(@number, @setting, layout, @people, @victim, solution, clues, intro, rating)
        assert_puzzle(puzzle)
        return puzzle
      end
      raise "no #{@difficulty} case found for a #{@size}×#{@size} grid"
    end

    private

    def build_layout
      rects = split_into_rooms
      room_of = Array.new(@size * @size)
      rects.each_with_index do |(r, c, h, w), index|
        h.times { |dr| w.times { |dc| room_of[(r + dr) * @size + c + dc] = index } }
      end
      rooms = @setting.rooms.sample(rects.length, random: @random)
      Layout.new(size: @size, rooms: rooms, room_of: room_of, objects: furnish(rects, rooms))
    end

    def split_into_rooms
      rects = [[0, 0, @size, @size]]
      while rects.length < ROOMS_BY_SIZE.fetch(@size)
        splittable = rects.select { |_, _, h, w| h * w >= 6 && [h, w].max >= 2 }
        break if splittable.empty?

        rect = splittable.max_by { |_, _, h, w| h * w + @random.rand }
        rects.delete(rect)
        rects.concat(split(*rect))
      end
      rects
    end

    # Cuts across the longer side where possible; each part keeps at least three cells.
    def split(r, c, h, w)
      horizontal = (h == w) ? @random.rand < 0.5 : h > w
      length, breadth = horizontal ? [h, w] : [w, h]
      cuts = (1...length).select { |cut| cut * breadth >= 3 && (length - cut) * breadth >= 3 }
      cut = cuts.min_by { |x| (x - length / 2.0).abs + @random.rand * length / 2.0 }
      if horizontal
        [[r, c, cut, w], [r + cut, c, h - cut, w]]
      else
        [[r, c, h, cut], [r, c + cut, h, w - cut]]
      end
    end

    def furnish(rects, rooms)
      objects = Array.new(@size * @size)
      rects.zip(rooms).each do |(r, c, h, w), room|
        cells = (0...h).flat_map { |dr| (0...w).map { |dc| (r + dr) * @size + c + dc } }
        count = (cells.length * (0.35 + @random.rand * 0.2)).round.clamp(1, cells.length - 2)
        cells.sample(count, random: @random).each { |cell| objects[cell] = room.furniture.sample(random: @random) }
      end
      objects
    end

    def place_people(layout)
      @victim_person = @setting.victims.sample(random: @random)
      @people = @setting.suspects.sample(@size - 1, random: @random).sort_by(&:first_name) + [@victim_person]
      @victim = @people.length - 1

      200.times do
        columns = (0...@size).to_a.shuffle(random: @random)
        cells = columns.each_with_index.map { |col, row| layout.cell(row, col) }
        next unless cells.all? { |cell| layout.walkable?(cell) }

        solution = cells.shuffle(random: @random)
        victim_room = layout.room_of[solution[@victim]]
        companions = solution.each_with_index.count { |cell, i| i != @victim && layout.room_of[cell] == victim_room }
        return solution if companions == 1
      end
      nil
    end

    # Adds clues that rule out a competing solution until only one placement is left,
    # then drops every clue the remaining ones already imply.
    def choose_clues(layout, solution)
      candidates = weighted_shuffle(true_clues(layout, solution))
      chosen = []
      loop do
        found = Solver.new(layout: layout, people_count: @size, victim: @victim, clues: chosen).solutions(limit: 2)
        rival = found.find { |s| s != solution }
        break unless rival

        clue = candidates.find { |c| !chosen.include?(c) && !c.check(rival, layout) }
        return nil unless clue

        chosen << clue
      end
      minimal = chosen.reverse.each_with_object(chosen.dup) do |clue, kept|
        trial = kept - [clue]
        kept.replace(trial) if Solver.new(layout: layout, people_count: @size, victim: @victim, clues: trial).unique?
      end
      give_everyone_a_clue(minimal, candidates)
    end

    # Minimal clue sets come out at any difficulty. One that is too hard gets extra clues,
    # each the first that makes it easier without dropping below the wanted band; one that is too easy is discarded.
    def match_difficulty(layout, clues, solution)
      wanted = @difficulty ? [rank(@difficulty)] * 2 : [rank(:sehr_leicht), rank(:schwer)]
      rating = rate(layout, clues)
      return nil if rating.band < wanted.first

      spare = weighted_shuffle(true_clues(layout, solution)) - clues
      while rating.band > wanted.last
        easier = spare.lazy.map { |clue| [clue, rate(layout, clues + [clue])] }
          .find { |_, r| r < rating && r.band >= wanted.first }
        return nil unless easier

        clue, rating = easier
        clues = sorted(clues + [clue])
        spare.delete(clue)
      end
      [clues, rating]
    end

    def rank(difficulty) = Rater::BANDS.index(difficulty)

    def rate(layout, clues)
      Rater.new(layout: layout, people_count: @size, victim: @victim, clues: clues).rate
    end

    def give_everyone_a_clue(clues, candidates)
      suspects.each do |person|
        next if clues.any? { |c| c.persons.first == person }

        extra = candidates.find { |c| c.unary? && c.person == person }
        clues << extra if extra
      end
      sorted(clues)
    end

    def sorted(clues) = clues.sort_by { |c| [c.persons.first, c.unary? ? 0 : 1] }

    def suspects = @people.each_index.reject { |i| i == @victim }

    def true_clues(layout, solution)
      clues = []
      suspects.each do |p|
        cell = solution[p]
        room = layout.room_of[cell]
        clues << Clues::InRoom.new(p, room)
        layout.rooms.each_index { |r| clues << Clues::NotInRoom.new(p, r) unless r == room }
        clues << (layout.objects[cell] ? Clues::OnObject.new(p, layout.objects[cell]) : Clues::OnFloor.new(p))
        layout.neighbours(cell).filter_map { |n| layout.objects[n] }.uniq.each { |o| clues << Clues::Beside.new(p, o) }
        clues << Clues::InRow.new(p, layout.row(cell)) << Clues::InColumn.new(p, layout.col(cell))
        roommates = @people.each_index.select { |q| q != p && layout.room_of[solution[q]] == room }
        clues << Clues::Alone.new(p) if roommates.empty?

        suspects.each do |q|
          next if q == p

          qcell = solution[q]
          clues << ((layout.room_of[qcell] == room) ? Clues::SameRoom.new(p, q) : Clues::OtherRoom.new(p, q))
          clues << Clues::AloneWith.new(p, q) if roommates == [q]
          clues << Clues::OneRowNorth.new(p, q) if layout.row(cell) == layout.row(qcell) - 1
          clues << Clues::OneColumnWest.new(p, q) if layout.col(cell) == layout.col(qcell) - 1
          clues << Clues::NorthOf.new(p, q) if layout.row(cell) < layout.row(qcell) - 1
          clues << Clues::WestOf.new(p, q) if layout.col(cell) < layout.col(qcell) - 1
        end
      end
      clues
    end

    def weighted_shuffle(clues)
      clues.sort_by { |c| -(@random.rand**(1.0 / CLUE_WEIGHTS.fetch(c.class))) }
    end

    def intro
      template = (@detective ? @setting.detective_intros : @setting.intros).sample(random: @random)
      format(template, victim: @victim_person.first_name, victim_role: @victim_person.role_with_article, detective: @detective)
    end

    def assert_puzzle(puzzle)
      raise "clue contradicts solution" unless puzzle.clues.all? { |c| c.check(puzzle.solution, puzzle.layout) }
      raise "initials collide" unless puzzle.people.map(&:initial).uniq.length == puzzle.people.length
      raise "rooms must be contiguous" unless puzzle.layout.rooms.each_index.all? { |r| puzzle.layout.contiguous_room?(r) }
      solver = Solver.new(layout: puzzle.layout, people_count: @size, victim: @victim, clues: puzzle.clues)
      raise "puzzle is not uniquely solvable" unless solver.solutions(limit: 2) == [puzzle.solution]
      raise "puzzle missed its difficulty" unless @difficulty.nil? || puzzle.difficulty == @difficulty
      raise "puzzle is outside every difficulty" unless Rater::DIFFICULTIES.include?(puzzle.difficulty)
      raise "a clue mentions the victim" if puzzle.clues.any? { |c| c.persons.include?(@victim) }
      raise "explanation misses someone" unless puzzle.rating.steps.map(&:person).sort == (0...@size).to_a
    end
  end
end
