# frozen_string_literal: true

module RbMuJoCoGymAI
  # Nakładki na środowisko. Metody, których nakładka nie zmienia, trafiają do środowiska.
  module Wrappers
    # Klasa bazowa nakładek; env to opakowane środowisko.
    class Wrapper < SimpleDelegator
      def env = __getobj__
      def unwrapped = env.unwrapped
    end

    # Przerywa epizod (truncated) po max_episode_steps krokach i pilnuje kolejności reset i step.
    class TimeLimit < Wrapper
      attr_reader :max_episode_steps, :elapsed_steps

      def initialize(env, max_episode_steps:)
        raise ArgumentError, 'max_episode_steps must be positive' unless max_episode_steps.positive?

        super(env)
        @max_episode_steps = max_episode_steps
      end

      def reset(seed: nil, options: nil)
        @elapsed_steps = 0
        env.reset(seed: seed, options: options)
      end

      def step(action)
        raise ResetNeededError, 'Call reset before the first step' unless elapsed_steps
        raise ResetNeededError, 'The episode is over, call reset' if elapsed_steps >= max_episode_steps

        observation, reward, terminated, truncated, info = env.step(action)
        @elapsed_steps += 1
        [observation, reward, terminated, truncated || elapsed_steps >= max_episode_steps, info]
      end
    end
  end
end
