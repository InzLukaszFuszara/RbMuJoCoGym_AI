# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Wspólna część Hopper i Walker2d: robot porusza się w płaszczyźnie i kończy epizod, gdy się przewróci.
    class PlanarWalkerEnv < LocomotionEnv
      VELOCITY = 10.0
      private_constant :VELOCITY

      def initialize(model_path:, healthy_z_range:, healthy_angle_range:, forward_reward_weight: 1.0,
                     ctrl_cost_weight: 1e-3, healthy_reward: 1.0, terminate_when_unhealthy: true,
                     reset_noise_scale: 5e-3, exclude_position: true)
        @weights = { forward: forward_reward_weight, ctrl: ctrl_cost_weight, healthy: healthy_reward }
        @terminate_when_unhealthy = terminate_when_unhealthy
        @healthy_ranges = [healthy_z_range, healthy_angle_range]
        @exclude_position = exclude_position
        super(model_path, frame_skip: 4, reset_noise_scale: reset_noise_scale)
      end

      # Wysokość i pochylenie tułowia mieszczą się w podanych przedziałach, bez ich końców.
      def healthy? = @healthy_ranges.zip(simulation.qpos.first(3).drop(1)).all? { |range, value| inside?(range, value) }

      # Prędkości są obcięte do -10..10.
      def category_values(category) = category == :qvel ? Vec.clip(super, -VELOCITY, VELOCITY) : super

      private

      def inside?(range, value) = value > range.begin && value < range.end
      def hidden_positions = @exclude_position ? 1 : 0
      def terminated? = @terminate_when_unhealthy && !healthy?
      def reset_info = super.merge(height_info(1))

      def rewards(action, speed)
        { reward_forward: @weights[:forward] * speed, reward_ctrl: -@weights[:ctrl] * Vec.dot(action, action),
          reward_survive: healthy? ? @weights[:healthy] : 0.0 }
      end
    end

    # Jednonożny skoczek. Odpowiednik Hopper-v5.
    class HopperEnv < PlanarWalkerEnv
      # Kamera domyślna tego środowiska.
      CAMERA = { distance: 3.0, lookat: [0.0, 0.0, 1.15], elevation: -20.0 }.freeze

      def initialize(model_path: RbMuJoCoGymAI.asset('mujoco', 'hopper.xml'), healthy_z_range: (0.7..Float::INFINITY),
                     healthy_angle_range: (-0.2..0.2), healthy_state_range: (-100.0..100.0), **options)
        @healthy_state_range = healthy_state_range
        super(model_path: model_path, healthy_z_range: healthy_z_range, healthy_angle_range: healthy_angle_range,
              **options)
      end

      def healthy?
        state = simulation.qpos.to_a.drop(2) + simulation.qvel.to_a
        super && state.all? { |value| inside?(@healthy_state_range, value) }
      end
    end

    # Dwunożny robot idzie w prawo. Odpowiednik Walker2d-v5.
    class Walker2dEnv < PlanarWalkerEnv
      # Kamera domyślna tego środowiska.
      CAMERA = { distance: 4.0, lookat: [0.0, 0.0, 1.15], elevation: -20.0 }.freeze

      def initialize(model_path: RbMuJoCoGymAI.asset('mujoco', 'walker2d_v5.xml'), healthy_z_range: (0.8..2.0),
                     healthy_angle_range: (-1.0..1.0), **options)
        super
      end
    end
  end
end
