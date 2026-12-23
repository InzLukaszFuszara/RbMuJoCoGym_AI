# frozen_string_literal: true

require 'test_helper'

class EngineTest < GymTest
  def test_double_view
    memory = FFI::MemoryPointer.new(:double, 6).write_array_of_double([0, 1, 2, 3, 4, 5].map(&:to_f))
    view = Gym::DoubleView.new(memory, 6)

    assert_equal [1.0, [2.0, 3.0]], [view[1], view[2, 2]]
    view[0] = 9
    assert_equal [9.0, 1.0], view.first(2)
    view.replace([5, 4, 3, 2, 1, 0])
    assert_equal [5.0, 4.0, 3.0, 2.0, 1.0, 0.0], view.to_a
    assert_raises(IndexError) { view[6] }
    assert_raises(IndexError) { view[5, 2] }
  end

  # Zatrzymanie kroków w stepper pozwala wykonać je gdzie indziej.
  def test_stepper_replaces_steps
    with_env('HalfCheetah-v5') do |env|
      env.reset(seed: 0)
      simulation = env.unwrapped.simulation
      calls = []
      simulation.stepper = ->(owner, count) { calls << [owner, count] }
      before = simulation.qpos.to_a
      env.step([1.0] * 6)
      assert_equal [[simulation, 5]], calls
      assert_equal before, simulation.qpos.to_a
      simulation.stepper = nil
      env.step([1.0] * 6)
      refute_equal before, simulation.qpos.to_a
    end
  end
end
