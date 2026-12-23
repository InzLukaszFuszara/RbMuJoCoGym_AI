# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Wąż złożony z odcinków płynie w prawo. Odpowiednik Swimmer-v5.
    class SwimmerEnv < LocomotionEnv
      def initialize(model_path: RbMuJoCoGymAI.asset('mujoco', 'swimmer.xml'), forward_reward_weight: 1.0,
                     ctrl_cost_weight: 1e-4, reset_noise_scale: 0.1, exclude_position: true)
        @weights = { forward: forward_reward_weight, ctrl: ctrl_cost_weight }
        @exclude_position = exclude_position
        super(model_path, frame_skip: 4, reset_noise_scale: reset_noise_scale)
      end

      private

      def hidden_positions = @exclude_position ? 2 : 0
      def position = simulation.qpos.first(2)
      def reset_info = plane_info

      def rewards(action, speed)
        { reward_forward: @weights[:forward] * speed, reward_ctrl: -@weights[:ctrl] * Vec.dot(action, action) }
      end
    end
  end
end
