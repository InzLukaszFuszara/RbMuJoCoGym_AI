# frozen_string_literal: true

module RbMuJoCoGymAI
  module TorchRL
    # VectorEnv jako EnvBase z gema rbtorchrl_ai z batch_size [n]. Tworzy je TorchRL.wrap_vector.
    #
    # Zakończone epizody resetuje rbtorchrl_ai (rollout z break_when_any_done: false albo kolektor), dlatego VectorEnv
    # musi mieć autoreset: :disabled.
    class Vector < RbTorchRLAI::Envs::EnvBase
      Data = RbTorchRLAI::Data
      private_constant :Data

      attr_reader :source

      def initialize(source, seed: nil, dtype: :float32)
        unless source.autoreset == :disabled
          raise ArgumentError, 'TorchRL resets episodes itself, create the VectorEnv with autoreset: :disabled'
        end

        super(batch_size: [source.num_envs], seed: seed)
        @source = source
        @dtype = dtype
        @pending_seed = seed
        make_specs
      end

      # Ziarno następnego resetu.
      def seed=(value)
        super
        @pending_seed = value
      end

      # Reset w postaci oczekiwanej przez EnvBase z rbtorchrl_ai.
      def reset_env(dict)
        # Pierwszy reset obejmuje wszystkie środowiska, tak samo reset z nowym ziarnem.
        mask = dict&.get(RbTorchRLAI::Envs::RESET_KEY, nil) unless @pending_seed
        observations, = source.reset(seed: @pending_seed, mask: mask)
        @pending_seed = nil
        read(observations)
      end

      # Krok w postaci oczekiwanej przez EnvBase z rbtorchrl_ai.
      def step_env(dict)
        observations, reward, terminated, truncated = source.step(dict.get(:action))
        read(observations).update(reward: reward.to(@dtype).unsqueeze(-1), terminated: terminated.unsqueeze(-1),
                                  truncated: truncated.unsqueeze(-1))
      end

      # Zamyka wszystkie środowiska.
      def close = source.close

      private

      def make_specs
        observations = TorchRL.spec(source.single_observation_space, @dtype)
        observations = Data::Composite.new({ observation: observations }) unless observations.is_a?(Data::Composite)
        self.observation_spec = observations.expand(batch_size)
        self.action_spec = TorchRL.spec(source.single_action_space, @dtype).expand(batch_size)
        self.reward_spec = Data::Unbounded.new(shape: [*batch_size, 1], dtype: @dtype)
      end

      def read(observations)
        observations = { observation: observations } unless observations.is_a?(Hash)
        convert(TorchRL.symbolize(observations))
      end

      def convert(value)
        return value.to(@dtype) unless value.is_a?(Hash)

        RbTorchRLAI::TensorDict.new(value.transform_values { |item| convert(item) }, batch_size)
      end
    end
  end
end
