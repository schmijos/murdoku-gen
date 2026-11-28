require_relative "test_helper"
require "pdf/reader"
require "stringio"

class RendererTest < Minitest::Test
  def setup
    @puzzles = [1, 2].map { |n| Murdoku::Generator.new(size: 6, number: n).generate }
    @pages = PDF::Reader.new(StringIO.new(Murdoku::Renderer.new(@puzzles).render)).pages
  end

  def test_two_a4_pages_per_puzzle
    assert_equal 4, @pages.length
    @pages.each do |page|
      width, height = page.attributes[:MediaBox].last(2)
      assert_in_delta 595.28, width, 0.1
      assert_in_delta 841.89, height, 0.1
    end
  end

  def test_the_front_shows_the_case_and_every_statement
    front = squish(@pages[0].text)

    assert_includes front, "Fall Nr. 1"
    assert_includes front.delete(" "), @puzzles[0].difficulty.to_s.delete("_").upcase
    @puzzles[0].suspects.each do |i|
      person = @puzzles[0].people[i]
      assert_includes front, "#{person.first_name}, #{person.role}"
    end
    assert_includes front, "Wer war es?"
    @puzzles[0].clues.each { |clue| assert_includes front, clue.text(@puzzles[0].people, @puzzles[0].layout) }
  end

  def test_the_front_keeps_quiet_about_the_victim
    assert_includes squish(@pages[0].text), "Wo die Leiche lag, verrät dir niemand."
  end

  def test_the_back_explains_every_step
    back = squish(@pages[1].text)
    puzzle = @puzzles[0]

    assert_includes back.delete(" "), "SOKOMMSTDUDRAUF"
    puzzle.rating.steps.each_with_index do |step, i|
      name = puzzle.people[step.person].first_name
      assert_includes back, "#{i + 1}. #{name} war in"
    end
  end

  def test_the_front_does_not_give_the_murderer_away
    murderer = @puzzles[0].people[@puzzles[0].murderer]

    refute_includes squish(@pages[0].text), "#{murderer.culprit_title}: #{murderer.first_name}"
  end

  def test_the_back_names_the_murderer
    murderer = @puzzles[1].people[@puzzles[1].murderer]
    back = squish(@pages[3].text)

    assert_includes back, "Lösung zu Fall Nr. 2"
    assert_includes back, "#{murderer.culprit_title}: #{murderer.first_name},"
  end

  def test_every_object_has_a_picture
    assert_equal Murdoku::OBJECTS.keys.sort, Murdoku::Renderer::ICON_RATIOS.keys.sort
  end

  def test_carpets_are_see_through_so_a_letter_can_be_written_on_them
    @pages.each do |page|
      resources = page.objects.deref(page.attributes[:Resources])
      opacities = page.objects.deref(resources[:ExtGState] || {}).values.map { |state| page.objects.deref(state)[:ca] }

      assert_includes opacities, Murdoku::Renderer::CARPET_OPACITY
    end
  end

  def test_rejects_an_empty_booklet
    assert_raises(ArgumentError) { Murdoku::Renderer.new([]) }
  end

  private

  def squish(text) = text.gsub(/\s+/, " ")
end
