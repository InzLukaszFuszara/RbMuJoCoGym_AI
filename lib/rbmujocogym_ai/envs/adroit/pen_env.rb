# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Dłoń obraca długopis do zadanego ustawienia.
    class AdroitPenEnv < AdroitEnv
      # Kamera domyślna tego środowiska.
      CAMERA = { distance: 1.0, azimuth: -45.0 }.freeze
      PEN = 'Object'
      CENTER = 'eps_ball'
      private_constant :PEN, :CENTER

      def initialize(reward_type: 'dense')
        @pen_length = @target_length = 1.0
        super('adroit_pen.xml', observation_size: 45, reward_type: reward_type)
      end

      private

      def pen = simulation.body_xpos(PEN)
      def direction(object) = Vec.sub(site("#{object}_top"), site("#{object}_bottom"))
      def pen_direction = Vec.scale(direction('object'), 1.0 / @pen_length)
      def target_direction = Vec.scale(direction('target'), 1.0 / @target_length)
      def goal_distance = Vec.distance(pen, site(CENTER))
      def similarity = Vec.dot(pen_direction, target_direction)
      def success? = goal_distance < 0.075 && similarity > 0.95

      def dense_reward
        reward = similarity - goal_distance
        reward += 10.0 if goal_distance < 0.075 && similarity > 0.9
        reward += 50.0 if success?
        reward -= 5.0 if pen[2] < 0.075
        reward
      end

      def observation_values
        [*simulation.qpos.to_a[0...-6], *pen, *simulation.qvel.to_a.last(6), *pen_direction, *target_direction,
         *Vec.sub(pen, site(CENTER)), *Vec.sub(pen_direction, target_direction)]
      end

      def reset_model
        euler = [*np_random.uniform(-1.0, 1.0, size: 2), 0.0]
        target.replace(Rotations.euler2quat(euler))
        super
        @pen_length = Vec.norm(direction('object'))
        @target_length = Vec.norm(direction('target'))
      end

      def target = model_row(:body_quat, :body, 'target')
      def task_state = { desired_orien: target.to_a }
      def task_state_sizes = { desired_orien: 4 }
      def restore_task(state) = target.replace(state[:desired_orien])
    end
  end
end
