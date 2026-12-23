# frozen_string_literal: true

require 'test_helper'

class SpacesTest < GymTest
  Box = RbMuJoCoGymAI::Spaces::Box
  Dict = RbMuJoCoGymAI::Spaces::Dict

  def test_box
    box = Box.new([-1.0, 0.0], [1.0, 5.0], dtype: :float32)
    box.seed(0)
    20.times { assert box.contains?(box.sample) }
    assert_equal [2], box.shape
    assert_equal :float32, box.sample.dtype
    refute box.contains?([0.0, 6.0])
    refute box.contains?([0.0])
    assert_close [1.0, 0.0], box.clip([3.0, -3.0])
    assert_predicate box, :bounded?
    assert_raises(ArgumentError) { Box.new([0.0], [1.0, 2.0]) }
  end

  def test_unbounded_samples
    box = Box.new([-Float::INFINITY, 2.0, -Float::INFINITY], [Float::INFINITY, Float::INFINITY, -1.0])
    refute_predicate box, :bounded?
    20.times { assert box.contains?(box.sample) }
  end

  def test_seed_repeats_samples
    box = Box.new(-1.0, 1.0, shape: [3])
    first, second = Array.new(2) do
      box.seed(4)
      floats(box.sample)
    end
    assert_equal first, second
  end

  def test_dict
    dict = Dict.new(a: Box.new(0.0, 1.0, shape: [2]), 'b' => Dict.new(c: Box.new(0.0, 1.0, shape: [1])))
    dict.seed(0)
    assert dict.contains?(dict.sample)
    refute dict.contains?({ a: [0.5, 0.5] })
    refute dict.contains?([0.5])
    assert_equal dict, Dict.new(dict.spaces)
  end
end
