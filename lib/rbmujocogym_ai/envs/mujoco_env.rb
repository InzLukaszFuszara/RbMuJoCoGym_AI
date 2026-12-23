# frozen_string_literal: true

module RbMuJoCoGymAI
  # Środowiska oparte na symulacji MuJoCo.
  module Envs
    # Rodzaj nagrody: 'sparse' (rzadka) albo 'dense' (gęsta).
    module RewardType
      # Dozwolone wartości `reward_type`.
      REWARD_TYPES = %w[sparse dense].freeze

      # Wybrany rodzaj nagrody jako napis.
      attr_reader :reward_type

      private

      def reward_type=(value)
        @reward_type = value.to_s.downcase
        return if REWARD_TYPES.include?(@reward_type)

        raise ArgumentError, "Unknown reward type #{value.inspect}, expected one of #{REWARD_TYPES.join(', ')}"
      end

      def sparse? = reward_type == 'sparse'
    end

    # Interfejs wspólny dla wszystkich środowisk gema: obraz i dostęp do symulacji. Klasa ma metody simulation,
    # dt i frame_skip.
    module SimulationAccess
      include Rendering::Renderable

      # Model MuJoCo (MuJoCo::MjModel).
      def model = simulation.model

      # Stan MuJoCo (MuJoCo::MjData).
      def data = simulation.data
    end

    # Środowisko, które ma własną symulację: czas kroku i zwalnianie pamięci.
    module Simulated
      include SimulationAccess

      # Liczba kroków symulacji w jednym kroku środowiska.
      attr_reader :frame_skip

      # Symulacja; po close zgłasza błąd zamiast czytać zwolnioną pamięć.
      def simulation
        raise Error, 'The environment is closed' if @simulation.closed?

        @simulation
      end

      # Czas jednego kroku środowiska w sekundach.
      def dt = simulation.timestep * @frame_skip

      # Zwalnia obraz i symulację.
      def close
        super
        @simulation.close
      end
    end

    # Odpowiednik gymnasium.envs.mujoco.MujocoEnv: krok ustawia sterowanie i wykonuje frame_skip kroków symulacji.
    #
    # Klasa pochodna definiuje advance, observation_values i prywatną reset_model. Może też zmienić prywatną reset_info
    # (info po reset) i stałą CAMERA. W advance pomagają prywatne action_values (akcja jako tablica) i simulate
    # (sterowanie i kroki symulacji). Te nazwy są częścią publicznego API, a przykład jest w TUTORIAL.md.
    class MujocoEnv < Env
      include Simulated

      # Położenia i prędkości, od których zaczyna się epizod.
      attr_accessor :init_qpos, :init_qvel

      def initialize(model_path, frame_skip:, observation_size: nil)
        super()
        @simulation = Simulation.new(model_path)
        @frame_skip = frame_skip
        @init_qpos = simulation.qpos.to_a
        @init_qvel = simulation.qvel.to_a
        self.observation_size = observation_size if observation_size
        low, high = model.actuator_ctrlrange.to_a.each_slice(2).to_a.transpose
        @action_space = Spaces::Box.new(low, high, dtype: :float32)
      end

      # Zaczyna epizod. Zwraca `[observation, info]`.
      def reset(seed: nil, options: nil)
        super
        simulation.reset_data
        reset_model
        [observation, reset_info]
      end

      # Wykonuje akcję. Zwraca `[observation, reward, terminated, truncated, info]`.
      def step(action)
        results = advance(action)
        [observation, *results]
      end

      # Krok bez obserwacji. Zwraca [nagroda, terminated, truncated, info].
      def advance(_action) = raise(NotImplementedError, "#{self.class}#advance")

      # Ustawia położenia i prędkości, po czym przelicza symulację.
      def set_state(positions, velocities) = simulation.set_state(positions, velocities)

      # Bieżąca obserwacja jako tensor.
      def observation = Tensors.vector(observation_values)

      # Bieżąca obserwacja jako tablica.
      def observation_values = simulation.qpos.to_a + simulation.qvel.to_a

      private

      # Ustawia stan początkowy epizodu.
      def reset_model = set_state(init_qpos, init_qvel)
      def reset_info = {}

      def observation_size=(size)
        @observation_space = Spaces::Box.new(-Float::INFINITY, Float::INFINITY, shape: [size])
      end

      def simulate(control)
        simulation.ctrl.replace(control)
        simulation.step(frame_skip)
        simulation.rne_post_constraint
      end
    end
  end
end
