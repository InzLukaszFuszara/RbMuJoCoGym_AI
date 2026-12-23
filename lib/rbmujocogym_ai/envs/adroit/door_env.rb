# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Dłoń naciska klamkę i otwiera drzwi.
    class AdroitDoorEnv < AdroitEnv
      # Kamera domyślna tego środowiska.
      CAMERA = { distance: 1.5, azimuth: 90.0 }.freeze
      HANDLE = 'S_handle'
      OPEN_ANGLE = 1.35
      POSITION_RANGE = [[-0.3, 0.25, 0.252], [-0.2, 0.35, 0.35]].freeze
      private_constant :HANDLE, :OPEN_ANGLE, :POSITION_RANGE

      def initialize(reward_type: 'dense')
        super('adroit_door.xml', observation_size: 39, reward_type: reward_type)
      end

      private

      def angle = simulation.joint_qpos('door_hinge').first
      def success? = angle >= OPEN_ANGLE

      def dense_reward
        velocities = simulation.qvel.to_a
        reward = (-0.1 * Vec.distance(palm, site(HANDLE))) - (0.1 * ((angle - 1.57)**2)) -
                 (1e-5 * Vec.dot(velocities, velocities))
        { 0.2 => 2.0, 1.0 => 8.0, OPEN_ANGLE => 10.0 }.each { |threshold, bonus| reward += bonus if angle > threshold }
        reward
      end

      def observation_values
        positions = simulation.qpos.to_a
        handle = site(HANDLE)
        [*positions[1...-2], positions.last, angle, *palm, *handle, *Vec.sub(palm, handle), angle > 1.0 ? 1.0 : -1.0]
      end

      def reset_model
        door.replace(np_random.uniform(*POSITION_RANGE))
        super
      end

      def door = model_row(:body_pos, :body, 'frame')
      def task_state = { door_body_pos: door.to_a }
      def task_state_sizes = { door_body_pos: 3 }
      def restore_task(state) = door.replace(state[:door_body_pos])
    end
  end
end
