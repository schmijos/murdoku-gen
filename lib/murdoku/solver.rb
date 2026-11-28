module Murdoku
  # Backtracking search over placements: every person gets a walkable cell,
  # no two share a row or a column, every clue holds, and exactly one
  # other person shares the victim's room (the murderer rule).
  class Solver
    CROWD_CLUES = [Clues::Alone, Clues::AloneWith].freeze

    attr_reader :nodes

    def initialize(layout:, people_count:, victim:, clues:)
      raise ArgumentError, "one person per row and column" unless people_count == layout.size
      raise ArgumentError, "victim out of range" unless victim.between?(0, people_count - 1)
      raise ArgumentError, "clue mentions unknown person" unless clues.flat_map(&:persons).all? { |p| p.between?(0, people_count - 1) }

      @layout = layout
      @count = people_count
      @victim = victim
      @relations = clues.reject(&:unary?)
      @watching = Array.new(people_count) do |person|
        @relations.select { |c| c.persons.include?(person) || CROWD_CLUES.include?(c.class) }
      end
      @domains = Array.new(people_count) do |person|
        unary = clues.select { |c| c.unary? && c.person == person }
        layout.cells.select { |cell| layout.walkable?(cell) && unary.all? { |c| c.allows?(cell, layout) } }
      end
    end

    def solutions(limit: 2)
      raise ArgumentError, "limit must be positive" unless limit.positive?

      @nodes = 0
      @found = []
      @limit = limit
      search(Array.new(@count), Array.new(@layout.size, false), Array.new(@layout.size, false))
      @found
    end

    def unique? = solutions(limit: 2).length == 1

    private

    def search(positions, rows_used, cols_used)
      return if @found.length >= @limit

      @nodes += 1
      person, options = most_constrained(positions, rows_used, cols_used)
      if person.nil?
        @found << positions.dup if murderer_rule?(positions, complete: true)
        return
      end

      options.each do |cell|
        row = @layout.row(cell)
        col = @layout.col(cell)
        positions[person] = cell
        rows_used[row] = cols_used[col] = true
        search(positions, rows_used, cols_used) if consistent?(positions)
        rows_used[row] = cols_used[col] = false
        positions[person] = nil
        break if @found.length >= @limit
      end
    end

    # Forward checking: a person's options already have to agree with everyone placed,
    # and every free row and column still needs someone who can go there.
    def most_constrained(positions, rows_used, cols_used)
      best = nil
      best_options = nil
      rows = Array.new(@layout.size, false)
      cols = Array.new(@layout.size, false)
      @count.times do |person|
        next if positions[person]

        options = @domains[person].select do |cell|
          !rows_used[@layout.row(cell)] && !cols_used[@layout.col(cell)] && fits?(positions, person, cell)
        end
        return [person, options] if options.empty?

        options.each { |cell| rows[@layout.row(cell)] = cols[@layout.col(cell)] = true }
        if best_options.nil? || options.length < best_options.length
          best = person
          best_options = options
        end
      end
      return [best, []] if best && (rows_used.each_index.any? { |i| !rows_used[i] && !rows[i] } || cols_used.each_index.any? { |i| !cols_used[i] && !cols[i] })

      [best, best_options]
    end

    def fits?(positions, person, cell)
      positions[person] = cell
      @watching[person].all? { |clue| clue.check(positions, @layout) } && murderer_rule?(positions, complete: false)
    ensure
      positions[person] = nil
    end

    def consistent?(positions)
      @relations.all? { |clue| clue.check(positions, @layout) } && murderer_rule?(positions, complete: false)
    end

    def murderer_rule?(positions, complete:)
      victim_cell = positions[@victim]
      return true if victim_cell.nil?

      room = @layout.room_of[victim_cell]
      companions = positions.each_with_index.count { |cell, i| i != @victim && cell && @layout.room_of[cell] == room }
      complete ? companions == 1 : companions <= 1
    end
  end
end
