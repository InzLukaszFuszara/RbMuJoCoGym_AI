# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Czworonożna mrówka, odpowiednik Ant-v5 z Gymnasium. Używają jej labirynty AntMaze.
    class AntEnv < LocomotionEnv
      # Kamera domyślna tego środowiska.
      CAMERA = { distance: 4.0 }.freeze
      CONTACT_FORCE = 1.0
      private_constant :CONTACT_FORCE

      def initialize(model_path: RbMuJoCoGymAI.asset('ant', 'ant.xml'), forward_reward_weight: 1.0,
                     ctrl_cost_weight: 0.5, contact_cost_weight: 5e-4, healthy_reward: 1.0,
                     healthy_z_range: (0.2..1.0), terminate_when_unhealthy: true, reset_noise_scale: 0.1,
                     exclude_position: true, include_contact_forces: true)
        @weights = { forward: forward_reward_weight, ctrl: ctrl_cost_weight, contact: contact_cost_weight,
                     healthy: healthy_reward }
        @healthy_z_range = healthy_z_range
        @terminate_when_unhealthy = terminate_when_unhealthy
        @exclude_position = exclude_position
        @include_contact_forces = include_contact_forces
        super(model_path, frame_skip: 5, reset_noise_scale: reset_noise_scale, velocity_noise: :normal)
      end

      # Tułów jest na właściwej wysokości, a stan symulacji jest skończony.
      def healthy?
        state = simulation.qpos.to_a + simulation.qvel.to_a
        state.all?(&:finite?) && @healthy_z_range.cover?(state[2])
      end

      # Położenie, prędkości i siły kontaktu wszystkich części ciała oprócz świata.
      def layout = @include_contact_forces ? { **super, cfrc_ext: (6..) } : super

      # Siły kontaktu są obcięte do -1..1.
      def category_values(category)
        category == :cfrc_ext ? Vec.clip(super, -CONTACT_FORCE, CONTACT_FORCE) : super
      end

      private

      def hidden_positions = @exclude_position ? 2 : 0
      def position = simulation.row(simulation.xpos, 1).first(2)
      def terminated? = @terminate_when_unhealthy && !healthy?
      def reset_info = plane_info

      def rewards(action, speed)
        forces = category_values(:cfrc_ext)
        { reward_forward: @weights[:forward] * speed, reward_ctrl: -@weights[:ctrl] * Vec.dot(action, action),
          reward_contact: -@weights[:contact] * Vec.dot(forces, forces),
          reward_survive: healthy? ? @weights[:healthy] : 0.0 }
      end
    end
  end
end
