# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Dwa gepardy połączone sprężystym ścięgnem. Nagrodą jest średnia ich nagród.
    class CoupledHalfCheetahEnv < LocomotionEnv
      # Kamera domyślna tego środowiska.
      CAMERA = { distance: 4.0 }.freeze

      # Elementy jakobianu ścięgna dla przesunięć obu tułowi.
      TENDON_JACOBIAN = [0, 1, 9, 10].freeze
      CTRL_COST = 0.1
      private_constant :CTRL_COST

      def initialize(model_path: RbMuJoCoGymAI.asset('mamujoco', 'coupled_half_cheetah.xml'), reset_noise_scale: 0.1)
        super(model_path, frame_skip: 5, reset_noise_scale: reset_noise_scale, velocity_noise: :normal)
      end

      # Bez położeń poziomych obu gepardów (0 i 9).
      def layout
        { qpos: [*1..8, *10..17], qvel: (0..), ten_J: TENDON_JACOBIAN, ten_length: (0..), ten_velocity: (0..) }
      end

      # Nagroda to średnia prędkość obu gepardów minus koszt sterowania.
      def step(action)
        action = action_values(action)
        before = position
        simulate(action)
        speeds = Vec.scale(Vec.sub(position, before), 1.0 / dt)
        costs = action.each_slice(action.size / 2).map { |part| CTRL_COST * Vec.dot(part, part) }
        forward = speeds.sum / 2.0
        info = { x_position1: position[0], x_position2: position[1], x_velocity1: speeds[0], x_velocity2: speeds[1],
                 reward_run: forward, reward_ctrl1: costs[0], reward_ctrl2: costs[1] }
        [observation, forward - (costs.sum / 2.0), false, false, info]
      end

      private

      def position = [simulation.qpos[0], simulation.qpos[9]]
      def reset_info = {}
    end
  end
end
