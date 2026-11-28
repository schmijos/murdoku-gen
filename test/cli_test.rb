require_relative "test_helper"
require "tmpdir"
require "pdf/reader"

class CLITest < Minitest::Test
  def test_writes_a_booklet_with_front_and_back_per_case
    Dir.mktmpdir do |dir|
      path = File.join(dir, "fälle.pdf")
      out = StringIO.new

      Murdoku::CLI.start(["-n", "2", "-s", "5", "-f", "7", "-o", path], out: out)

      assert File.size?(path)
      assert_includes out.string, "Fall 7"
      assert_includes out.string, "Fall 8"
      assert_includes out.string, "4 Seiten"
    end
  end

  def test_difficulty_can_be_named_in_english
    Dir.mktmpdir do |dir|
      out = StringIO.new

      Murdoku::CLI.start(["-n", "2", "-d", "hard", "-o", File.join(dir, "x.pdf")], out: out)

      assert_equal 2, out.string.scan(", schwer,").length
    end
  end

  def test_eline_is_the_detective_in_hard_cases
    Dir.mktmpdir do |dir|
      path = File.join(dir, "eline.pdf")

      Murdoku::CLI.start(["-d", "schwer", "-o", path], out: StringIO.new)

      front = PDF::Reader.new(path).pages.first.text
      assert_includes front.gsub(/\s+/, " "), "Detektivin Eline"
    end
  end

  def test_unknown_difficulty_exits_with_a_message
    err = StringIO.new

    assert_raises(SystemExit) { Murdoku::CLI.start(["-d", "brutal"], out: StringIO.new, err: err) }
    assert_includes err.string, "brutal"
  end
end
