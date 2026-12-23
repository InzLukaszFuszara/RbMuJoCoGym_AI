# frozen_string_literal: true

module RbMuJoCoGymAI
  module TorchRL
    # Hindsight Experience Replay: dodaje kopie kroków, w których celem jest stan osiągnięty później w tym samym
    # epizodzie. Dzięki temu nawet nieudany epizod uczy, jak dotrzeć w jakieś miejsce.
    #
    #   hindsight = RbMuJoCoGymAI::TorchRL::Hindsight.new(env, goals_per_step: 4, seed: 0)
    #   buffer.extend(hindsight.call(wrapped.rollout(50)))
    class Hindsight
      T = RbTorchAI
      private_constant :T

      # env: środowisko GoalEnv, które liczy nagrodę dla nowych celów.
      def initialize(env, goals_per_step: 4, seed: nil)
        raise ArgumentError, 'Hindsight needs a goal environment' unless env.unwrapped.is_a?(GoalEnv)
        raise ArgumentError, 'goals_per_step must be positive' unless goals_per_step.positive?

        @env = env
        @goals_per_step = goals_per_step
        @generator = Generator.new(seed)
      end

      # episode: TensorDict [czas] z jednym epizodem. Zwraca [czas * (1 + goals_per_step)] kroków:
      # najpierw oryginalne, potem kopie z nowymi celami.
      def call(episode)
        raise ArgumentError, "Expected one episode, got batch #{episode.batch_size}" unless episode.batch_size.size == 1

        copies = Array.new(@goals_per_step) { relabel(episode) }
        RbTorchRLAI::TensorDict.cat([episode, *copies], 0)
      end

      private

      def relabel(episode)
        achieved = episode[:next, :achieved_goal]
        steps = achieved.size(0)
        future = Array.new(steps) { |step| @generator.integers(step, steps) }
        goals = achieved.index_select(0, T.tensor(future, dtype: :int64))
        copy = episode.clone
        copy.set(:desired_goal, goals)
        copy.set(%i[next desired_goal], goals.clone)
        update_outcome(copy, achieved, goals)
      end

      def update_outcome(copy, achieved, goals)
        reward = @env.compute_reward(achieved, goals)
        terminated = @env.compute_terminated(achieved, goals)
        terminated = T.full([goals.size(0)], terminated, dtype: :bool) unless terminated.is_a?(T::Tensor)
        copy.set(%i[next reward], reward.to(copy[:next, :reward].dtype).unsqueeze(-1))
        copy.set(%i[next terminated], terminated.unsqueeze(-1))
        copy.set(%i[next done], terminated.unsqueeze(-1) | copy[:next, :truncated])
      end
    end
  end
end
