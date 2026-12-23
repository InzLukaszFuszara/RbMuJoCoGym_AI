# frozen_string_literal: true

require 'test_helper'

class RandomTest < GymTest
  def test_matches_numpy
    Reference::DATA['random'].each do |expected|
      generator = Gym::Generator.new(expected['seed'])
      assert_equal expected['uniform'], generator.uniform(-1.0, 1.0, size: 3)
      assert_equal(expected['integers'], [2, 24, 7, 1000, 3].map { |size| generator.integers(size) })
      # Długi ciąg przechodzi też przez rzadkie gałęzie metody ziggurat.
      assert_close expected['normal'], generator.normal(size: 5000).last(20), tolerance: 1e-13
      assert_equal expected['last'], generator.uniform
    end
  end

  def test_ranges
    generator = Gym::Generator.new(1)
    assert_equal 5, generator.integers(5, 6)
    assert_includes 3..4, generator.integers(3, 5)
    values = generator.uniform([0.0, 10.0], [1.0, 11.0])
    assert values[0].between?(0, 1) && values[1].between?(10, 11)
    assert_raises(ArgumentError) { generator.integers(3, 3) }
    assert_raises(ArgumentError) { Gym::Generator.new(-1) }
  end

  def test_unseeded_generators_differ
    refute_equal Gym::Generator.new.uniform, Gym::Generator.new.uniform
  end
end
