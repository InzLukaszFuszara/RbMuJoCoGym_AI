# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Dwunożny gepard biegnie w prawo. Odpowiednik HalfCheetah-v5.
    class HalfCheetahEnv < LocomotionEnv
      # Kamera domyślna tego środowiska.
      CAMERA = { distance: 4.0 }.freeze

      def initialize(model_path: RbMuJoCoGymAI.asset('mujoco', 'half_cheetah.xml'), forward_reward_weight: 1.0,
                     ctrl_cost_weight: 0.1, reset_noise_scale: 0.1, exclude_position: true)
        @weights = { forward: forward_reward_weight, ctrl: ctrl_cost_weight }
        @exclude_position = exclude_position
        super(model_path, frame_skip: 5, reset_noise_scale: reset_noise_scale, velocity_noise: :normal)
      end

      private

      def hidden_positions = @exclude_position ? 1 : 0

      def rewards(action, speed)
        { reward_forward: @weights[:forward] * speed, reward_ctrl: -@weights[:ctrl] * Vec.dot(action, action) }
      end
    end
  end
end
