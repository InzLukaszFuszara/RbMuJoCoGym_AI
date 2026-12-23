# frozen_string_literal: true

require 'test_helper'

class CoreTest < GymTest
  # Każde środowisko z rejestru tworzy się, a jego obserwacje i akcje należą do przestrzeni.
  RbMuJoCoGymAI.env_ids.each do |id|
    define_method(:"test_contract_#{id}") do
      with_env(id) do |env|
        env.action_space.seed(0)
        observation, info = env.reset(seed: 0)
        assert env.observation_space.contains?(observation)
        assert_instance_of Hash, info
        3.times do
          observation, reward, terminated, truncated, = env.step(env.action_space.sample)
          assert env.observation_space.contains?(observation)
          assert_instance_of Float, reward
          assert_includes [true, false], terminated
          assert_includes [true, false], truncated
        end
      end
    end
  end

  def test_same_seed_gives_the_same_episode
    first, second = Array.new(2) do
      with_env('HandManipulateBlock-v1') do |env|
        env.reset(seed: 5)
        env.step(Array.new(20, 0.1)).first.values.flat_map { |value| floats(value) }
      end
    end
    assert_equal first, second
  end

  def test_time_limit
    with_env('FetchReach-v4', max_episode_steps: 2) do |env|
      assert_raises(Gym::ResetNeededError) { env.step([0.0] * 4) }
      env.reset(seed: 0)
      assert_equal [false, true], Array.new(2) { env.step([0.0] * 4)[3] }
      assert_raises(Gym::ResetNeededError) { env.step([0.0] * 4) }
      env.reset
      refute env.step([0.0] * 4)[3]
    end
  end

  def test_make_options
    with_env('FetchReach-v4', max_episode_steps: false, reward_type: 'dense') do |env|
      assert_same env, env.unwrapped
      assert_equal 'dense', env.reward_type
      assert_equal 'FetchReach-v4', env.spec.id
      assert_in_delta 0.04, env.dt
    end
    assert_raises(ArgumentError) { Gym.make('FetchReach-v4', reward_type: 'other') }
  end

  def test_unknown_environment_names_available_versions
    error = assert_raises(Gym::UnknownEnvironmentError) { Gym.make('FetchReach-v1') }
    assert_includes error.message, 'FetchReach-v4'
    assert_raises(Gym::UnknownEnvironmentError) { Gym.make('Nothing-v0') }
  end

  def test_register
    Gym.register('TestPoint-v0', Envs::PointEnv, max_episode_steps: 3)
    with_env('TestPoint-v0') { |env| assert_equal 3, env.max_episode_steps }
  ensure
    Gym::Registry.instance_variable_get(:@specs).delete('TestPoint-v0')
  end

  def test_wrong_action
    with_env('FetchReach-v4') do |env|
      env.reset(seed: 0)
      assert_raises(ArgumentError) { env.step([0.0] * 3) }
    end
  end

  def test_closed_environment
    env = Gym.make('PointMaze_UMaze-v3')
    env.reset(seed: 0)
    2.times { env.close }
    assert_raises(Gym::Error) { env.step([0.0, 0.0]) }
    assert_raises(Gym::Error) { env.reset }
  end

  def test_missing_model
    assert_raises(Gym::ModelError) { Gym::Simulation.new('missing.xml') }
  end

  def test_unknown_element
    with_env('FetchReach-v4') { |env| assert_raises(ArgumentError) { env.simulation.id(:site, 'missing') } }
  end
end
