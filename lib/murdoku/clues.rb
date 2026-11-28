module Murdoku
  # Every clue answers check(positions, layout) for a partial placement:
  # false only when the placed people already violate it.
  # positions[person] is a cell index or nil.
  module Clues
    COLUMN_LETTERS = ("A".."Z").to_a.freeze

    module Unary
      def persons = [person]
      def unary? = true

      def check(positions, layout)
        cell = positions[person]
        cell.nil? || allows?(cell, layout)
      end
    end

    module Relation
      def persons = [a, b]
      def unary? = false

      def check(positions, layout)
        pa = positions[a]
        pb = positions[b]
        return true if pa.nil? || pb.nil?

        holds?(pa, pb, layout)
      end
    end

    InRoom = Data.define(:person, :room) do
      include Unary

      def allows?(cell, layout) = layout.room_of[cell] == room
      def text(people, layout) = "#{people[person]} war #{layout.rooms[room].dative}."
    end

    NotInRoom = Data.define(:person, :room) do
      include Unary

      def allows?(cell, layout) = layout.room_of[cell] != room
      def text(people, layout) = "#{people[person]} war nicht #{layout.rooms[room].dative}."
    end

    OnObject = Data.define(:person, :object) do
      include Unary

      def allows?(cell, layout) = layout.objects[cell] == object
      def text(people, _layout) = "#{people[person]} #{OBJECTS.fetch(object).verb}."
    end

    OnFloor = Data.define(:person) do
      include Unary

      def allows?(cell, layout) = layout.objects[cell].nil?
      def text(people, _layout) = "#{people[person]} stand auf dem blanken Boden."
    end

    Beside = Data.define(:person, :object) do
      include Unary

      def allows?(cell, layout) = layout.beside?(cell, object)
      def text(people, _layout) = "#{people[person]} war neben #{OBJECTS.fetch(object).indefinite}."
    end

    InRow = Data.define(:person, :row) do
      include Unary

      def allows?(cell, layout) = layout.row(cell) == row
      def text(people, _layout) = "#{people[person]} war in Reihe #{row + 1}."
    end

    InColumn = Data.define(:person, :column) do
      include Unary

      def allows?(cell, layout) = layout.col(cell) == column
      def text(people, _layout) = "#{people[person]} war in Spalte #{COLUMN_LETTERS.fetch(column)}."
    end

    SameRoom = Data.define(:a, :b) do
      include Relation

      def holds?(pa, pb, layout) = layout.room_of[pa] == layout.room_of[pb]
      def text(people, _layout) = "#{people[a]} war im selben Raum wie #{people[b]}."
    end

    OtherRoom = Data.define(:a, :b) do
      include Relation

      def holds?(pa, pb, layout) = layout.room_of[pa] != layout.room_of[pb]
      def text(people, _layout) = "#{people[a]} war nicht im selben Raum wie #{people[b]}."
    end

    OneRowNorth = Data.define(:a, :b) do
      include Relation

      def holds?(pa, pb, layout) = layout.row(pa) == layout.row(pb) - 1
      def text(people, _layout) = "#{people[a]} war genau eine Reihe nördlich von #{people[b]}."
    end

    OneColumnWest = Data.define(:a, :b) do
      include Relation

      def holds?(pa, pb, layout) = layout.col(pa) == layout.col(pb) - 1
      def text(people, _layout) = "#{people[a]} war genau eine Spalte westlich von #{people[b]}."
    end

    NorthOf = Data.define(:a, :b) do
      include Relation

      def holds?(pa, pb, layout) = layout.row(pa) < layout.row(pb)
      def text(people, _layout) = "#{people[a]} war irgendwo nördlich von #{people[b]}."
    end

    WestOf = Data.define(:a, :b) do
      include Relation

      def holds?(pa, pb, layout) = layout.col(pa) < layout.col(pb)
      def text(people, _layout) = "#{people[a]} war irgendwo westlich von #{people[b]}."
    end

    Alone = Data.define(:person) do
      def persons = [person]
      def unary? = false

      def check(positions, layout)
        cell = positions[person]
        return true if cell.nil?

        room = layout.room_of[cell]
        positions.each_with_index.none? { |other, i| i != person && other && layout.room_of[other] == room }
      end

      def text(people, _layout) = "#{people[person]} war allein im Raum."
    end

    AloneWith = Data.define(:a, :b) do
      def persons = [a, b]
      def unary? = false

      def check(positions, layout)
        rooms = [positions[a], positions[b]].compact.map { |cell| layout.room_of[cell] }.uniq
        return false if rooms.length > 1

        positions.each_with_index.none? do |other, i|
          i != a && i != b && other && rooms.include?(layout.room_of[other])
        end
      end

      def text(people, _layout) = "#{people[a]} war allein mit #{people[b]}."
    end
  end
end
