module Murdoku
  # Why the rater ruled out cells for a person, phrased as German "weil" clauses
  # (verb last). subject is the person the sentence is about, who becomes a pronoun.
  module Reasons
    def self.cell_name(layout, cell) = "#{Clues::COLUMN_LETTERS[layout.col(cell)]}#{layout.row(cell) + 1}"

    def self.line_name(axis, line) = (axis == :row) ? "Reihe #{line + 1}" : "Spalte #{Clues::COLUMN_LETTERS[line]}"

    def self.listing(words)
      (words.length <= 1) ? words.join : "#{words[0..-2].join(", ")} und #{words.last}"
    end

    def self.name(people, person, subject)
      (person == subject) ? people[person].pronoun.downcase : people[person].first_name
    end

    Clue = Data.define(:clue) do
      def clause(people, layout, subject)
        _name, verb, rest = clue.text(people, layout).chomp(".").split(" ", 3)
        "#{Reasons.name(people, clue.persons.first, subject)} #{rest} #{verb}"
      end
    end

    Blocked = Data.define(:by) do
      def clause(people, _layout, _subject)
        names = Reasons.listing(by.map { |p| people[p].first_name })
        (by.length == 1) ? "Reihe und Spalte von #{names} schon besetzt sind" : "die Reihen und Spalten von #{names} schon besetzt sind"
      end
    end

    OnlyFit = Data.define(:axis, :line) do
      def clause(_people, _layout, _subject) = "sonst niemand mehr in #{Reasons.line_name(axis, line)} passt"
    end

    NeedsCompany = Data.define do
      def clause(_people, _layout, _subject) = "beim Opfer jemand gewesen sein muss"
    end

    OnlyCompanion = Data.define do
      def clause(people, _layout, subject) = "nur noch #{Reasons.name(people, subject, subject)} zum Opfer gelangen kann"
    end

    Crowded = Data.define do
      def clause(_people, _layout, _subject) = "höchstens eine Person beim Opfer war"
    end

    Assumption = Data.define(:cells, :failure) do
      def clause(people, layout, subject)
        names = cells.map { |c| Reasons.cell_name(layout, c) }
        where = (names.length == 1) ? "nicht in #{names.first}" : "in keinem der Felder #{Reasons.listing(names)}"
        "#{Reasons.name(people, subject, subject)} #{where} sein kann, da sonst #{failure.clause(people, layout, subject)}"
      end
    end

    NoCell = Data.define(:person) do
      def clause(people, _layout, subject)
        if person == subject
          "die Hinweise zu #{(people[person].pronoun == "Sie") ? "ihr" : "ihm"} nicht mehr aufgingen"
        else
          "für #{people[person].first_name} kein Feld mehr bliebe"
        end
      end
    end

    NoLine = Data.define(:axis, :line) do
      def clause(_people, _layout, _subject) = "niemand mehr in #{Reasons.line_name(axis, line)} passte"
    end

    NoCompany = Data.define do
      def clause(_people, _layout, _subject) = "niemand beim Opfer wäre"
    end
  end

  # One line of the explanation: where a person was and why only that cell is left.
  Step = Data.define(:person, :cell, :reasons) do
    def sentence(people, layout)
      pronoun = "#{people[person].pronoun.downcase} "
      clauses = reasons.map { |r| r.clause(people, layout, person) }
      clauses = clauses.each_with_index.map do |clause, i|
        (i.positive? && clause.start_with?(pronoun) && clauses[i - 1].start_with?(pronoun)) ? clause.delete_prefix(pronoun) : clause
      end
      because = if clauses.any? { |c| c.include?(",") } && clauses.length > 1
        "#{clauses[0..-2].join("; ")}; und #{clauses.last}"
      else
        Reasons.listing(clauses)
      end
      "#{people[person].first_name} war in #{Reasons.cell_name(layout, cell)} (#{layout.room_at(cell).name}), weil #{because}."
    end
  end
end
