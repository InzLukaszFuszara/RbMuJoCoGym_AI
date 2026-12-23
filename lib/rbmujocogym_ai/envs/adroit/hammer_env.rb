# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Dłoń podnosi młotek i wbija gwóźdź w deskę.
    class AdroitHammerEnv < AdroitEnv
      # Kamera domyślna tego środowiska.
      CAMERA = { distance: 2.0, azimuth: 45.0 }.freeze
      HAMMER = 'Object'
      HEAD = 'tool'
      NAIL = 'S_target'
      GOAL = 'nail_goal'
      private_constant :HAMMER, :HEAD, :NAIL, :GOAL

      def initialize(reward_type: 'dense')
        super('adroit_hammer.xml', observation_size: 46, reward_type: reward_type)
      end

      private

      def goal_distance = Vec.distance(site(NAIL), site(GOAL))
      def success? = goal_distance < 0.01
      def hammer = simulation.body_xpos(HAMMER)

      def dense_reward
        reward = (-0.1 * Vec.distance(palm, hammer)) - Vec.distance(site(HEAD), site(NAIL)) - (10.0 * goal_distance) -
                 (0.01 * Vec.norm(simulation.qvel.to_a))
        reward += 2.0 if hammer[2] > 0.04 && site(HEAD)[2] > 0.04
        reward += 25.0 if goal_distance < 0.02
        reward += 75.0 if goal_distance < 0.01
        reward
      end

      def observation_values
        rotation = simulation.row(simulation.xquat, simulation.id(:body, HAMMER))
        impact = simulation.sensordata[simulation.id(:sensor, 'S_nail')].clamp(-1.0, 1.0)
        [*simulation.qpos.to_a[0...-6], *Vec.clip(simulation.qvel.to_a.last(6), -1.0, 1.0), *palm, *hammer,
         *Rotations.quat2euler(rotation), *site(NAIL), impact]
      end

      def reset_model
        board[2] = np_random.uniform(0.1, 0.25)
        super
      end

      def board = model_row(:body_pos, :body, 'nail_board')
      def task_state = { board_pos: board.to_a, target_pos: site(NAIL) }
      def task_state_sizes = { board_pos: 3 }
      def restore_task(state) = board.replace(state[:board_pos])
    end
  end
end
