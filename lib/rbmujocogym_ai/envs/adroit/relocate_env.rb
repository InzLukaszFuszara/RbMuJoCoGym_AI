# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Dłoń podnosi piłkę i przenosi ją do celu.
    class AdroitRelocateEnv < AdroitEnv
      # Kamera domyślna tego środowiska.
      CAMERA = { distance: 1.5, azimuth: 90.0 }.freeze
      BALL = 'Object'
      TARGET = 'target'
      BALL_JOINTS = %w[OBJTx OBJTy OBJTz].freeze
      BALL_RANGE = [[-0.15, -0.15], [0.15, 0.3]].freeze
      TARGET_RANGE = [[-0.2, -0.2, 0.15], [0.2, 0.2, 0.35]].freeze
      private_constant :BALL, :TARGET, :BALL_JOINTS, :BALL_RANGE, :TARGET_RANGE

      def initialize(reward_type: 'dense')
        super('adroit_relocate.xml', observation_size: 39, reward_type: reward_type)
      end

      private

      def ball = simulation.body_xpos(BALL)
      def goal_distance = Vec.distance(ball, site(TARGET))
      def success? = goal_distance < 0.1

      def dense_reward
        reward = -0.1 * Vec.distance(palm, ball)
        reward += 1.0 - (0.5 * Vec.distance(palm, site(TARGET))) - (0.5 * goal_distance) if ball[2] > 0.04
        reward += 10.0 if goal_distance < 0.1
        reward += 20.0 if goal_distance < 0.05
        reward
      end

      def observation_values
        target = site(TARGET)
        [*simulation.qpos.to_a[0...-6], *Vec.sub(palm, ball), *Vec.sub(palm, target), *Vec.sub(ball, target)]
      end

      def reset_model
        ball_origin.replace(np_random.uniform(*BALL_RANGE))
        target_origin.replace(np_random.uniform(*TARGET_RANGE))
        super
      end

      def ball_origin = model_row(:body_pos, :body, BALL)
      def target_origin = model_row(:site_pos, :site, TARGET)

      def task_state
        { hand_qpos: simulation.qpos.first(30), obj_pos: ball_position, target_pos: site(TARGET), palm_pos: palm }
      end

      def task_state_sizes = { obj_pos: 3, target_pos: 3 }

      # Położenie piłki to suma położenia początkowego ciała i przesunięcia zapisanego w stawach.
      def ball_position = Vec.add(ball_origin.to_a, ball_offset(simulation.qpos))
      def ball_offset(qpos) = BALL_JOINTS.map { |name| qpos[model.jnt_qposadr[simulation.id(:joint, name)]] }

      def restore_task(state)
        ball_origin.replace(Vec.sub(state[:obj_pos], ball_offset(state[:qpos])))
        target_origin.replace(state[:target_pos])
      end
    end
  end
end
