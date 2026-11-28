require "minitest/test_task"

Minitest::TestTask.create(:test) do |t|
  t.test_globs = ["test/**/*_test.rb"]
  t.warning = false # prawn 2.5 warns about its own circular require
end

task default: :test
