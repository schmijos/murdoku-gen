require "optparse"

module Murdoku
  class CLI
    DIFFICULTY_NAMES = {
      "sehr-leicht" => :sehr_leicht, "sehr_leicht" => :sehr_leicht, "leicht" => :leicht, "mittel" => :mittel, "schwer" => :schwer,
      "very-easy" => :sehr_leicht, "easy" => :leicht, "medium" => :mittel, "hard" => :schwer
    }.freeze
    DETECTIVE = "Eline"

    def self.start(argv, out: $stdout, err: $stderr)
      new.run(argv, out)
    rescue OptionParser::ParseError, ArgumentError => e
      err.puts e.message
      exit 1
    end

    def run(argv, out)
      options = {count: 1, size: 6, first: 1, output: "murdoku.pdf", difficulty: nil, detective: DETECTIVE}
      OptionParser.new do |o|
        o.banner = "Usage: bin/run [options]"
        o.on("-n", "--count N", Integer, "Anzahl Rätsel (Standard 1)") { options[:count] = it }
        o.on("-s", "--size N", Integer, "Rastergrösse 4–9 (Standard 6)") { options[:size] = it }
        o.on("-f", "--first N", Integer, "Nummer des ersten Falls, bestimmt den Zufall (Standard 1)") { options[:first] = it }
        o.on("-d", "--difficulty STUFE", DIFFICULTY_NAMES, "sehr-leicht, leicht, mittel oder schwer (Standard: gemischt)") { options[:difficulty] = it }
        o.on("-e", "--detektivin NAME", "Detektivin in allen Fällen (Standard #{DETECTIVE})") { options[:detective] = it }
        o.on("-o", "--output PATH", "PDF-Datei (Standard murdoku.pdf)") { options[:output] = it }
      end.parse!(argv)
      raise ArgumentError, "count must be positive" unless options[:count].positive?

      numbers = options[:first]...(options[:first] + options[:count])
      puzzles = numbers.map do |number|
        Generator.new(size: options[:size], number: number, difficulty: options[:difficulty], detective: options[:detective]).generate.tap do |p|
          out.puts "Fall #{number}: #{p.setting.title}, #{p.difficulty.to_s.tr("_", " ")}, #{p.clues.length} Hinweise"
        end
      end
      Renderer.new(puzzles).render_file(options[:output])
      out.puts "#{puzzles.length * 2} Seiten nach #{options[:output]} geschrieben (beidseitig drucken, lange Kante)."
    end
  end
end
