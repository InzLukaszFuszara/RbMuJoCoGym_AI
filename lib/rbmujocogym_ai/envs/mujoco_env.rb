# frozen_string_literal: true

module RbMuJoCoGymAI
  # Środowiska oparte na symulacji MuJoCo.
  module Envs
    # Wspólna część środowisk z symulacją: dostęp do niej, czas kroku, obraz i zamykanie.
    module Simulated
      include Rendering::Renderable

      # Symulacja; po close zgłasza błąd zamiast czytać zwolnioną pamięć.
      def simulation
        raise Error, 'The environment is closed' if @simulation.closed?

        @simulation
      end

      def model = simulation.model
      def data = simulation.data

      # Czas jednego kroku środowiska w sekundach.
      def dt = simulation.timestep * @frame_skip

      def close
        super
        @simulation.close
      end
    end

    # Odpowiednik gymnasium.envs.mujoco.MujocoEnv: krok ustawia sterowanie i wykonuje frame_skip kroków symulacji.
    class MujocoEnv < Env
      include Simulated

      attr_reader :frame_skip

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

      def reset(seed: nil, options: nil)
        super
        simulation.reset_data
        reset_model
        [observation, reset_info]
      end

      def step(action)
        results = advance(action)
        [observation, *results]
      end

      # Krok bez obserwacji. Zwraca [nagroda, terminated, truncated, info].
      def advance(_action) = raise(NotImplementedError, "#{self.class}#advance")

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
