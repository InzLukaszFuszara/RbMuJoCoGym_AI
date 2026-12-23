# frozen_string_literal: true

require 'test_helper'

# Porównanie z oryginalnym Gymnasium-Robotics: to samo ziarno i te same akcje.
class ReferenceTest < GymTest
  # Biblioteka MuJoCo dla Windows liczy kontakty z innymi zaokrągleniami niż dla Linuksa, gdzie powstały wzorce.
  TOLERANCE = Gem.win_platform? ? 1e-6 : 1e-8

  Reference::DATA['environments'].each do |id, expected|
    define_method(:"test_#{id}") do
      env = Gym.make(id).unwrapped
      # Kontakty jajka z dłonią wzmacniają różnice zaokrągleń.
      @tolerance = id.include?('Egg') ? 1e-3 : TOLERANCE
      observation, = env.reset(seed: Reference::DATA['seed'])
      assert_observation expected['reset'], observation, 'reset'
      check_steps(env, expected)
      observation, = env.reset
      assert_observation expected['second_reset'], observation, 'drugi reset'
    ensure
      env&.close
    end
  end

  def test_batched_rewards
    Reference::DATA['rewards'].each do |id, expected|
      with_env(id) do |env|
        achieved, desired = expected.values_at('achieved', 'desired').map do |values|
          Gym::Tensors.tensor(values).reshape([-1, expected['size']])
        end
        rewards = env.compute_reward(achieved, desired)
        assert_equal [achieved.size(0)], rewards.sizes
        assert_close expected['reward'], rewards, id
        single = Array.new(achieved.size(0)) { |row| env.compute_reward(achieved[row], desired[row]) }
        assert_close expected['reward'], single, "#{id} pojedynczo"
      end
    end
  end

  def test_versions
    assert_equal Gym::GYMNASIUM_ROBOTICS_VERSION, Reference::DATA['versions']['gymnasium_robotics']
    assert_equal MuJoCo.mj_version_string, Reference::DATA['versions']['mujoco']
  end

  private

  def check_steps(env, expected)
    expected['rewards'].each_with_index do |expected_reward, index|
      step = index + 1
      observation, reward, terminated, truncated, info = env.step(Reference.action(step, expected['actions']))
      assert_in_delta expected_reward, reward, @tolerance, "nagroda w kroku #{step}"
      assert_equal expected['success'][index], info.fetch(:is_success) { info.fetch(:success, false) }
      assert_equal expected['terminated'][index], terminated
      refute truncated
      recorded = expected['steps'][step.to_s]
      assert_observation recorded, observation, "krok #{step}" if recorded
    end
  end

  def assert_observation(expected, actual, message)
    return assert_close(expected, actual, message, tolerance: @tolerance) unless expected.is_a?(Hash)

    actual = actual.transform_keys(&:to_s)
    assert_equal expected.keys.sort, actual.keys.sort
    expected.each { |key, value| assert_observation(value, actual[key], "#{message} #{key}") }
  end
end
