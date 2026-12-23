# frozen_string_literal: true

require 'test_helper'
require 'rbmujocogym_ai/torchrl'

class TorchRLTest < GymTest
  TorchRL = RbMuJoCoGymAI::TorchRL

  %w[FetchPush-v4 AntMaze_UMaze-v5 AdroitHandDoor-v2 FrankaKitchen-v1].each do |id|
    define_method(:"test_specs_#{id}") do
      env = TorchRL.wrap(Gym.make(id), seed: 0)
      RbTorchRLAI::Envs.check_env_specs(env)
      data = env.rollout(3)
      assert_equal [3], data.batch_size
      assert_equal :float32, data[:observation].dtype
    ensure
      env&.close
    end
  end

  def test_kitchen_goals_have_symbol_keys
    env = TorchRL.wrap(Gym.make('FrankaKitchen-v1'), seed: 0)
    assert_equal [2], env.reset[:achieved_goal, :light_switch].sizes
  ensure
    env&.close
  end

  def test_hindsight
    source = Gym.make('FetchReach-v4')
    episode = TorchRL.wrap(source, seed: 0).rollout(10)
    result = TorchRL::Hindsight.new(source, goals_per_step: 2, seed: 0).call(episode)
    assert_equal [30], result.batch_size
    assert_close episode[:next, :reward], result[:next, :reward].narrow(0, 0, 10)
    check_relabeled(source, result)
    # Ostatni krok epizodu może mieć za cel tylko własny wynik.
    assert_equal 0.0, result[:next, :reward][19].item
  ensure
    source&.close
  end

  def test_hindsight_terminates_reached_goals
    source = Gym.make('PointMaze_UMaze-v3', continuing_task: false)
    episode = TorchRL.wrap(source, seed: 0).rollout(5)
    result = TorchRL::Hindsight.new(source, goals_per_step: 1, seed: 0).call(episode)
    assert result[:next, :terminated][9].item
    assert result[:next, :done][9].item
  ensure
    source&.close
  end

  def test_hindsight_needs_goals
    with_env('AdroitHandPen-v2') { |env| assert_raises(ArgumentError) { TorchRL::Hindsight.new(env) } }
  end

  private

  def check_relabeled(source, result)
    rewards = source.compute_reward(result[:next, :achieved_goal], result[:next, :desired_goal])
    assert_close rewards, result[:next, :reward]
    assert_close result[:desired_goal], result[:next, :desired_goal]
  end
end
