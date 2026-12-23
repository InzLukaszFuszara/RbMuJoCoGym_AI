# frozen_string_literal: true

module RbMuJoCoGymAI
  # Środowisko z celem. Obserwacja ma klucze :observation, :achieved_goal i :desired_goal.
  #
  # Nagrodę można policzyć ponownie dla innego celu, także dla całego wsadu tensorów [n, rozmiar celu].
  # Korzysta z tego Hindsight Experience Replay.
  class GoalEnv < Env
    # Klucze obserwacji środowiska z celem.
    GOAL_KEYS = %i[observation achieved_goal desired_goal].freeze

    def reset(seed: nil, options: nil)
      super
      missing = GOAL_KEYS.reject { |key| observation_space.is_a?(Spaces::Dict) && observation_space.key?(key) }
      raise Error, "GoalEnv needs #{missing.join(', ')} in its observation space" unless missing.empty?
    end

    # Float dla jednego celu, tensor [n] dla wsadu.
    def compute_reward(_achieved_goal, _desired_goal, _info = {})
      raise(NotImplementedError, "#{self.class}#compute_reward")
    end

    # Czy stan kończy zadanie. Domyślnie nigdy.
    def compute_terminated(_achieved_goal, _desired_goal, _info = {}) = false

    # Czy epizod ma być przerwany. Domyślnie nigdy.
    def compute_truncated(_achieved_goal, _desired_goal, _info = {}) = false

    private

    def goal_space(observation, goal)
      box = ->(size) { Spaces::Box.new(-Float::INFINITY, Float::INFINITY, shape: [size]) }
      Spaces::Dict.new(observation: box.call(observation), achieved_goal: box.call(goal), desired_goal: box.call(goal))
    end

    def goal_observation(observation, achieved_goal, desired_goal)
      { observation: Tensors.vector(observation), achieved_goal: Tensors.vector(achieved_goal),
        desired_goal: Tensors.vector(desired_goal) }
    end
  end
end
