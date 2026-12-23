# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Wózek utrzymuje pręt w pionie. Odpowiednik InvertedPendulum-v5.
    class InvertedPendulumEnv < LocomotionEnv
      # Kamera domyślna tego środowiska.
      CAMERA = { distance: 2.04 }.freeze
      MAX_ANGLE = 0.2
      private_constant :MAX_ANGLE

      def initialize(model_path: RbMuJoCoGymAI.asset('mujoco', 'inverted_pendulum.xml'), reset_noise_scale: 0.01)
        super(model_path, frame_skip: 2, reset_noise_scale: reset_noise_scale)
      end

      private

      def position = []
      def reset_info = {}
      def terminated? = observation_values.any? { |value| !value.finite? } || simulation.qpos[1].abs > MAX_ANGLE
      def rewards(_action, _speed) = { reward_survive: terminated? ? 0.0 : 1.0 }
    end

    # Wózek utrzymuje w pionie dwa połączone pręty. Odpowiednik InvertedDoublePendulum-v5.
    class InvertedDoublePendulumEnv < LocomotionEnv
      # Kamera domyślna tego środowiska.
      CAMERA = { distance: 4.1225, lookat: [0.0, 0.0, 0.12250000000000005] }.freeze
      LIMIT = 10.0
      private_constant :LIMIT

      def initialize(model_path: RbMuJoCoGymAI.asset('mujoco', 'inverted_double_pendulum.xml'), healthy_reward: 10.0,
                     reset_noise_scale: 0.1)
        @healthy_reward = healthy_reward
        super(model_path, frame_skip: 5, reset_noise_scale: reset_noise_scale, velocity_noise: :normal)
      end

      # Położenie wózka, sin i cos kątów, prędkości oraz siła więzów wózka.
      def observation_values
        cart, *angles = simulation.qpos.to_a
        [cart, *angles.map { |angle| Math.sin(angle) }, *angles.map { |angle| Math.cos(angle) },
         *Vec.clip(simulation.qvel.to_a, -LIMIT, LIMIT), simulation.values(:qfrc_constraint)[0].clamp(-LIMIT, LIMIT)]
      end

      private

      def position = []
      def reset_info = {}
      def tip = simulation.row(simulation.site_xpos, 0)
      def terminated? = tip[2] <= 1

      def rewards(_action, _speed)
        x, _, height = tip
        first, second = simulation.qvel.first(3).drop(1)
        { reward_survive: terminated? ? 0.0 : @healthy_reward,
          distance_penalty: -((0.01 * (x**2)) + ((height - 2)**2)),
          velocity_penalty: -((1e-3 * (first**2)) + (5e-3 * (second**2))) }
      end
    end
  end
end
