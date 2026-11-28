require "minitest/autorun"
require_relative "../lib/murdoku"

module LayoutHelper
  OBJECT_CODES = {"S" => :sessel, "B" => :bett, "T" => :teppich, "X" => :tisch, "P" => :pflanze, "R" => :kommode, "." => nil}.freeze

  # Each token is a room index followed by an object code, e.g. "0S" is a chair in room 0.
  def layout_from(picture, room_names: %w[Salon Keller Estrich])
    tokens = picture.split
    size = Math.sqrt(tokens.length).to_i
    rooms = room_names.map { |name| Murdoku::Room.furnished(name, "im #{name}") }
    Murdoku::Layout.new(
      size: size,
      rooms: rooms.first(tokens.map { |t| t[0].to_i }.max + 1),
      room_of: tokens.map { |t| t[0].to_i },
      objects: tokens.map { |t| OBJECT_CODES.fetch(t[1]) }
    )
  end

  def people(*names)
    names.map { |name| Murdoku::Person.new(name, "Gast", false) }
  end
end
