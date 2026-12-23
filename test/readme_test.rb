# frozen_string_literal: true

require 'test_helper'

# Uruchamia przykłady kodu z README.
class ReadmeTest < GymTest
  ROOT = File.expand_path('..', __dir__)

  def read(name) = File.read(File.join(ROOT, name), encoding: 'UTF-8')

  def test_examples_run
    examples = read('README.md').scan(/^```ruby\n(.*?)^```/m).flatten
    refute_empty examples
    scope = Module.new
    output, = capture_io do
      examples.each { |code| scope.module_eval(code, 'README.md') }
    end
    assert_equal "[10]\ntrue\n[5]\n0.0\n[2]\n2\n[:agent_0, :agent_1, :agent_2, :agent_3]\n4\n" \
                 "[8, 10]\n[[8], 8]\n[21, 39]\ntrue\n[240, 320, 3]\n" \
                 "[50, 1]\n[250]\n[5, 2, 3]\n[4, 10, 1]\n[5, 4]\n[3, 3, 64, 64]\n", output
  rescue Gym::Error => e
    # Bez OpenGL albo HDF5 przykłady nie mogą działać.
    raise unless e.is_a?(Gym::RenderingError) || e.message.include?('need the HDF5 library')

    skip e.message
  end

  def test_every_link_to_a_file_exists
    %w[README.md ROADMAP.md CHANGELOG.md VISUAL.md KNOWLEDGE.md].each do |name|
      read(name).scan(/\]\(([^)#:]+)\)/).flatten.each { |link| assert_path_exists File.join(ROOT, link) }
    end
  end

  def test_every_named_environment_is_registered
    names = read('README.md').scan(/`([A-Z]\w+-v\d)`/).flatten
    assert_empty names - Gym.env_ids
  end
end
