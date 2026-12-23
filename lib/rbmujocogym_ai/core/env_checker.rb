# frozen_string_literal: true

module RbMuJoCoGymAI
  # Sprawdza, czy środowisko spełnia interfejs Env. Używa go RbMuJoCoGymAI.check_env.
  #
  # @private
  class EnvChecker
    SEED = 0

    def initialize(env, steps:)
      @env = env
      @steps = steps
    end

    def run
      check_spaces
      first = play
      second = play
      demand(same?(first, second), 'The same seed and actions give different results, use np_random for random numbers')
      check_goal(first.first) if goal?
      true
    end

    private

    attr_reader :env

    def demand(condition, message)
      raise InvalidEnvironmentError, message unless condition
    end

    def goal? = env.unwrapped.is_a?(GoalEnv)

    def check_spaces
      %i[observation_space action_space].each do |name|
        space = env.public_send(name)
        demand(space.is_a?(Spaces::Space), "#{name} must be a space, got #{space.inspect}")
      end
      demand(env.action_space.is_a?(Spaces::Box), 'action_space must be a Box')
    end

    # Obserwacje i nagrody jednego przebiegu z losowymi akcjami.
    def play
      env.action_space.seed(SEED)
      result = env.reset(seed: SEED)
      demand(result.is_a?(Array) && result.size == 2, 'reset must return [observation, info]')
      check_observation(result.first, 'reset')
      check_info(result.last, 'reset')
      history = [result.first]
      @steps.times do
        result = env.step(env.action_space.sample)
        check_step(result)
        history.push(result[0], result[1])
        break if result[2] || result[3]
      end
      history
    end

    def check_step(result)
      demand(result.is_a?(Array) && result.size == 5,
             'step must return [observation, reward, terminated, truncated, info]')
      observation, reward, terminated, truncated, info = result
      check_observation(observation, 'step')
      demand(reward.is_a?(Numeric) && reward.to_f.finite?, "The reward must be a finite number, got #{reward.inspect}")
      { terminated: terminated, truncated: truncated }.each do |name, value|
        demand([true, false].include?(value), "#{name} must be true or false, got #{value.inspect}")
      end
      check_info(info, 'step')
    end

    def check_observation(observation, method)
      demand(tensors?(observation), "The observation from #{method} must be a tensor or a Hash of tensors")
      demand(env.observation_space.contains?(observation),
             "The observation from #{method} is outside of observation_space #{env.observation_space.inspect}")
    end

    def tensors?(value)
      value.is_a?(Hash) ? value.each_value.all? { |item| tensors?(item) } : value.is_a?(RbTorchAI::Tensor)
    end

    def check_info(info, method) = demand(info.is_a?(Hash), "info from #{method} must be a Hash, got #{info.inspect}")

    # Nagrodę musi dać się policzyć dla wsadu celów, bo korzysta z tego HER. Kuchnia ma cele w Hash, bez wsadów.
    def check_goal(observation)
      goals = observation.values_at(:achieved_goal, :desired_goal)
      return if goals.any?(Hash)

      rewards = env.compute_reward(*goals.map { |goal| RbTorchAI.stack([goal, goal], 0) })
      demand(rewards.is_a?(RbTorchAI::Tensor) && rewards.sizes == [2],
             'compute_reward must return a tensor [n] for a batch of n goals')
    end

    def same?(first, second)
      first.size == second.size && first.zip(second).all? { |left, right| identical?(left, right) }
    end

    def identical?(left, right)
      case left
      when Hash then left.all? { |key, value| identical?(value, right[key]) }
      when RbTorchAI::Tensor then left.to_bytes == right.to_bytes
      else left == right
      end
    end
  end

  module_function

  # Sprawdza własne środowisko: przestrzenie, wyniki reset i step, powtarzalność przebiegu dla tego samego ziarna,
  # a w GoalEnv także nagrody dla wsadu celów. Zwraca true albo zgłasza InvalidEnvironmentError z opisem problemu.
  # Wykonuje dwa epizody po najwyżej steps kroków, a środowiska nie zamyka.
  def check_env(env, steps: 20) = EnvChecker.new(env, steps: steps).run
end
