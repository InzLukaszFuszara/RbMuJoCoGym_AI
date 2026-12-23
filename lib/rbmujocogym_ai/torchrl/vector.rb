# frozen_string_literal: true

module RbMuJoCoGymAI
  module TorchRL
    # VectorEnv jako EnvBase z gema rbtorchrl_ai z batch_size [n]. Tworzy je TorchRL.wrap_vector.
    #
    # Zakończone epizody resetuje rbtorchrl_ai (rollout z break_when_any_done: false albo kolektor), dlatego VectorEnv
    # musi mieć autoreset: :disabled.
    class Vector < RbTorchRLAI::Envs::EnvBase
      include Pictures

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
        @seeds = seeds(seed)
        create_specs
      end

      # Ziarno następnego resetu. Środowisko numer i dostaje value + i, gdy samo zaczyna nowy epizod.
      def seed=(value)
        super
        @seeds = seeds(value)
      end

      # Stan symulacji jest w obiekcie source, a nie w słowniku kroku, więc nie da się go zapisać.
      def resumable? = false

      # Po wczytaniu zaczyna się nowy epizod z nowym ziarnem, tak jak w GymLikeEnv.
      def load_state_dict(state)
        super
        @seeds = seeds(RbTorchAI.randint(2**31, [1], generator: generator).item)
        @started = false
        self
      end

      # Reset w postaci oczekiwanej przez EnvBase z rbtorchrl_ai.
      def reset_env(dict)
        # Pierwszy reset obejmuje wszystkie środowiska.
        mask = RbTorchRLAI::Envs.reset_flags(@started ? dict : nil, batch_size)
        observations, = source.reset(seed: @seeds, mask: mask)
        @started = true
        @seeds = @seeds.zip(mask).map { |seed, reset| seed unless reset }
        read(observations)
      end

      # Krok w postaci oczekiwanej przez EnvBase z rbtorchrl_ai.
      def step_env(dict)
        observations, reward, terminated, truncated = source.step(dict.get(:action))
        read(observations).update(reward: place(reward.to(@dtype)), terminated: place(terminated),
                                  truncated: place(truncated))
      end

      # Zamyka wszystkie środowiska.
      def close = source.close

      private

      def picture_sources = source.envs

      def seeds(first) = Array.new(batch_size.first) { |index| first && (first + index) }

      # Wynik kroku z wymiarem 1 na końcu, na urządzeniu środowiska.
      def place(values) = values.unsqueeze(-1).to(device: device)

      # Nie make_specs: po tej nazwie EnvBase poznaje środowiska, które mogą zmienić batch_size.
      def create_specs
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
        return value.to(@dtype).to(device: device) unless value.is_a?(Hash)

        RbTorchRLAI::TensorDict.new(value.transform_values { |item| convert(item) }, batch_size)
      end
    end
  end
end
