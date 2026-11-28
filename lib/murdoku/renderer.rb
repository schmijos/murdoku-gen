require "prawn"

Prawn::Fonts::AFM.hide_m17n_warning = true

module Murdoku
  # Two A4 pages per puzzle: the case on the front, the solution on the back.
  class Renderer
    INK = "222222"
    LINE = "B5AFA4"
    ACCENT = "8B1E1E"
    ROOM_TINTS = %w[F4EAD5 DFEAF3 E6F0DC F4E0DC E8E2F1 EFEDD6 DCEEEB F3E6D9 E4E4E4].freeze
    WALKABLE = %i[sessel bett teppich].freeze
    LEGEND_HEIGHT = 9.5 * 72 / 25.4
    VERDICT_HEIGHT = 16 * 72 / 25.4
    BLOCKING = %i[tisch pflanze kommode].freeze
    CARPET_OPACITY = 0.35

    def initialize(puzzles)
      raise ArgumentError, "at least one puzzle" if puzzles.empty?

      @puzzles = puzzles
    end

    def render
      document = Prawn::Document.new(page_size: "A4", margin: mm(15), info: {Title: "Murdoku", Creator: "murdoku"})
      @pdf = document
      @puzzles.each_with_index do |puzzle, index|
        @pdf.start_new_page unless index.zero?
        front(puzzle)
        @pdf.start_new_page
        back(puzzle)
      end
      document.render
    end

    def render_file(path) = File.binwrite(path, render)

    private

    def mm(value) = value * 72 / 25.4

    def front(puzzle)
      header(puzzle, "Fall Nr. #{puzzle.number}")
      @pdf.font("Times-Roman", style: :italic, size: 11.5) do
        @pdf.text puzzle.intro, color: INK, leading: 2
      end
      @pdf.move_down mm(5)
      columns, column_height = statement_columns(puzzle)
      below = LEGEND_HEIGHT + rules_height(puzzle) + mm(9) + column_height + VERDICT_HEIGHT
      grid(puzzle, solved: false, side: (@pdf.cursor - mm(8) - below).clamp(mm(90), mm(130)))
      legend
      rules(puzzle)
      statements(columns)
      verdict
    end

    def back(puzzle)
      header(puzzle, "Lösung zu Fall Nr. #{puzzle.number}")
      paragraphs = explanation(puzzle)
      size, side = fit_explanation(paragraphs)
      grid(puzzle, solved: true, side: side)
      @pdf.move_down mm(2)
      verdict_text(puzzle)
      @pdf.move_down mm(5)
      @pdf.font("Helvetica", style: :bold, size: 9) { @pdf.text "SO KOMMST DU DRAUF", character_spacing: 1.5, color: ACCENT }
      @pdf.move_down mm(2)
      @pdf.font("Times-Roman", size: size) do
        paragraphs.each do |paragraph|
          @pdf.text paragraph, inline_format: true, color: INK, leading: 1
          @pdf.move_down mm(1.5)
        end
      end
    end

    def verdict_text(puzzle)
      murderer = puzzle.people[puzzle.murderer]
      victim = puzzle.people[puzzle.victim]
      room = puzzle.layout.room_at(puzzle.solution[puzzle.victim])
      @pdf.font("Times-Roman", size: 15) do
        @pdf.text "#{murderer.culprit_title}: <b>#{murderer.first_name}</b>, #{murderer.role_with_article}.",
          inline_format: true, color: ACCENT
      end
      @pdf.move_down mm(1)
      alone = murderer.female ? "als Einzige" : "als Einziger"
      @pdf.font("Times-Roman", size: 11.5) do
        @pdf.text "#{murderer.pronoun} war #{alone} mit #{victim.first_name} allein #{room.dative}.", color: INK
      end
    end

    def explanation(puzzle)
      puzzle.rating.steps.each_with_index.map do |step, i|
        head, because = step.sentence(puzzle.people, puzzle.layout).split(", weil ", 2)
        "<b>#{i + 1}. #{head}</b>, weil #{because}"
      end
    end

    VERDICT_BLOCK = 34 * 72 / 25.4

    # Shrinks the type before the grid, so the back always stays one page.
    def fit_explanation(paragraphs)
      [11, 10.5, 10, 9.5, 9, 8.5, 8].each do |size|
        text = measured("Times-Roman", size) do
          paragraphs.sum { |p| @pdf.height_of(p, inline_format: true, leading: 1) + mm(1.5) }
        end
        side = @pdf.cursor - mm(8) - VERDICT_BLOCK - text
        return [size, [side, mm(120)].min] if side >= mm(80)
      end
      [8, mm(70)]
    end

    def header(puzzle, subtitle)
      top = @pdf.cursor
      @pdf.font("Helvetica", style: :bold, size: 9) do
        @pdf.text "MURDOKU  ·  #{puzzle.setting.title.upcase}", character_spacing: 2, color: ACCENT
      end
      difficulty_badge(puzzle.difficulty, top)
      @pdf.move_down mm(1)
      @pdf.font("Times-Roman", style: :bold, size: 24) { @pdf.text subtitle, color: INK }
      @pdf.stroke_color ACCENT
      @pdf.line_width 1.2
      @pdf.stroke_horizontal_rule
      @pdf.move_down mm(4)
    end

    def difficulty_badge(difficulty, top)
      level = Rater::DIFFICULTIES.index(difficulty)
      right = @pdf.bounds.width
      @pdf.fill_color ACCENT
      @pdf.font("Helvetica", style: :bold, size: 9) do
        @pdf.text_box difficulty.to_s.tr("_", " ").upcase, at: [right - mm(70), top], width: mm(52), align: :right, character_spacing: 2
      end
      @pdf.stroke_color ACCENT
      @pdf.line_width 0.8
      Rater::DIFFICULTIES.length.times do |i|
        center = [right - mm(14.5) + i * mm(4), top - mm(1.3)]
        (i <= level) ? @pdf.fill_circle(center, mm(1.3)) : @pdf.stroke_circle(center, mm(1.3))
      end
    end

    def grid(puzzle, solved:, side: mm(130))
      layout = puzzle.layout
      cell = side / layout.size
      left = (@pdf.bounds.width - side) / 2
      top = @pdf.cursor - mm(5)

      layout.cells.each do |c|
        x, y = left + layout.col(c) * cell, top - layout.row(c) * cell
        @pdf.fill_color ROOM_TINTS[layout.room_of[c] % ROOM_TINTS.length]
        @pdf.fill_rectangle [x, y], cell, cell
      end
      layout.cells.each do |c|
        x, y = left + layout.col(c) * cell, top - layout.row(c) * cell
        draw_object(layout.objects[c], x, y - cell * 0.12, cell) if layout.objects[c]
      end
      cell_lines(layout, left, top, cell)
      room_walls(layout, left, top, cell)
      room_labels(layout, left, top, cell)
      coordinates(layout, left, top, cell)
      compass(left + side + mm(4), top)
      placements(puzzle, left, top, cell) if solved

      @pdf.move_cursor_to top - side - mm(3)
    end

    def cell_lines(layout, left, top, cell)
      @pdf.stroke_color LINE
      @pdf.line_width 0.4
      @pdf.dash(1.5, space: 1.5)
      (1...layout.size).each do |i|
        @pdf.stroke_line [left + i * cell, top], [left + i * cell, top - layout.size * cell]
        @pdf.stroke_line [left, top - i * cell], [left + layout.size * cell, top - i * cell]
      end
      @pdf.undash
    end

    def room_walls(layout, left, top, cell)
      @pdf.stroke_color INK
      @pdf.line_width 2.2
      @pdf.cap_style :projecting_square
      n = layout.size
      layout.cells.each do |c|
        r, col = layout.row(c), layout.col(c)
        x, y = left + col * cell, top - r * cell
        @pdf.stroke_line [x + cell, y], [x + cell, y - cell] if col < n - 1 && layout.room_of[c] != layout.room_of[c + 1]
        @pdf.stroke_line [x, y - cell], [x + cell, y - cell] if r < n - 1 && layout.room_of[c] != layout.room_of[c + n]
      end
      @pdf.line_width 3
      @pdf.stroke_rectangle [left, top], n * cell, n * cell
      @pdf.cap_style :butt
    end

    def room_labels(layout, left, top, cell)
      layout.rooms.each_index do |index|
        first = layout.cells_of_room(index).min
        row_cells = layout.cells_of_room(index).select { |c| layout.row(c) == layout.row(first) }
        width = row_cells.length * cell - mm(2)
        @pdf.fill_color INK
        name = layout.rooms[index].name.upcase
        @pdf.font("Helvetica", style: :bold) do
          scale = [1, width / (@pdf.width_of(name, size: 6.5) + 0.6 * name.length)].min
          @pdf.text_box name, at: [left + layout.col(first) * cell + mm(1.2), top - layout.row(first) * cell - mm(1)],
            width: width + mm(1), size: 6.5 * scale, character_spacing: 0.6 * scale, single_line: true
        end
      end
    end

    def coordinates(layout, left, top, cell)
      @pdf.fill_color INK
      @pdf.font("Helvetica", size: 9) do
        layout.size.times do |i|
          @pdf.text_box Clues::COLUMN_LETTERS[i], at: [left + i * cell, top + mm(4.5)], width: cell, align: :center
          @pdf.text_box (i + 1).to_s, at: [left - mm(6), top - i * cell - cell / 2 + mm(1.5)], width: mm(4.5), align: :right
        end
      end
    end

    def compass(x, y)
      @pdf.fill_color INK
      @pdf.fill_polygon [x + mm(2.5), y], [x, y - mm(5)], [x + mm(2.5), y - mm(4)], [x + mm(5), y - mm(5)]
      @pdf.font("Helvetica", style: :bold, size: 9) do
        @pdf.text_box "N", at: [x, y - mm(5.5)], width: mm(5), align: :center
      end
    end

    def placements(puzzle, left, top, cell)
      layout = puzzle.layout
      puzzle.people.each_with_index do |person, i|
        c = puzzle.solution[i]
        cx = left + layout.col(c) * cell + cell / 2
        cy = top - layout.row(c) * cell - cell / 2 - cell * 0.04
        radius = cell * 0.3
        colour = (i == puzzle.victim || i == puzzle.murderer) ? ACCENT : INK
        @pdf.fill_color "FFFFFF"
        @pdf.fill_circle [cx, cy], radius
        @pdf.stroke_color colour
        @pdf.line_width((i == puzzle.murderer) ? 2.4 : 1.2)
        @pdf.stroke_circle [cx, cy], radius
        label = (i == puzzle.victim) ? "#{person.initial}†" : person.initial
        @pdf.fill_color colour
        @pdf.font("Times-Roman", style: :bold) do
          @pdf.text_box label, at: [cx - radius, cy + radius * 0.5], width: radius * 2, height: radius * 1.3,
            size: radius * 1.05, align: :center, valign: :center
        end
      end
    end

    def legend
      @pdf.fill_color INK
      icon = mm(7)
      y = @pdf.cursor
      label_y = y - mm(2.3)
      x = 0
      @pdf.font("Helvetica", size: 8.5) do
        @pdf.text_box "Begehbar:", at: [x, label_y], width: mm(20)
        x += mm(16)
        WALKABLE.each do |key|
          draw_object(key, x, y, icon)
          @pdf.fill_color INK
          @pdf.text_box OBJECTS[key].name, at: [x + icon + mm(0.5), label_y], width: mm(20)
          x += mm(23)
        end
        x += mm(4)
        @pdf.text_box "Nicht begehbar:", at: [x, label_y], width: mm(26)
        x += mm(24)
        BLOCKING.each do |key|
          draw_object(key, x, y, icon)
          @pdf.fill_color INK
          @pdf.text_box OBJECTS[key].name, at: [x + icon + mm(0.5), label_y], width: mm(20)
          x += mm(22)
        end
      end
      @pdf.move_down LEGEND_HEIGHT
    end

    def rules_text(puzzle)
      "<b>Regeln.</b> Trage alle #{puzzle.layout.size} Personen (das Opfer mitgezählt) mit ihrem Anfangsbuchstaben ins Raster ein. " \
        "In jeder Reihe und jeder Spalte steht genau eine Person. Man kann in Sesseln sitzen, auf Betten liegen und " \
        "auf Teppichen stehen, aber nicht auf Tischen, Pflanzen oder Kommoden. «Neben» heisst direkt links, rechts, " \
        "oberhalb oder unterhalb und im selben Raum. Norden ist oben. " \
        "<b>Der Täter ist die einzige Person, die mit dem Opfer allein im Raum war.</b>"
    end

    def rules_text_height(puzzle)
      measured("Helvetica", 8.5) { @pdf.height_of(rules_text(puzzle), inline_format: true, width: @pdf.bounds.width - mm(6), leading: 1) }
    end

    def rules_height(puzzle) = rules_text_height(puzzle) + mm(9)

    def rules(puzzle)
      @pdf.fill_color "F2EEE6"
      @pdf.fill_rectangle [0, @pdf.cursor], @pdf.bounds.width, rules_text_height(puzzle) + mm(4)
      @pdf.fill_color INK
      @pdf.bounding_box([mm(3), @pdf.cursor - mm(2)], width: @pdf.bounds.width - mm(6)) do
        @pdf.font("Helvetica", size: 8.5) { @pdf.text rules_text(puzzle), inline_format: true, leading: 1, color: INK }
      end
      @pdf.move_down mm(5)
    end

    STATEMENT_GAP = 8 * 72 / 25.4

    def statement_columns(puzzle)
      width = (@pdf.bounds.width - STATEMENT_GAP) / 2
      entries = puzzle.people.each_index.map { |i| statement_entry(puzzle, i) }
      heights = entries.map { |e| entry_height(e, width) }
      split = (1..entries.length).find { |k| heights.first(k).sum >= heights.sum / 2.0 } || entries.length
      [[entries.first(split), entries.drop(split)], [heights.first(split).sum, heights.drop(split).sum].max]
    end

    def statements(columns)
      width = (@pdf.bounds.width - STATEMENT_GAP) / 2
      top = @pdf.cursor
      bottoms = columns.each_with_index.map do |column, index|
        @pdf.bounding_box([index * (width + STATEMENT_GAP), top], width: width) do
          column.each { |entry| draw_entry(entry) }
        end
        @pdf.cursor
      end
      @pdf.move_cursor_to bottoms.min
    end

    def statement_entry(puzzle, person)
      p = puzzle.people[person]
      title = (person == puzzle.victim) ? "#{p.first_name}, Opfer" : "#{p.first_name}, #{p.role}"
      lines = puzzle.clues_for(person).map { |c| c.text(puzzle.people, puzzle.layout) }
      lines = ["Wo die Leiche lag, verrät dir niemand."] if person == puzzle.victim
      {initial: p.initial, title: title, lines: lines, victim: person == puzzle.victim}
    end

    def entry_height(entry, width)
      body = measured("Times-Roman", 11) { entry[:lines].sum { |l| @pdf.height_of("– #{l}", width: width - mm(8)) } }
      mm(6) + body + mm(2.5)
    end

    # Prawn's font block returns the font, not the block's value.
    def measured(name, size)
      result = nil
      @pdf.font(name, size: size) { result = yield }
      result
    end

    def draw_entry(entry)
      top = @pdf.cursor
      colour = entry[:victim] ? ACCENT : INK
      @pdf.stroke_color colour
      @pdf.line_width 1
      @pdf.stroke_circle [mm(3), top - mm(2.6)], mm(2.8)
      @pdf.fill_color colour
      @pdf.font("Times-Roman", style: :bold, size: 11) do
        @pdf.text_box entry[:initial], at: [0, top - mm(0.6)], width: mm(6), align: :center
        @pdf.text_box entry[:title], at: [mm(8), top - mm(0.6)], width: @pdf.bounds.width - mm(8)
      end
      @pdf.move_down mm(6)
      @pdf.indent(mm(8)) do
        @pdf.font("Times-Roman", size: 11) do
          entry[:lines].each { |line| @pdf.text "– #{line}", color: INK }
        end
      end
      @pdf.move_down mm(2.5)
    end

    def verdict
      y = mm(8)
      @pdf.fill_color INK
      @pdf.font("Times-Roman", style: :bold, size: 12) do
        @pdf.text_box "Wer war es?", at: [0, y], width: mm(30)
      end
      @pdf.stroke_color INK
      @pdf.line_width 0.6
      @pdf.stroke_line [mm(27), y - mm(4)], [mm(100), y - mm(4)]
      @pdf.font("Helvetica", style: :italic, size: 8) do
        @pdf.text_box "Lösung auf der Rückseite", at: [0, y - mm(0.8)], width: @pdf.bounds.width, align: :right, color: "777777"
      end
    end

    ICONS = File.expand_path("../../assets/moebel", __dir__)

    # PNG keeps width and height at bytes 16..23 of its header.
    ICON_RATIOS = OBJECTS.keys.to_h do |key|
      width, height = File.binread(File.join(ICONS, "#{key}.png"), 24)[16, 8].unpack("NN")
      [key, width.to_f / height]
    end.freeze

    # Draws an object picture centred in the square whose top-left corner is (x, y).
    def draw_object(key, x, y, size)
      ratio = ICON_RATIOS.fetch(key)
      box = size * 0.76
      width, height = (ratio >= 1) ? [box, box / ratio] : [box * ratio, box]
      @pdf.transparent((key == :teppich) ? CARPET_OPACITY : 1) do
        @pdf.image File.join(ICONS, "#{key}.png"), at: [x + (size - width) / 2, y - (size - height) / 2], width: width, height: height
      end
    end
  end
end
