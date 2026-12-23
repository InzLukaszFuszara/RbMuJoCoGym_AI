# frozen_string_literal: true

module RbMuJoCoGymAI
  module Datasets
    # Powtarza zapisany epizod: wywołuje reset z zapisanym ziarnem i opcjami, a potem wykonuje zapisane akcje.
    #
    # Blok dostaje numer kroku i wynik step, więc może np. rysować klatki. Wynik to Comparison z największymi
    # różnicami obserwacji i nagród względem zapisu.
    class Replay
      # steps: wykonane kroki, observation_error i reward_error: największe różnice wartości,
      # initial_error: różnica obserwacji po samym reset.
      Comparison = Struct.new(:steps, :initial_error, :observation_error, :reward_error, keyword_init: true) do
        def match?(tolerance: 1e-6) = [observation_error, reward_error].all? { |error| error <= tolerance }
      end

      # seed i options zastępują zapisane w epizodzie, np. gdy zbiór nie zapisał stanu początkowego.
      # Bez ziarna i opcji początek epizodu jest losowy.
      def initialize(episode, env, seed: episode.seed, options: episode.options)
        @episode = episode
        @env = env
        @seed = seed
        @options = options
      end

      # Odtwarza cały epizod i zwraca Comparison. Blok dostaje numer i wynik każdego kroku.
      def run
        observation, = @env.reset(seed: @seed, options: @options)
        result = Comparison.new(steps: 0, initial_error: observation_error(observation, 0), reward_error: 0.0)
        result.observation_error = result.initial_error
        rewards = Tensors.floats(@episode.rewards)
        @episode.total_steps.times do |index|
          step = @env.step(@episode.actions[index])
          compare(result, step, index, rewards[index])
          yield index, step if block_given?
          break if step[2] || step[3]
        end
        result
      end

      private

      def compare(result, step, index, reward)
        result.steps = index + 1
        result.observation_error = [result.observation_error, observation_error(step[0], index + 1)].max
        result.reward_error = [result.reward_error, (step[1] - reward).abs].max
      end

      def observation_error(observation, index) = difference(observation, @episode.observations, index)

      def difference(actual, recorded, index)
        if actual.is_a?(Hash)
          return actual.map { |key, value| difference(value, recorded.fetch(key), index) }.max || 0.0
        end

        Tensors.floats(actual).zip(Tensors.floats(recorded[index])).map { |first, second| (first - second).abs }.max
      end
    end
  end
end
