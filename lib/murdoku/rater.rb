module Murdoku
  # Solves a puzzle the way a person would and rates it by the reasoning it needs:
  # level 0 – direct eliminations only (rows, columns, clues against what is already known),
  # level 1 – also "if X stood here, someone would have nowhere left to go", counted as assumptions,
  # level 2 – even that gets stuck, so it takes chains of such assumptions.
  # Along the main line it records why each person ends up where they are.
  class Rater
    DIFFICULTIES = %i[sehr_leicht leicht mittel schwer].freeze
    ASSUMPTIONS = {leicht: 1..2, mittel: 3..5, schwer: 6..10}.freeze
    BANDS = (DIFFICULTIES + [:zu_schwer]).freeze

    Rating = Data.define(:level, :assumptions, :steps) do
      include Comparable

      def initialize(level:, assumptions:, steps: [])
        super
      end

      def difficulty
        return :sehr_leicht if level.zero?
        return :zu_schwer if level > 1

        ASSUMPTIONS.find { |_, range| range.cover?(assumptions) }&.first || :zu_schwer
      end

      def band = BANDS.index(difficulty)
      def <=>(other) = [level, assumptions] <=> [other.level, other.assumptions]
    end

    # The partial murderer rule: nobody joins a victim who already has company.
    MurderRule = Data.define(:victim) do
      def persons = [victim]

      def check(positions, layout)
        cell = positions[victim]
        return true if cell.nil?

        room = layout.room_of[cell]
        positions.each_with_index.count { |other, i| i != victim && other && layout.room_of[other] == room } <= 1
      end
    end

    CROWD_CLUES = [Clues::Alone, Clues::AloneWith, MurderRule].freeze

    def initialize(layout:, people_count:, victim:, clues:)
      raise ArgumentError, "one person per row and column" unless people_count == layout.size
      raise ArgumentError, "victim out of range" unless victim.between?(0, people_count - 1)

      @layout = layout
      @count = people_count
      @victim = victim
      @unary = clues.select(&:unary?)
      @relations = clues.reject(&:unary?) + [MurderRule.new(victim)]
    end

    def rate
      @tracing = true
      @reasons = Array.new(@count) { [] }
      @steps = []
      domains = propagate(initial_domains)
      raise ArgumentError, "clues contradict each other" if domains.nil?
      return Rating.new(0, 0, @steps) if solved?(domains)

      assumptions = 0
      while (person, cell, failure = refutable(domains))
        assumptions += 1
        narrow(domains, person, domains[person] - [cell], Reasons::Assumption.new([cell], failure))
        domains = propagate(domains)
        raise ArgumentError, "clues contradict each other" if domains.nil?
        return Rating.new(1, assumptions, @steps) if solved?(domains)
      end
      Rating.new(2, assumptions, @steps)
    end

    private

    def initial_domains
      domains = Array.new(@count) { @layout.cells.select { |cell| @layout.walkable?(cell) } }
      @unary.each do |clue|
        kept = domains[clue.person].select { |cell| clue.allows?(cell, @layout) }
        narrow(domains, clue.person, kept, Reasons::Clue.new(clue)) if kept.length < domains[clue.person].length
      end
      domains
    end

    def solved?(domains) = domains.all? { |d| d.length == 1 }

    def refutable(domains)
      @tracing = false
      @count.times do |person|
        next if domains[person].length == 1

        domains[person].each do |cell|
          trial = domains.map(&:dup)
          trial[person] = [cell]
          return [person, cell, @failure] if propagate(trial).nil?
        end
      end
      nil
    ensure
      @tracing = true
    end

    def narrow(domains, person, kept, reason)
      domains[person] = kept
      return unless @tracing

      note(person, reason)
      return unless kept.length == 1 && @steps.none? { |s| s.person == person }

      @steps << Step.new(person, kept.first, @reasons[person].dup)
    end

    def note(person, reason)
      list = @reasons[person]
      blocked = list.index { |r| r.is_a?(Reasons::Blocked) }
      assumed = list.index { |r| r.is_a?(Reasons::Assumption) && r.failure == reason.failure } if reason.is_a?(Reasons::Assumption)
      if reason.is_a?(Reasons::Blocked) && blocked
        list[blocked] = Reasons::Blocked.new((list[blocked].by + reason.by).uniq)
      elsif assumed
        list[assumed] = Reasons::Assumption.new(list[assumed].cells + reason.cells, reason.failure)
      elsif !list.include?(reason)
        list << reason
      end
    end

    def fail(failure)
      @failure = failure
      nil
    end

    # Returns the narrowed domains, or nil on a contradiction (described in @failure).
    def propagate(domains)
      loop do
        empty = domains.index(&:empty?)
        return fail(Reasons::NoCell.new(empty)) if empty

        changed = place_singles(domains)
        return nil if changed.nil?

        hidden = hidden_singles(domains)
        return nil if hidden.nil?

        company = company_for_victim(domains)
        return nil if company.nil?

        changed |= hidden | company
        changed |= apply_clues(domains)
        return domains unless changed
      end
    end

    def place_singles(domains)
      changed = false
      domains.each_with_index do |domain, person|
        next unless domain.length == 1

        row = @layout.row(domain.first)
        col = @layout.col(domain.first)
        domains.each_with_index do |other, i|
          next if i == person

          kept = other.reject { |c| @layout.row(c) == row || @layout.col(c) == col }
          next if kept.length == other.length
          return fail(Reasons::NoCell.new(i)) if kept.empty?

          narrow(domains, i, kept, Reasons::Blocked.new([person]))
          changed = true
        end
      end
      changed
    end

    # Every row and every column holds exactly one person.
    def hidden_singles(domains)
      changed = false
      [:row, :col].each do |axis|
        @layout.size.times do |line|
          holders = domains.each_index.select { |p| domains[p].any? { |c| @layout.public_send(axis, c) == line } }
          return fail(Reasons::NoLine.new(axis, line)) if holders.empty?
          next unless holders.length == 1

          person = holders.first
          kept = domains[person].select { |c| @layout.public_send(axis, c) == line }
          next if kept.length == domains[person].length

          narrow(domains, person, kept, Reasons::OnlyFit.new(axis, line))
          changed = true
        end
      end
      changed
    end

    # Someone has to be with the victim: a room nobody else can reach is no crime scene,
    # and if only one person can reach the crime scene, that person is there.
    def company_for_victim(domains)
      changed = false
      reachable = ->(room) { domains.each_index.select { |p| p != @victim && domains[p].any? { |c| @layout.room_of[c] == room } } }
      kept = domains[@victim].select { |c| reachable.call(@layout.room_of[c]).any? }
      return fail(Reasons::NoCompany.new) if kept.empty?

      if kept.length < domains[@victim].length
        narrow(domains, @victim, kept, Reasons::NeedsCompany.new)
        changed = true
      end
      rooms = kept.map { |c| @layout.room_of[c] }.uniq
      return changed unless rooms.length == 1

      companions = reachable.call(rooms.first)
      return changed unless companions.length == 1

      person = companions.first
      inside = domains[person].select { |c| @layout.room_of[c] == rooms.first }
      return changed if inside.length == domains[person].length

      narrow(domains, person, inside, Reasons::OnlyCompanion.new)
      true
    end

    def apply_clues(domains)
      changed = false
      @relations.each do |clue|
        watched = CROWD_CLUES.include?(clue.class) ? (0...@count) : clue.persons
        reason = clue.is_a?(MurderRule) ? Reasons::Crowded.new : Reasons::Clue.new(clue)
        watched.each do |person|
          next if domains[person].length == 1 && !clue.persons.include?(person)

          kept = domains[person].select { |cell| supported?(clue, person, cell, domains) }
          next if kept.length == domains[person].length

          narrow(domains, person, kept, reason)
          changed = true
        end
      end
      changed
    end

    def supported?(clue, person, cell, domains)
      positions = domains.map { |d| (d.length == 1) ? d.first : nil }
      positions[person] = cell
      open = clue.persons.reject { |p| p == person || positions[p] }
      assign(clue, positions, open, domains)
    end

    def assign(clue, positions, open, domains)
      return clue.check(positions, @layout) if open.empty?

      first, *rest = open
      taken = positions.compact
      domains[first].any? do |cell|
        next false if taken.any? { |t| @layout.row(t) == @layout.row(cell) || @layout.col(t) == @layout.col(cell) }

        positions[first] = cell
        assign(clue, positions, rest, domains).tap { positions[first] = nil }
      end
    end
  end
end
