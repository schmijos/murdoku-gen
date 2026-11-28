module Murdoku
  ObjectType = Data.define(:key, :name, :indefinite, :walkable, :verb)

  OBJECTS = {
    sessel: ObjectType.new(:sessel, "Sessel", "einem Sessel", true, "sass in einem Sessel"),
    bett: ObjectType.new(:bett, "Bett", "einem Bett", true, "lag auf einem Bett"),
    teppich: ObjectType.new(:teppich, "Teppich", "einem Teppich", true, "stand auf einem Teppich"),
    tisch: ObjectType.new(:tisch, "Tisch", "einem Tisch", false, nil),
    pflanze: ObjectType.new(:pflanze, "Pflanze", "einer Pflanze", false, nil),
    kommode: ObjectType.new(:kommode, "Kommode", "einer Kommode", false, nil)
  }.freeze

  # furniture lists the objects that belong in the room; repeats make an object more likely.
  Room = Data.define(:name, :dative, :furniture) do
    def self.furnished(name, dative, **counts)
      raise ArgumentError, "unknown furniture in #{name}" unless counts.keys.all? { |k| OBJECTS.key?(k) }

      new(name, dative, counts.flat_map { |key, count| [key] * count }.freeze)
    end

    def to_s = name
  end

  # rooms[cell] is a room index, objects[cell] an OBJECTS key or nil; cell = row * size + col.
  class Layout
    attr_reader :size, :rooms, :room_of, :objects

    def initialize(size:, rooms:, room_of:, objects:)
      raise ArgumentError, "size must be at least 4" unless size >= 4
      raise ArgumentError, "room_of must cover every cell" unless room_of.length == size * size
      raise ArgumentError, "objects must cover every cell" unless objects.length == size * size
      raise ArgumentError, "unknown room index" unless room_of.all? { |r| r.between?(0, rooms.length - 1) }
      raise ArgumentError, "unknown object" unless objects.compact.all? { |o| OBJECTS.key?(o) }

      @size = size
      @rooms = rooms.freeze
      @room_of = room_of.freeze
      @objects = objects.freeze
      @neighbours = Array.new(size * size) { |cell| compute_neighbours(cell) }.freeze
      @cells_of_room = rooms.each_index.map { |r| cells.select { |c| room_of[c] == r }.freeze }.freeze
    end

    def cells = (0...size * size)
    def row(cell) = cell / size
    def col(cell) = cell % size
    def cell(row, col) = row * size + col
    def object_at(cell) = objects[cell] && OBJECTS.fetch(objects[cell])
    def walkable?(cell) = object_at(cell).nil? || object_at(cell).walkable
    def room_at(cell) = rooms[room_of[cell]]
    def cells_of_room(room_index) = @cells_of_room[room_index]

    # "Neben" means orthogonally adjacent and inside the same room.
    def neighbours(cell) = @neighbours[cell]

    def beside?(cell, object_key)
      neighbours(cell).any? { |n| objects[n] == object_key }
    end

    def contiguous_room?(room_index)
      members = cells_of_room(room_index)
      return false if members.empty?

      seen = [members.first]
      queue = [members.first]
      until queue.empty?
        current = queue.shift
        neighbours(current).each do |n|
          next if seen.include?(n)

          seen << n
          queue << n
        end
      end
      seen.length == members.length
    end

    private

    def compute_neighbours(cell)
      r = row(cell)
      c = col(cell)
      [[r - 1, c], [r + 1, c], [r, c - 1], [r, c + 1]]
        .select { |rr, cc| rr.between?(0, size - 1) && cc.between?(0, size - 1) }
        .map { |rr, cc| cell(rr, cc) }
        .select { |n| room_of[n] == room_of[cell] }
    end
  end
end
